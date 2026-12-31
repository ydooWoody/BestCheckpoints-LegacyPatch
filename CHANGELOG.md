## 1.10.0

- MP4 checkpoint and PB history is scoped to recognized car models; Envimix cannot overwrite vanilla records. Alternate cars are optional, unknown model contexts are ignored.
- Legacy map-only files remain untouched and can be viewed read-only through Data settings.
- Turbo keeps the same storage and behavior.

# Best Checkpoints - Legacy Patch 1.9.0

- Optional session Optimal uses only completed laps from the current map visit and respects the existing hot-lap pooling setting.
- Optional Typical loss column compares the median of up to nine recent completed comparable laps to the fastest session sector; requires three samples.
- Existing lifetime records and defaults are unchanged; session data stays in memory.

# 1.8.1

- Replaced the separate lap panel with checkpoint columns that switch automatically between lap 1 and hot laps.
- Choose sector, cumulative, Best, PB and speed comparisons in the original window settings.
- Optionally show optimal and fastest completed times for each lap type in the original bar.
- TM2 waits for the window size to settle before redrawing the HUD. Display edits no longer rebuild checkpoint records.
- Lap 2 onward uses the Hot label. Existing lap records and settings carry over.

TM2 can still pause when switching between fullscreen and windowed mode. This also occurred with the plugin unloaded.

Based on Best Checkpoints by MostlyADuck (James Owen). Legacy Patch by ydooWoody.
