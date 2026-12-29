package main

import (
	"archive/zip"
	"bytes"
	"crypto/ed25519"
	"encoding/base64"
	"errors"
	"os"
	"path/filepath"
	"testing"
)

func TestRelease(t *testing.T) {
	r := release{Tag: "v1.33.0", Assets: []struct{ Name string }{{asset}, {asset + ".sig"}}}
	check := func(current, want string, reject bool) {
		t.Helper()
		got, err := r.newer(current)
		if got != want || (err != nil) != reject {
			t.Fatalf("%+v %v, got %q / %v", r, current, got, err)
		}
	}
	check("1.9.9", "1.33.0", false)
	check("1.33.0", "", false)
	check("2.0.0", "", false)
	r.Prerelease = true
	check("1.32.1", "", false)
	r.Prerelease = false
	r.Draft = true
	check("1.32.1", "", false)
	r.Draft = false
	r.Assets = r.Assets[:1]
	check("1.32.1", "", true)
	r.Assets = append(r.Assets, struct{ Name string }{asset + ".sig"})
	for _, tag := range []string{"v1.34.0/extra", "1.33.0", "v01.34.0", "v3", "v3.1.-1"} {
		r.Tag = tag
		check("1.32.1", "", true)
	}
}

func TestSignatureAndContents(t *testing.T) {
	key, priv, err := ed25519.GenerateKey(nil)
	if err != nil {
		t.Fatal(err)
	}
	old := publicKey
	defer func() { publicKey = old }()
	publicKey = base64.StdEncoding.EncodeToString(key)
	for _, scenario := range []string{"ok", "tamper", "wrong version", "wrong path", "missing signature"} {
		t.Run(scenario, func(t *testing.T) {
			var buf bytes.Buffer
			w := zip.NewWriter(&buf)
			for _, name := range files {
				if name == game && scenario == "wrong path" {
					name = "../unsafe"
				}
				f, err := w.Create("Lion Slayer/" + name)
				if err != nil {
					t.Fatal(err)
				}
				if _, err = f.Write([]byte("1.33.0")); err != nil {
					t.Fatal(err)
				}
			}
			if err = w.Close(); err != nil {
				t.Fatal(err)
			}
			data := buf.Bytes()
			sig := []byte(base64.StdEncoding.EncodeToString(ed25519.Sign(priv, data)))
			target := "1.33.0"
			switch scenario {
			case "tamper":
				data[0] ^= 1
			case "wrong version":
				target = "1.33.1"
			case "missing signature":
				sig = nil
			}
			err := prepare(data, sig, target, t.TempDir())
			if (err == nil) != (scenario == "ok") {
				t.Fatalf("unexpected result %v", err)
			}
		})
	}
}

func TestSwap(t *testing.T) {
	for _, scenario := range []string{"ok", "restart error", "missing staged file"} {
		t.Run(scenario, func(t *testing.T) {
			dir := t.TempDir()
			stage := t.TempDir()
			for _, name := range files {
				if err := os.WriteFile(filepath.Join(dir, name), []byte("old"), 0600); err != nil {
					t.Fatal(err)
				}
				if scenario == "missing staged file" && name == game {
					continue
				}
				if err := os.WriteFile(filepath.Join(stage, name), []byte("new"), 0600); err != nil {
					t.Fatal(err)
				}
			}
			if err := os.WriteFile(filepath.Join(dir, "unrelated.txt"), []byte("old"), 0600); err != nil {
				t.Fatal(err)
			}
			err := replace(dir, stage, func(string) error {
				if scenario == "restart error" {
					return errors.New("launch failed")
				}
				return nil
			})
			if (err == nil) != (scenario == "ok") {
				t.Fatal(err)
			}
			for _, name := range append(files, "unrelated.txt") {
				want := "old"
				if scenario == "ok" && name != "unrelated.txt" {
					want = "new"
				}
				data, err := os.ReadFile(filepath.Join(dir, name))
				if err != nil || string(data) != want {
					t.Fatalf("%s, %v", name, err)
				}
			}
		})
	}
}
