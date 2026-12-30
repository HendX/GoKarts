# 0.45.1 · 105 · 31 December 2026

## Playtest

Choose Race Event → Hindmarsh → Custom. Set qualifying to three laps, flip the first two for heat two, select Wins and double the final. Check the two points tables before starting. A qualifying lap earns grid position only. On mobile, View cycles scoring on controllers exposing the options button. The on-screen row works independently of that button.

|Game rule|P1|P2|P3|P4|
|---|---:|---:|---:|---:|
|Classic|10|7|5|3|
|Close|5|4|3|2|
|Wins|12|6|3|1|

DNFs score zero. Finish first and fourth against a rival who finishes second twice. With the final disabled, the consistent rival beats you on Classic and Close. On Wins, your 13 beats their 12. If the other winner also has 13, the latest finish breaks that tie. The new trophy calls out the event winner independently of the last race. No trophy when nobody finishes a scoring race.

These are game rules. [Karting Queensland's 2022 regulations](https://www.kartingqld.com.au/wp-content/uploads/2022-Qld-State-Regulations-Final.pdf) illustrate why reversal rules belong to a meeting format. No points schedule here claims venue approval.

## Scope and evidence

- Consumer venues stayed at 5/20 with five layouts. No new indoor, outdoor or alternate routes. Mac preview adds Oxley in a custom direction. Elizabeth South stays a separate study. Across research builds, 11 provisional venues have 16 playable layouts including five alternates. Zero verified. [Welshpool](https://www.powerplay.com.au/perth) joins the research queue. Two storeys are documented. Deck geometry remains unknown. See [specific requests](../../CIRCUIT_RESEARCH_REQUESTS.md).
- Mac release harness drove 24 Custom sessions each at small and HD capture settings, 12 GP and 18 Cup across five candidates plus the study, and four timed Sprint sessions at Hindmarsh and Canberra. Each run checks round progression, grid and player finish. Captures use the real menu views, synthetic driving and silent output. No claim of controller, audio or device validation.
- Time Trial and Quick Race remain implemented previews. Retry, records, ghost compatibility, grid starts and finish flow still need actual device journeys. Event sessions share race duration. Qualifying is lap based. Grid placement is automatic. Desktop recovery, configurable finish rules, verified pit access, AI queueing and formation remain open.
- Existing Emu concepts and app identity remain provisional. The results banner uses the cream race plate and orange trophy. No new assets, entitlement changes or prices. Keep the successful indoor lighting and benchmark Hindmarsh and Canberra. Outdoor composition, slow kart exit feedback and impact sound still require measured comparisons. No new ScadBox finding.
- Mac local app and separate preview passed signature and ZIP checks. iPhone and iPad share unsigned arm64 device and simulator builds. No install, sustained thermal test, StoreKit restoration or archive sign-off. Windows smoke now checks Wins plus a double final. Mac native and portable vector runs differed by at most 0.0000097 over eight inputs. Windows execution, graphics and Steam integration remain open.
- Next human checks include pad access to all four setup rows, a tied title, mobile interruption between heats and readability from a cockpit. Prioritise the Oxley timing line and direction, then Moore Park and WA plans. No distribution.

## Regression checks

The 47-test release selection passed before the final matrix expansion. Subsequent targeted runs passed 36 tests and the seven meeting tests, with overlapping coverage. The order and checkpoint test now exercises 81 combinations (qualifying × heat grid × finale × scoring). The original three-field save decodes as Classic. No classified finisher means no title. The timed Hindmarsh capture shows Morgan winning heat two and the player taking the event 17–13. See local captures in `dist/Event 105/`. The 14 circuit protocol tests and generated audit consistency check passed. Geometry was unchanged.

The separate preview harness completed 28 Custom sessions over seven selectable loops, with assertions for track selection, session order, grid and finish. Oxley captures at 1000×700, 3440×1440 and 3840×2160 show the custom CW label. The player won 42–30. This run cannot establish real direction or authenticate the grid.
