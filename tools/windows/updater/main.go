// LionUpdater runs from the user's app data folder so Windows can replace
// the installed helper along with the game after the parent process exits.
package main

import (
	"archive/zip"
	"bufio"
	"bytes"
	"crypto/ed25519"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"time"
)

const (
	repo       = "colinskiis/lionslayer"
	latest     = "https://api.github.com/repos/" + repo + "/releases/latest"
	asset      = "Lion-Slayer-Windows-x64.zip"
	game       = "Lion Slayer.exe"
	maxArchive = 768 << 20
)

// Set from tools/macos/update.pub at build time. No signing secret on clients.
var publicKey string
var files = []string{"Godot-Licenses.txt", "Go-License.txt", "Music-Credits.md", "Readme.txt", "LionUpdater.exe", "Version.txt", "Lion Slayer.pck", game}
var invalid = errors.New("The update failed verification. Your game hasn't changed.")
var writeError = errors.New("Can't write the update. Extract the full ZIP to a writable folder and check free space.")

type release struct {
	Tag        string `json:"tag_name"`
	Draft      bool
	Prerelease bool
	Body       string
	Assets     []struct{ Name string }
}

func version(s string) ([3]int, error) {
	var result [3]int
	fields := strings.Split(s, ".")
	if len(fields) != 3 {
		return result, invalid
	}
	for i, field := range fields {
		n, err := strconv.Atoi(field)
		if err != nil || n < 0 || strconv.Itoa(n) != field {
			return result, invalid
		}
		result[i] = n
	}
	return result, nil
}

func (r release) newer(current string) (string, error) {
	if r.Draft || r.Prerelease {
		return "", nil
	}
	if !strings.HasPrefix(r.Tag, "v") {
		return "", invalid
	}
	target := r.Tag[1:]
	a, err := version(current)
	if err != nil {
		return "", err
	}
	b, err := version(target)
	if err != nil {
		return "", err
	}
	for i := range a {
		if b[i] < a[i] {
			return "", nil
		}
		if b[i] > a[i] {
			available := map[string]bool{}
			for _, f := range r.Assets {
				available[f.Name] = true
			}
			if !available[asset] || !available[asset+".sig"] {
				return "", errors.New("This release has no signed Windows update yet. Try again later.")
			}
			return target, nil
		}
	}
	return "", nil
}

func send(state, detail, notes string) {
	json.NewEncoder(os.Stdout).Encode(map[string]string{"state": state, "detail": detail, "notes": notes})
}

type progress struct {
	size, done int64
	last       int
}

func (p *progress) Write(data []byte) (int, error) {
	p.done += int64(len(data))
	if p.size > 0 {
		percent := int(100 * p.done / p.size)
		if percent > p.last {
			send("progress", fmt.Sprintf("Downloading… %d%%", percent), "")
			p.last = percent
		}
	}
	return len(data), nil
}

