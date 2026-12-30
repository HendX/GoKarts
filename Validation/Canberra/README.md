# Power Kart Raceway · Griffith ACT

Source power-kart.plan is the user attachment 00868A4A-72CD-4B62-A8DA-962C60A240A0/1-Pasted-Image-1.jpg and accompanying ten-part driving guide, supplied 30 December 2026. The source digest is in the evidence register. No asset redistribution. Pixel origin at upper left. Start at the chequered stripe on the right and follow the numbers up towards T1. The lap turns left overall. T4 is the inner right hairpin. T6 rounds the far left, T10 and T11 lead back across the diagram towards T12, T13–14 join the lower straight and T15 returns to the stripe. One planar closed route. The operator page and supplied guide are one source family. No reverse, pit route, alternate or geographic north inferred.

[HerCanberra](https://hercanberra.com.au/city/family-city/five-fun-and-covid-safe-family-nights-out/) and [Coach Hire](https://coachhire.com.au/canberra/go-kart-canberra) both describe a 320 m concrete track in indexed text. They may repeat the same source. This is a nominal scale constraint, not an independent measurement of this configuration.

## Build 91 · provisional

[Driving views](drive.jpg) · [Venue, garage and results](browser.jpg) · [Image-space overlay](fit.svg) · [Cross sections](gates.csv)

PowerKart.swift fits a continuous chain of cubic segments and tangent links. Use x − 0.31y and 1.21(y + 0.065x) to approximately undo the lean of the grid leg and the slope and foreshortening of the long straights. The factor 1.21 is estimated from the relative apparent stripe and straight spans. This is an affine approximation to an illustration. It has no geographic datum. The indicated finish stripe at (1011,637) anchors the loop. The 15 bends have model signs LLRRLLLRLRRLLRL. A flat indoor floor, 5 m constant driving width, staggered game grid and procedural hall are assumptions. No pit shortcut, physical kerbs, reverse operation or elevation inferred from the illustrated edge stripes.

Run bash Tools/Validation/run.sh CircuitReview .build/act/export and python3 Tools/Validation/canberra.py .build/act/export. The latter inverts the [exported frame](canberra-frame.csv) to place [actual road and edge samples](canberra.csv) back into source pixels. Orange lines are eight hand-picked cross sections from the supplied diagram. For each rail and centreline intersect the segment extended by half its span at each end. Retain the crossing nearest the midpoint. Residuals are the signed displacement of the centre from halfway and simulated span minus illustrated span, divided by illustrated span. Centre RMS 3.15%, maximum absolute 6.34%. Span RMS 21.51%, maximum absolute 31.49%. All eight spans are narrower. Independently measured width is needed before widening into adjacent bends. These same-source checks have no independent accuracy weight.

The [2014 road test](https://hercanberra.com.au/city/roadtest-power-kart-raceway/) reports a 50 km/h limit. The current operator distinguishes restricted sessions. Current adult limiter unknown. The garage's 72 km/h is the game's generic electric specification. Simulated benchmark peak 46.76 km/h. No real lap time claim.

## Driving evidence

Traffic --canberra --long runs seeds 1 and 78 at three difficulties. With --impacts the initial [generic guide](before-impacts.csv) reported 41 scripted player wall hits. [Finer spacing and continuous line](fair-impacts.csv) eliminated them but left 39 rival wall hits and the solo benchmark failed. [Peak curvature planning](impacts.csv) reduced rival wall reports to 12. Contacts count per kart. Review turn 1 in traffic and the Club and Sport recovery near 272 m. All four entries finished three laps in each of the [six races](races.csv) and [18 challenge races](extra.csv). RaceCost --canberra [processor samples](timing.csv) include driver and contacts, exclude rendering and were taken during offline capture.

To render the silent flying lap, create an empty output directory and run bash Tools/Validation/run.sh CanberraLap DIRECTORY 0 1. Encode %04d.jpg at 24 fps. The game samples at 120 Hz. Each fifth post-step pose is rendered by Scene.preview. Worker index and count partition only the frame output.

## Leaderboard snapshot

User screenshot F22BF7CF-324A-4957-A888-45DA7619148E received 30 December 2026. The powerkarts.com.au board shows 27.730, 27.897, 27.906, 27.941, 27.958, 27.961, 27.997, 28.001 and 28.062 seconds. Period, fleet, layout date and power restrictions are outside the image. The median of these nine displayed best laps is 27.958 s. Do not infer an all-time record or a typical customer time.

Run `bash Tools/Validation/run.sh CanberraTiming` after the release test build. [108 simulated comparisons](timing-study.csv) hold the physical circuit and electric kart fixed. Width factor changes only the guide's lateral offset. Accept two consecutive flying laps with all fifteen apex gates, no contact and no off-road excursion. 33 combinations qualified. Standard mean 39.160 s, best sampled mean 36.679 s at 1.4× guide offset, unchanged apex station and 1.00 target factor. The remaining 8.949 s is a comparison gap, not an estimate of physical model error. Do not shorten the course or tune grip against a leaderboard alone.

## Build 92 · film review

[Two local sources, time comparison and staging review](Video.md). The references supersede the open lap request. The closed road and benchmark remain the same.

## Build 93 · corner comparison

[Corner report, controlled experiments and uncertainty](Comparison.md). The ACT circuit now uses the existing simulator concrete profile, still unverified. Model geometry and class governor unchanged.

## Build 94 · video dimensions

[Pixel picks, perspective, cross-checks and limits](Scale.md). Conditional widths only. Changed rail height, fittings and stripe paint. The driving surface remains provisional.
