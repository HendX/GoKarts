#!/bin/bash
# Local reference material only. Nothing here is bundled or admitted to the game.
set -eu
cd "$(dirname "$0")"
mkdir -p LocalReferences
cd LocalReferences
temporary=$(mktemp ./download.XXXXXXXX)
trap 'rm -f "$temporary"' EXIT
failed=0

collect() {
    local name="$1" url="$2" type="$3"
    if [[ -e "$name" || -L "$name" ]]; then
        echo "Keeping existing $name"
        return
    fi
    echo "Fetching $name"
    if curl --fail --silent --show-error --location --proto '=https' --max-time 35 \
        --max-filesize 25000000 --output "$temporary" "$url" &&
        [[ "$(file -b --mime-type "$temporary")" == "$type" ]] &&
        ln "$temporary" "$name"; then
        rm "$temporary"
        temporary=$(mktemp ./download.XXXXXXXX)
        printf '%s\t%s\t%s\n' "$(date -u +%FT%TZ)" "$name" "$url" >> sources.tsv
    else
        echo "Could not save $name. Source link: $url"
        failed=1
    fi
}

collect Kingston-Indoor.png 'https://hyperdrive.racing/wp-content/uploads/2022/08/Track_Indoor-1024x694-2.png' image/png
collect Kingston-Guide.pdf 'https://hyperdrive.racing/wp-content/uploads/2021/05/Hyperdrive-A2-Poster-Web.pdf' application/pdf
collect Moore-Park-Sprint.png 'https://hyperkarting.com.au/cdn/shop/files/Sprint_3D.png?v=1792727041&width=1200' image/png
echo "Reference folder: $PWD"
exit "$failed"
