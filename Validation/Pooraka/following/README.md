# Pooraka following · build 89

Three laps, four karts, scripted player, both weather settings, both simulation directions and three difficulties. Reverse is a custom drive. The geometry is the same estimate in both versions. Compare [build 88](../exit/) contacts.csv, fresh-new.csv, races.csv and extra-races.csv to [contacts](contacts.csv), [extra contacts](extra-contacts.csv), [finishes](races.csv) and [extra finishes](extra-races.csv). Each contact row belongs to one kart. Two cars can report the same incident. Slot zero is the scripted player.

|Per-kart reports|88|89|
|---|---:|---:|
|192 races|439|290|
|144 additional races|338|210|
|Player across both sets|352|229|
|Forward wet kart contacts|207|116|
|All wall reports|30|16|
|All reports over 2 m/s|47|25|

All 1,344 entries finished in each build. Mean finish time rose from 153.67 to 154.59 s. Wet Pro 1 forward no longer reports contacts, including the player and rival 3 near 250 m. The worst custom reverse wall impact rose from 3.01 to 3.25 m/s across different runs. [Wet Club 41](wet-reverse-41.csv) at tick 15180 shows kart 3 applying 98% throttle with outward velocity 1.18 m/s. It strikes at 126.90 s near 20.15 m. Check steering recovery and vanishing clearance together before changing throttle.

Run bash Tools/Validation/run.sh Traffic --pooraka --long --impacts first without extra flags and then once each with --starts, --challenge and --reserve. For the second group substitute --pooraka-audit for --pooraka with no seed flags. Omit --impacts to collect finishes. For the trace use --pooraka --long --reserve --trace Pooraka-reverse,wet,club,41. Keep ticks 15000 through 15240. Finish records from the isolated logic harness were retained after both release contact exports matched it byte for byte.

[CPU sample](timings.csv) from bash Tools/Validation/run.sh RaceCost --pooraka covers the first minute at 120 Hz with seed 0 excluded for warm-up. Includes the review driver, decisions, integration and collision resolution. Excludes presentation, devices and GPU work. These seeds overlap prior tests. No inference about untested layouts or human driving.
