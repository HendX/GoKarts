# Event review · Mac playtest 1.0 (149)

Mac host captures with shipping feature gates, driven by ReviewPilot. Both halves use 1000 × 700. Build 148 is on the left, 149 on the right. These are offscreen app views. No native mobile, TV or console execution is inferred.

[Schedule](event-setup.jpg) · [Qualifying](result-0.jpg) · [Heat](result-1.jpg) · [Final](result-3.jpg) · [HD heat](heat-hd.jpg)

[Compact schedule](order-276.jpg) · [Missing time](grid-276.jpg) · [DNF and next grid](heat-276.jpg) · [Wide final](winner-860.jpg)

EventPanels.swift renders isolated production components at logical widths 276, 420 and 860 with fixed example inputs. These fixtures test dense rows and omit outer safe areas, scrolling and focus. The compact heat keeps eight names, earned points, total and next place visible. The full Mac final removes next-grid arrows and shows the winner. The desktop qualifying panel retains a separate player grid callout.

## Reproduction and scope

- MenuReview with each run using a fresh output directory. Use `--shipping --meeting --custom --full-grid small hd` for the two 72-round traces. It selects the event, enters setup, retries from pause before each round, drives at 60 simulation steps per second, waits for classification and advances through the menu. The first fixture also resumes mid-qualifying. Each layout runs three qualifying laps, two one-lap heats and a double-points final.
- Repeat on 149 with `--shipping --meeting --gp small` and `--shipping --meeting --timed small`. All 18 layouts finished GP. Hindmarsh and Canberra completed two timed heats each. No flag before 60 seconds.
- `python3 Tools/Validation/check_event_review.py` checks the stored traces and geometry samples. Custom outputs match exactly after normalising dictionary order. The 112 classified rounds cover 38 scripted event journeys. This excludes live human input and the native focus system.
- Profile.swift used three alternating pairs of release helpers, 12 warmup and 144 measured iterations per scenario. Median of CPU preparation p50 / p95 in milliseconds follows. This includes dynamic mesh generation and visibility, excludes Metal submission and GPU work. Samples share a host with other work. Treat the differences as observations only.

|Scenario|148|149|
|---|---|---|
|Hindmarsh solo|0.695 / 0.776|0.676 / 0.712|
|Hindmarsh +3|2.218 / 2.352|2.144 / 2.225|
|Nuriootpa solo|0.706 / 0.715|0.684 / 0.694|
|Nuriootpa +3|2.334 / 2.376|2.381 / 2.512|

Nuriootpa +3 p95 increased 0.136 ms. Repeat under controlled device load before changing quality profiles. The sampled vertex signatures and static byte counts matched across all pairs. No driver, mesh, physics, audio, track geometry or shader edits in this iteration. No new ScadBox limitation encountered.

[Portable probe output](portable.txt) covers host builds of two vector implementations. Windows-specific input polling, PowerShell execution, Steam and console runtime remain unverified.