func get(url string, limit int64, timeout time.Duration) ([]byte, error) {
	client := http.Client{Timeout: timeout, CheckRedirect: func(req *http.Request, via []*http.Request) error {
		if req.URL.Scheme != "https" || len(via) > 6 {
			return invalid
		}
		return nil
	}}
	resp, err := client.Get(url)
	unavailable := errors.New("Couldn't download from GitHub. Check your connection and try again later.")
	if err != nil {
		return nil, unavailable
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK || resp.ContentLength > limit {
		return nil, unavailable
	}
	reader := io.LimitReader(resp.Body, limit+1)
	if limit == maxArchive {
		reader = io.TeeReader(reader, &progress{size: resp.ContentLength})
	}
	var buffer bytes.Buffer
	if resp.ContentLength > 0 {
		buffer.Grow(int(resp.ContentLength) + bytes.MinRead)
	}
	n, err := buffer.ReadFrom(reader)
	if err != nil || n > limit {
		return nil, unavailable
	}
	return buffer.Bytes(), nil
}

func prepare(data, sig []byte, target, folder string) error {
	key, err := base64.StdEncoding.DecodeString(publicKey)
	signature, errSig := base64.StdEncoding.DecodeString(strings.TrimSpace(string(sig)))
	if err != nil || errSig != nil || len(key) != ed25519.PublicKeySize || !ed25519.Verify(key, data, signature) {
		return invalid
	}
	reader, err := zip.NewReader(bytes.NewReader(data), int64(len(data)))
	if err != nil || len(reader.File) != len(files) {
		return invalid
	}
	allowed := map[string]string{}
	for _, name := range files {
		allowed["Lion Slayer/"+name] = name
	}
	remaining := uint64(1536 << 20)
	for _, entry := range reader.File {
		name, ok := allowed[entry.Name]
		if !ok || !entry.Mode().IsRegular() || entry.UncompressedSize64 == 0 || entry.UncompressedSize64 > remaining {
			return invalid
		}
		remaining -= entry.UncompressedSize64
		delete(allowed, entry.Name)
		src, err := entry.Open()
		if err != nil {
			return invalid
		}
		out, err := os.OpenFile(filepath.Join(folder, name), os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0600)
		if err != nil {
			src.Close()
			return writeError
		}
		_, copyErr := io.Copy(out, src)
		src.Close()
		closeErr := out.Close()
		if copyErr != nil || closeErr != nil {
			return writeError
		}
	}
	v, err := os.ReadFile(filepath.Join(folder, "Version.txt"))
	if err != nil || strings.TrimSpace(string(v)) != target {
		return invalid
	}
	return nil
}

func start(dir string) error {
	cmd := exec.Command(filepath.Join(dir, game))
	cmd.Dir = dir
	if err := cmd.Start(); err != nil {
		return err
	}
	cmd.Process.Release()
	return nil
}

// Stage and back up on the same volume. Only replace files owned by the
// portable build. Keep the backup if Windows blocks a rollback.
func replace(dir, stage string, launch func(string) error) error {
	backup, err := os.MkdirTemp(dir, ".lion-backup-")
	if err != nil {
		return writeError
	}
	var moved []string
	rollback := func() error {
		for i := len(moved) - 1; i >= 0; i-- {
			name := moved[i]
			if err := os.Rename(filepath.Join(backup, name), filepath.Join(dir, name)); err != nil {
				return fmt.Errorf("Restore the original files from %s", backup)
			}
		}
		os.Remove(backup)
		return errors.New("Couldn't replace or start Lion Slayer. The original files were restored. Close any other copies and try again.")
	}
	for _, name := range files {
		dest := filepath.Join(dir, name)
		if os.Rename(dest, filepath.Join(backup, name)) != nil {
			return rollback()
		}
		moved = append(moved, name)
		if os.Rename(filepath.Join(stage, name), dest) != nil {
			return rollback()
		}
	}
	if err := launch(dir); err != nil {
		return rollback()
	}
	os.RemoveAll(backup)
	return nil
}

func update(dir, current string, parent *os.Process) error {
	for _, name := range files {
		info, err := os.Lstat(filepath.Join(dir, name))
		if err != nil || !info.Mode().IsRegular() {
			return errors.New("Extract the full Windows ZIP before updating.")
		}
	}
	v, err := os.ReadFile(filepath.Join(dir, "Version.txt"))
	if err != nil || strings.TrimSpace(string(v)) != current {
		return invalid
	}
	data, err := get(latest, 2<<20, 25*time.Second)
	if err != nil {
		return err
	}
	var r release
	if json.Unmarshal(data, &r) != nil {
		return invalid
	}
	target, err := r.newer(current)
	if err != nil {
		return err
	}
	if target == "" {
		send("current", "You're up to date.", "")
		return nil
	}
	notes := []rune(r.Body)
	send("available", target, string(notes[:min(len(notes), 3000)]))
	input := bufio.NewScanner(os.Stdin)
	if !input.Scan() || input.Text() != "install" {
		return nil
	}
	stage, err := os.MkdirTemp(dir, ".lion-update-")
	if err != nil {
		return writeError
	}
	defer os.RemoveAll(stage)
	url := "https://github.com/" + repo + "/releases/download/" + r.Tag + "/" + asset
	sig, err := get(url+".sig", 1024, 30*time.Second)
	if err != nil {
		return err
	}
	archive, err := get(url, maxArchive, 15*time.Minute)
	if err != nil {
		return err
	}
	send("progress", "Verifying and preparing the update…", "")
	if err := prepare(archive, sig, target, stage); err != nil {
		return err
	}
	send("ready", "Restarting…", "")
	if !input.Scan() || input.Text() != "restart" {
		return nil
	}
	finished := make(chan error, 1)
	go func() { _, err := parent.Wait(); finished <- err }()
	select {
	case err := <-finished:
		if err != nil {
			alert("Couldn't confirm that Lion Slayer closed. Please open it again.")
			return nil
		}
	case <-time.After(30 * time.Second):
		alert("Lion Slayer is still running. Close it and try again.")
		return nil
	}
	if err := replace(dir, stage, start); err != nil {
		alert(err.Error())
	}
	return nil
}

func main() {
	if len(os.Args) != 3 || !filepath.IsAbs(os.Args[1]) {
		return
	}
	parent, err := os.FindProcess(os.Getppid())
	if err != nil {
		send("error", "Couldn't locate the game process.", "")
		return
	}
	defer parent.Release()
	if err := update(os.Args[1], os.Args[2], parent); err != nil {
		send("error", err.Error(), "")
	}
}
