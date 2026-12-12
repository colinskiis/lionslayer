"""Fetch individual CC0 VSCO Community Edition instrument recordings to a local cache."""
import concurrent.futures, hashlib, json, os, re, subprocess, urllib.parse
from pathlib import Path

REV = "440300901dfe9275fd84e0b7763af1f8443ae62e"
CACHE = Path(os.environ.get("VSCO_CACHE", Path.home()/".cache"/"lion-slayer-vsco"))
folders = {
    "cello": "Strings/Cello Section/susvib", "pizz": "Strings/Cello Section/pizzT",
    "spic": "Strings/Cello Section/spic", "trem": "Strings/Cello Section/trem",
    "viola": "Strings/Viola Section/susvib", "strings": "Strings/Violin Section/susVib",
    "bass": "Strings/Solo Contrabass/SusNV", "horn": "Brass/F Horn/sus",
    "flute": "Woodwinds/Flute/susvib", "harp": "Strings/Harp",
    "wood": "Percussion/Marimba", "brass": "Brass/Tenor Trombone/sus",
}
ranges = dict(cello=(38,62),pizz=(40,60),spic=(37,62),trem=(45,62),viola=(52,70),
              strings=(57,79),bass=(28,44),horn=(46,64),flute=(62,79),harp=(48,82),wood=(49,78),brass=(37,53))
drums = dict(boom="bdrum_mp_1",skin="EthnicLargeHand_hit_mp_2",rim="EthnicLargeHand_hit_p_1",
             wash="susp_hit_softmall_p",crash="susp_hit_softmall_f",gong="gong_hit_f")

def download(item):
    name, pitch, f = item
    dest = CACHE / f"{name}_{pitch}.wav"
    if not dest.exists():
        path = urllib.parse.quote(f["path"])
        url = f"https://raw.githubusercontent.com/sgossner/VSCO-2-CE/{REV}/{path}"
        data = subprocess.check_output(["curl","-fsSL","--retry","2","--max-time","45",url])
        key = hashlib.sha1(f"blob {len(data)}\0".encode()+data).hexdigest()
        if key != f['sha']:
            raise ValueError(f['path'])
        dest.write_bytes(data)
    return dest

if __name__ == "__main__":
    CACHE.mkdir(parents=True, exist_ok=True)
    tree = json.loads(subprocess.check_output(["curl","-fsSL",f"https://api.github.com/repos/sgossner/VSCO-2-CE/git/trees/{REV}?recursive=1"]))
    chosen = {}
    for f in tree["tree"]:
        folder, file = os.path.split(f["path"])
        for inst, stem in drums.items():
            if file == stem+".wav":
                chosen[inst,60] = f
        if folder not in folders.values() or not file.endswith(".wav"):
            continue
        inst = next(k for k,v in folders.items() if v==folder)
        m = re.search(r"_([A-G])(#?)(\d)_", file)
        if not m:
            continue
        note = 24 + int(m[3])*12 + "C D EF G A B".index(m[1]) + len(m[2])
        lo,hi = ranges[inst]
        if lo <= note <= hi:
            chosen.setdefault((inst,note),f)
    for name in [*folders,*drums]:
        print(name, sorted(n for k,n in chosen if k==name),flush=True)
    with concurrent.futures.ThreadPoolExecutor(6) as pool:
        print(len(list(pool.map(download,[(k,n,f) for (k,n),f in chosen.items()]))),"recordings")
