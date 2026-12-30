# Holden Hill onboard review · 30 December 2026

Local reference only · YTSave.to_YouTube_Media_E1diHx1qdrQ_OZE-Karts-25-01-23-Electric-Karts-in-Holden-Hill-South-Australia_001_1080p.mp4. Filename suggests 25 January 2023. Recording date and current fleet unknown. See oz.onboard in evidence.json for timestamped landmarks. Compare with the [numbered map](https://ozekarts.com.au/track/) and [trace](holden-trace.svg). Selected frames support the right-left-right return and subsequent grid approach. No independent survey or complete gate alignment.

Reproduce with FFmpeg using `-ss 140 -i "$video" -frames:v 1 -vf scale=600:-2 frame.jpg` and the other times below. Manual x picks at the rail feet near the rear bumper row in 600 × 338 frames.

| Seconds | Approx y | Rail x | Rear bumper x | Span ratio |
|---|---|---|---|---|
| 140 | 122 | 62–438 | 211–341 | 2.89 |
| 148 | 104 | 206–468 | 251–346 | 2.76 |
| 152 | 151 | 92–461 | 304–420 | 3.18 |

Perspective, roll, lens distortion, yaw and the bumper standing above ground all affect this proxy. Median × simulated 1.41 m ≈ 4.1 m. The model keeps the centreline fixed and limits independent faces near the next lane, reserving 0.19 m for rail backing. Exported widths span 3.7764–4.1000 m, mean 4.0795 m. The 2.85 m symmetric core remains for conservative line planning. Black belt, contrasting slashes and raised number tab visible around 480 s. Retain custom Emu fleet. Seek real bumper width, current T8 clear span and beam location.
