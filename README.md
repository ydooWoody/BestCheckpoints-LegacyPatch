# Best Checkpoints - Legacy Patch

An independent TM2 and Turbo fork of [Best Checkpoints](https://github.com/jamesy012/OpenPlanet-BestCheckpoints) by **MostlyADuck (James Owen)**. Legacy Patch by ydooWoody. The original MIT license is included in the repository and package.

## Install

Close the game. Move any BestCheckpoints.op, BestCheckpointsPatched.op or matching source directory outside Plugins. Keep the BestCP directory. Install from slopMarket 1.2 or [download the package](https://github.com/ydooWoody/BestCheckpoints-LegacyPatch/releases/latest/download/BestCheckpoints-LegacyPatch.op) and place it in the appropriate folder.

- TM2 uses %USERPROFILE%\Openplanet4\Plugins
- Turbo uses %USERPROFILE%\OpenplanetTurbo\Plugins

The new plugin ID has separate display settings. Drag the panel with F3 open. Adjust Fit window to screen and the row limit in settings.

## Reading the table

On lap maps the First and Running rows show elapsed time through the last checkpoint, your fastest complete lap of that type, and the gap to that record at the same checkpoint. The target stays fixed during the lap. A completed lap counts even when you restart afterward. The Multilap settings let you hide either row, show just the active type, or enable record sectors, checkpoint speeds and their deltas.

Best combines individual sectors. By default Optimal adds the standing sectors once and the fastest running sectors for every later lap. Disable pooling to compare each lap position independently. PB follows one complete race. Turbo uses the original STM replay order, including the final checkpoint of each lap. Replay times can differ slightly from medal thresholds.

Single-lap saves remain in BestCP. Each multilap count has a separate .laps-N.json file. The patch seeds records from complete race PBs saved by the 1.6.4 test build. Older merged records cannot reconstruct individual laps and are left alone.

## Build and test

Run node test.cjs with Node 18 or newer, then run Build.ps1 with Windows PowerShell. The tests simulate both game branches, including cumulative checkpoints, skipped frames, restarts and the 200 Turbo reference sequences. Verify in both games with Openplanet before shipping.

## Data credits

The original split table is from Best Checkpoints. Seven missing finish sectors were calculated from slopReplay replay totals. The 009 sequence was recovered from the cumulative checkpoint times in HuntingStats.
