# Pooraka · turn 9 · 0.40.11

[Station-matched exit clip](../../../dist/Pooraka%20Review/Turn%209.mp4) · [Baseline contacts](../contacts.csv) · [Release contacts](contacts.csv) · [Original seed finishes](races.csv) · [Fresh seeds before](fresh-old.csv) · [After](fresh-new.csv) · [Finishes](extra-races.csv)

![Overhead view before above and after below at 257, 260, 261 and 263 model metres](exit.jpg)

The baseline for rival 1, Pro 78, dry, had cross-track speed around 3.0 m/s at station 257 on lap two. It was still requesting 99% throttle. It reached the outside wall on each lap near 261 m. Wet, it struck at 236–237 m and crossed to the opposite wall near 245 m on laps two and three. No other kart was required to trigger those wall events. None of these seven reports recurred. Both builds still have opening kart contact at the first hairpin.

|Three-lap test|Races|Wall reports|Kart reports|Player reports|Reports over 2 m/s|
|---|---:|---:|---:|---:|---:|
|Original 16 seeds, before|192|54|428|196|49|
|Original 16 seeds, after|192|15|424|199|20|
|Seeds 300–311, before|144|35|377|157|41|
|Seeds 300–311, after|144|15|323|153|27|

Each entry is a per-kart report. A collision can appear for both participants. The speed threshold is a diagnostic split on impactSpeed. Player means the independent scripted ReviewPilot in slot zero. All 1,344 updated driver entries finished. The mean elapsed finish over the original 768 entries rose from 152.957 to 153.335 s. Traffic is still a limitation. Forward wet kart reports rose from 104 to 126 in the original group, then fell from 87 to 81 in the fresh group. Fresh forward wet reports over 2 m/s between karts rose from zero to two. Check closing speed after the apex before extending the change elsewhere.

Use a release test build and run the following from the repository root. Compare each group against the equivalent 0.40.10 source using the current Traffic tool. Omit --impacts for finish data. Original seeds use no extra flag, then --starts, --challenge and --reserve. Each set includes forward and custom reverse, both weathers, three difficulties and four entries.

```sh
bash Tools/Validation/run.sh Traffic --pooraka --long --impacts
.build/check-Traffic --pooraka-audit --long --impacts
.build/check-Traffic --pooraka --long --trace Pooraka,dry,pro,78 --exit-review --incident-reel .build/exit > .build/exit.csv
```

The clip isolates rival 1 in the software renderer at the first sample crossing each integer station from 253 to 265 m on lap one. Playback advances three stations per second. No real-time pace or geographic claim. The before trace matched the saved run byte for byte. The baseline full original field matched the retained finish CSV after sorting. Both release contact files matched the trial harness byte for byte. No change to course geometry.
