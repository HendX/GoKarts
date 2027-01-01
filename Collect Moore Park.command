#!/bin/bash
# Local, silent reference copies only. Never included in game assets.
set -eu
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
python3 - <<'PY'
import datetime, hashlib, json, os, pathlib, subprocess, tempfile
root = pathlib.Path("LocalReferences/Moore-Park")
root.mkdir(parents=True, exist_ok=True)
refs = json.loads(pathlib.Path("Validation/Circuits/evidence.json").read_text())["sources"]
seen = set()
def inspect(path, video):
    cmd = ["ffprobe","-v","error","-show_entries","stream=codec_type,width,height:format=duration","-of","json",str(path)]
    meta = json.loads(subprocess.check_output(cmd))
    streams = meta["streams"]
    if len(streams)!=1 or streams[0]["codec_type"]!="video" or streams[0]["width"]<300:
        raise ValueError("Expected a readable map or silent video")
    if video and float(meta["format"].get("duration",0))<15:
        raise ValueError("Short or incomplete clip")
    if not video and path.read_bytes()[:3] not in (b"\x89PN",b"\xff\xd8\xff"):
        raise ValueError("Unexpected image format")
    return subprocess.check_output(["shasum","-a","256",str(path)],text=True).split()[0]

for key in ("plan24","timing","sprint","sector1","sector2","sector3","lap24","heat26","lap21"):
    ref = refs["hyper-sydney."+key]
    url = ref["reference"]
    video = ref["kind"]=="video lead"
    dest = root/(key+(".mp4" if video else pathlib.Path(url.split("?")[0]).suffix))
    print("Checking",dest,flush=True)
    try:
        if dest.exists():
            digest = inspect(dest,video)
        else:
            with tempfile.TemporaryDirectory(dir=root) as tmp:
                part = pathlib.Path(tmp)/dest.name
                if video:
                    assert url.startswith("https://www.youtube.com/watch?v=")
                    cmd = ["yt-dlp","--ignore-config","--no-playlist","--max-filesize","450M","--retries","1",
                           "-f","bestvideo[height<=1080][ext=mp4]","-o",str(part),url]
                else:
                    cmd = ["curl","-fsSL","--proto","=https","--max-time","35","--max-filesize","25000000","-o",str(part),url]
                subprocess.run(cmd,check=True)
                digest = inspect(part,video)
                if digest in seen:
                    raise ValueError("Duplicate reference")
                os.link(part,dest)
                with (root/"sources.tsv").open("a") as f:
                    print(datetime.datetime.now(datetime.timezone.utc).isoformat(),dest.name,digest,url,sep="\t",file=f)
        if digest in seen:
            raise ValueError("Duplicate reference")
        seen.add(digest)
    except (OSError,ValueError,KeyError,subprocess.CalledProcessError) as error:
        print("Unavailable",key,error)
print(len(seen),"unique files ready for review in",root.absolute())
if not seen:
    raise SystemExit("No references collected. Check the connection or save the operator diagram manually.")
PY
