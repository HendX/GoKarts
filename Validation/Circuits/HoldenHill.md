# Holden Hill onboard review · 30 December 2026

Local reference only · YTSave.to_YouTube_Media_E1diHx1qdrQ_OZE-Karts-25-01-23-Electric-Karts-in-Holden-Hill-South-Australia_001_1080p.mp4. Filename suggests 25 January 2023. Recording date and current fleet unknown. See oz.onboard in evidence.json for timestamped landmarks. Compare with the [numbered map](https://ozekarts.com.au/track/) and [trace](holden-trace.svg). Selected frames support the right-left-right return and subsequent grid approach. No independent survey or complete gate alignment.

Reproduce with FFmpeg using `-ss 140 -i "$video" -frames:v 1 -vf scale=600:-2 frame.jpg` and the other times below. Manual x picks at the rail feet near the rear bumper row in 600 × 338 frames.

| Seconds | Approx y | Rail x | Rear bumper x | Span ratio |
|---|---|---|---|---|
| 140 | 122 | 62–438 | 211–341 | 2.89 |
| 148 | 104 | 206–468 | 251–346 | 2.76 |
| 152 | 151 | 92–461 | 304–420 | 3.18 |

Perspective, roll, lens distortion, yaw and the bumper standing above ground all affect this proxy. Median × simulated 1.41 m ≈ 4.1 m. The model keeps the centreline fixed and limits independent faces near the next lane, reserving 0.19 m for rail backing. Exported widths span 3.7764–4.1000 m, mean 4.0795 m. The 2.85 m symmetric core remains for conservative line planning. Black belt, contrasting slashes and raised number tab visible around 480 s. Retain custom Emu fleet. Seek real bumper width, current T8 clear span and beam location.

## Start approach revision

Owner-supplied Holden Hill forward still 1a46eade-9016-4fcf-8a67-e88afc8ecf21 (date unknown, review only). White short-ended brackets alternate left then right behind the transverse line before the right bend. E1diHx1qdrQ at 141–144 s confirms alternating marks around the turn and onto the straight. Treat as one possible lineage. No confirmation of total field size, grid rules or spacing. At the rear of kart 7, rail feet roughly x760–1640 against bumper x1150–1425 give 3.2 bumper widths. At the simulated 1.41 m this suggests roughly 4.5 m across the start area. Same perspective caveats as above. Use a local blend to the previous estimate outside that approach. User's separate game capture 1f64ae1c-051b-4643-82b8-a0b830bb71b1 documents the old centre boxes only.

Revised export. 97 of 538 samples changed only in clear width and the two face offsets. Range 3.7764–4.5000 m, mean 4.1389 m. The approach uses a 4.5 m target tapering back to 4.1 m. Ten simulated slots alternate at ±0.96 m with 1.98 m pitch. Neither the total nor the pitch is verified. No change to the turn sequence or physical kart dimensions.

## Full lap width review

E1diHx1qdrQ 145–175 s, local review at 2 s intervals from the grid around to the grid again. At 147 s (600 × 338), the brake approach after the first right shows a bumper at x240–335 near y115, with the clear road spanning roughly x220 to beyond the right crop. At 153 s the kart ahead at x305–405 has roughly x205–510 of road at y117. Both are oblique, with lens distortion, so the first is an indication of more room, not a calibrated width. The older 152 s ratio and the separate grid still both support the upper end of the earlier estimate (~4.5 m). Use that as the common nominal span with extra room approaching the braking mark. Model transitions are estimates. Retain divider clearances and local caps where the inside curves would fold. No new claim of measured width.

Full lap export replaces the start-only revision. Mean 4.5208 m, range 3.7764–5.0000 m. 451 of 538 stations gained over 1 cm against build 140. Retain the narrow divider between T7 and T8 to avoid moving the neighbouring lanes without further evidence. Same centreline, ten-turn sequence, grade and staggered starts.
