#!/bin/bash
# Local, silent reference copies only. Never included in game assets.
set -eu
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
python3 - <<'PY'
import datetime, hashlib, json, os, pathlib, subprocess, tempfile
root = pathlib.Path("LocalReferences/Victoria")
root.mkdir(parents=True, exist_ok=True)
references = {
    "bayswater": "https://kartingmadness.com.au/wp-content/uploads/2022/10/Indoor-Go-Kart-Centre-Karting-Madness-Track-Layout.png",
    "thomastown": "https://ozekartsvic.com.au/__l5e/assets-v1/525f2cd7-71a7-42d6-82df-6e2e17118aa1/track-map.png",
    "bayswater-lap": "https://www.youtube.com/watch?v=9wAPTxDtymI",
    "thomastown-track": "https://www.youtube.com/watch?v=dhPgbRMjTvU",
    "bayswater-pov": "https://www.youtube.com/watch?v=V6aHgWBXOKU",
    "thomastown-night": "https://www.youtube.com/watch?v=-j3-5AHxujU",
}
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

for key,url in references.items():
    video = "youtube.com" in url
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
                    # The longer POV exceeded 770 MiB on a fragmented 1080p stream.
                    height = 480 if key == "bayswater-pov" else 720
                    cmd = ["yt-dlp","--ignore-config","--no-playlist","--max-filesize","450M","--retries","1",
                           "-f",f"bestvideo[height<={height}][ext=mp4][filesize_approx<=?450M][filesize<=?450M]","-o",str(part),url]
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
