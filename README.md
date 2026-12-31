# Best Checkpoints - Legacy Patch

An independent TM2 and Turbo fork of [Best Checkpoints](https://github.com/jamesy012/OpenPlanet-BestCheckpoints) by **MostlyADuck (James Owen)**. Legacy Patch by ydooWoody. The original MIT license is included in the repository and package.

## Install

Close the game. Move any BestCheckpoints.op, BestCheckpointsPatched.op or matching source directory outside Plugins. Keep the BestCP directory. Install from slopMarket 1.2 or [download the package](https://github.com/ydooWoody/BestCheckpoints-LegacyPatch/releases/latest/download/BestCheckpoints-LegacyPatch.op) and place it in the appropriate folder.

- TM2 uses %USERPROFILE%\Openplanet4\Plugins
- Turbo uses %USERPROFILE%\OpenplanetTurbo\Plugins

The new plugin ID has separate display settings. Drag the panel with F3 open. Adjust Fit window to screen and Maximum visible checkpoints under Display Settings. TM2 waits for the window size to settle for 150 ms before drawing the HUD again. Fullscreen transitions can pause the game even with this plugin unloaded.

## Reading the table

On lap maps the checkpoint heading shows the lap number. The **L1 +/-** column compares elapsed lap time at each checkpoint with your fastest complete standing start. From lap 2, **Hot +/-** compares against your fastest complete hot lap. A blank means the checkpoint or reference is missing. The target stays fixed during the lap. A completed lap counts even when you restart afterward.

Use **Window Options** to toggle comparisons for each lap type, lap record sectors, Current vs lap record (sector or cumulative), Best vs lap record and PB vs lap record. **Speed** has record speeds and average speeds with separate deltas. **Window Bar Options** can add Optimal and actual best times for lap 1 and hot laps independently. All four totals default to off.

Optional **Show session Optimal** (Window Bar Options) adds a second theoretical total from completed laps recorded during this map visit, not saved records. It respects hot-lap pooling: standing starts never mix with hot laps; disabling pooling compares each lap position independently. It appears once every required sector has a time. Completed laps survive a restart, but leaving the map, changing lap count, resetting map records or reloading the plugin begins a new session. Incomplete laps are not sampled. No extra files are written.

**Show typical session sector loss** (Window Options) highlights the median of up to nine recent completed comparable laps minus your fastest session sector. It shows a dash until there are at least three samples; positive values indicate repeatable room for improvement, not a delta against your lifetime PB. Lap types and pooling match session Optimal. Both new options default to off.

Best combines individual sectors. By default Optimal adds the standing sectors once and the fastest hot lap sectors for every later lap. Disable pooling to compare each lap position independently. PB follows one complete race. Turbo uses the original STM replay order, including the final checkpoint of each lap. Replay times can differ slightly from medal thresholds.

Single-lap saves remain in BestCP. Each multilap count has a separate .laps-N.json file. The patch seeds records from complete race PBs saved by the 1.6.4 test build. Older merged records cannot reconstruct individual laps and are left alone.

## Build and test

Run node test.cjs with Node 18 or newer, then run Build.ps1 with Windows PowerShell. The tests simulate both game branches, including cumulative checkpoints, skipped frames, restarts and the 200 Turbo reference sequences. Verify in both games with Openplanet before shipping.

## Data credits

The original split table is from Best Checkpoints. Seven missing finish sectors were calculated from slopReplay replay totals. The 009 sequence was recovered from the cumulative checkpoint times in HuntingStats.

## Vehicle-specific records (MP4)

- By default, track the native environment car only. Unknown or conflicting model identities are ignored.
- Enable **Track alternate cars** in Data to record recognized Envimix car models separately. Their checkpoint, PB, lap and completed-session data never share a storage bucket with the vanilla car. The native playground-client car ID is used for live tracking. Contexts without trustworthy live identity can only contribute after a fresh matching finish ghost; uncertain or unknown attempts never enter a vanilla bucket.
- Existing map-only files stay exactly where they are. Since previous releases did not record the car model, these cannot be safely attributed to any car. Enable **View legacy records (read-only)** to see those original comparisons for the vanilla car without rewriting or automatically importing anything. Switch it off for clean vehicle-specific tracking.
- Turbo continues using its existing map records; no migration is required.
