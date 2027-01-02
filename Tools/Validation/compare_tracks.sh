#!/bin/bash
# Convert only after verifying the PNG inputs. A black difference tile means zero error.
set -eu
cd "$(dirname "$0")/../.."
out="${1:?Pass the review directory relative to the repository}"
mkdir -p "$out/pairs"
width=1440
if [[ "${2:-}" == --displays ]]; then
    width=1200
    views=(p1-hindmarsh-grid p1-hindmarsh-race teamsport-edmonton-qualify teamsport-warrington-final gravity-max-wandsworth-finish monarto-c-track-trial port-elliot-pits-race)
elif [[ "${2:-}" == --remaining ]]; then
    views=(power-kart-raceway-canberra-Driver oz-ekarts-holden-hill-indoor-Chase auscarts-port-melbourne-reverse-Driver drift-city-onboard-study-Circuit kartmania-gepps-cross-Chase adelaide-gp-Driver adelaide-motogp-2027-Chase gulf-coast-raceway-Circuit)
elif [[ "${2:-}" == --twins ]]; then
    views=(alpine-park-Chase southern-go-kart-club-championship-Circuit x-karts-junior-reverse-Driver rumble-in-fort-wayne-Driver mallala-kartdrome-Chase)
elif [[ "${2:-}" == --grounds ]]; then
    views=(moore-park-infield-Driver k1-speed-canary-wharf-Chase bahrain-international-karting-circuit-Circuit le-mans-karting-international-Driver kf1-kranji-historic-Chase)
elif [[ "${2:-}" == --complex ]]; then
    views=(the-bend-kartdrome-grand-prix-Circuit the-bend-kartdrome-sprint-Driver the-bend-kartdrome-challenge-reverse-Chase)
elif [[ "${2:-}" == --split ]]; then
    width=1440
    views=(pro-karts-pooraka-Driver pro-karts-pooraka-reverse-Chase nuriootpa-robinson-park-Circuit nuriootpa-robinson-park-Driver)
elif [[ "${2:-}" == --aprons ]]; then
    width=1200
    views=(bibra-lake-Circuit joondalup-Chase malaga-Driver braybrook-Circuit campbellfield-Driver moorabbin-Chase)
elif [[ "${2:-}" == --decks ]]; then
    views=(gravity-max-wandsworth-Chase teamsport-edmonton-reverse-Driver teamsport-warrington-Chase)
elif [[ "${2:-}" == --prints ]]; then
    width=1200
    views=(p1-hindmarsh-day-5 p1-hindmarsh-night-5 gravity-max-stratford-super-track-day-1 gravity-max-stratford-super-track-night-1)
else
    views=(p1-hindmarsh-Driver gravity-max-stratford-super-track-Chase)
    if [[ "${2:-}" != "--focus" ]]; then views+=(nuriootpa-robinson-park-Chase); fi
    views+=(monarto-a-track-reverse-Circuit port-elliot-pits-Driver)
fi
rows=()
for view in "${views[@]}"; do
    prefix=$view
    suffix=
    if [[ "${2:-}" == --prints ]]; then
        prefix=${view%-*}
        suffix=-${view##*-}
    fi
    before="$out/$prefix-legacy$suffix.png"
    after="$out/$prefix-candidate$suffix.png"
    magick "$before" "$after" -compose difference -composite "$out/pairs/$view-difference.png"
    magick "$before" "$after" "$out/pairs/$view-difference.png" +append "$out/pairs/$view.png"
    cmp "$before" "$after"
    rows+=("$out/pairs/$view.png")
done
magick "${rows[@]}" -append -resize "${width}x" -quality 91 "$out/pairs/comparison.jpg"
