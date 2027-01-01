# Consumer 1.0 release plan

[Current release gates](RELEASE_SCORECARD.md) apply to every cycle. Include Apple TV alongside Mac, iPhone, iPad and Windows with Steam. Run Mobile/verify.sh and record native focus, gamepad loss, classification recovery and on-device performance separately from compile checks.

31 December 2026 · [Readiness](RELEASE_READINESS.md) · [Device matrix](PLATFORM_COMPATIBILITY.md) · [Defects](KNOWN_ISSUES.md)

Ship an offline solo game. Time Trial, Quick Race and Race Event use shared kart dynamics and Metal. Mobile supports lap and timed races. Mac includes garage settings. Two-player, network and dedicated practice stay disabled. The local preview has five candidate venues plus a separate offline study. Test one optional permanent cosmetic pack through StoreKit. No live listing or commercial venue service. [Consumer validation](Validation/Consumer/README.md).

[Switch and Switch 2 feasibility](NINTENDO_ROADMAP.md) is a separate future investigation. Keep the current release schedule independent of Nintendo access.

## Release blockers in order

1. Run Release archives from Xcode and install on supported devices. Exercise cold start, all five candidate layouts and the offline study in all three modes, both cameras, timing, restarts, audio interruptions, controller loss and repeated loading. Reject hangs, crashes, invisible draws, inaccessible exits, corrupted records and inputs stuck after pause.
2. Complete [route acceptance](Validation/Release/README.md). Independently sign off legal finishes, shortcut rejection, grid, pit, traffic and recovery. Require human driving where automation misses. Withhold any failing configuration until fixed. No speculative routes.
3. Confirm performance on the oldest intended device in each class after 20 minutes. Target 60 fps normal and 30 battery. Record sustained frame intervals, memory trend and thermal state. Adjust support or settings from measurements. Confirm safe-area readability and independent simultaneous steering and pedals.
4. Clear distribution rights, packaging, privacy and customer support. Validate signed archives with the selected store identity, sandboxed Mac build and private beta. No submission without approval.

## Important before release

Compare outdoor Xbox inputs with familiar laps. Check 4K seated readability and navigation from launch through a second race. Review assist labels and VoiceOver focus. Verify graphics fallback on memory warning and return from audio interruption. Resolve persistent AI incidents. Treat broken basic navigation as blocking.

## Desirable if time permits

Improve driver steering animation after a matched camera review, refine tactile cues and add control tutorials from usability findings. Further circuits and advanced systems follow the [post-release plan](POST_RELEASE_BACKLOG.md).

## 30 December 2026 · 0.44.1 (103)

Check public names, mph, cockpit comfort, minimap, impact preferences and new glove profiles during the signed-device pass. No new modes or track admissions. [Build 103 review](Validation/Presentation/README.md).

## Superseding launch scope · 30 December
Time Trial, Quick Race and Race Event. Target 20 distinct legitimate Australian venues. [Event preview](Validation/ProductionEvent/GP.md) includes qualifying and a mobile round checkpoint. Evidence-supported pits, formation, custom sessions, desktop recovery and device acceptance remain open. Keep basic play free. No new product, price or entitlement decisions. Emu Karts remains unapproved.

## Emu Karts preview · 30 December 2026

Replace old store captures with approved Emu Karts screens after device QA. Review the offline Elizabeth exception before public distribution. [Preview evidence](Validation/Emu/README.md)

[Custom event follow-up](Validation/ProductionEvent/Custom.md) adds 27 bounded combinations and timed mobile racing. Prioritise pit evidence, AI staging, configurable flag rules, desktop save recovery and actual input journeys before declaring event readiness.
