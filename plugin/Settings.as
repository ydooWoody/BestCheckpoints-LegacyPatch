[Setting category="Display Settings" name="Window visible" description="To adjust the position of the window, click and drag while the Openplanet overlay is visible."]
bool windowVisible = true;

[Setting category="Display Settings" name="Hide on hidden interface"]
bool hideWithIFace = false;

[Setting category="Display Settings" name="Window position"]
vec2 anchor = vec2(0, 780);

[Setting category="Display Settings" name="Lock window position" description="Prevents the window moving when click and drag or when the game window changes size."]
bool lockPosition = false;

[Setting category="Display Settings" name="Font face" description="To avoid a memory issue with loading a large number of fonts, you must reload the plugin for font changes to be applied."]
string fontFace = "";

[Setting category="Display Settings" name="Font size" min=8 max=48 description="To avoid a memory issue with loading a large number of fonts, you must reload the plugin for font changes to be applied."]
int fontSize = 16;

#if MP4
[Setting category="Data" name="Track alternate cars" description="Keep recognized Envimix car records separate. Off by default; unknown cars are always ignored."]
bool trackAlternateCars = false;

[Setting category="Data" name="View legacy records (read-only)" description="Show original map-only history for the vanilla car. These records may contain Envimix times. They are never changed or imported automatically."]
bool legacyHistoryView = false;
#endif

// ---------------- GENERAL SETTINGS ------------

[Setting category="Options" name="Enable logging" description="Write diagnostic messages to the Openplanet log."]
bool enableLogging = false;

[Setting category="Options" name="Pool hot lap sectors for Optimal" description="Share best splits across hot laps. Lap 1 always stays separate."]
bool multiLapOverride = true;

[Setting category="Options" name="Estimated time update" description="Should the estimated time display update during a run?"]
bool updatingEstimatedTime = true;

[Setting category="Options" name="Use actual splits for Best delta" description="Turn off to use your best hot lap sectors from this attempt."]
bool shouldCompareToCurrentLap = true;

[Setting category="Options" name="Fade small deltas" description="Use lighter colors near zero."]
bool shouldDeltaLerpColor = true;

[Setting category="Options" name="Blue for negative deltas" description="changes the negative delta from green to blue"]
bool shouldDeltaBeBlue = false;

[Setting category="Options" name="Dim the next checkpoint" description="Highlight the next checkpoint with darker text."]
bool darkenCurrentLap = true;

[Setting category="Options" name="Base estimate on Optimal" description="when off it uses the PB time as a base for estimated time, otherwise it'll use the optimal time"]
bool estimatedTimeUseOptimal = true;

// ---------------- TOP BAR ------------

[Setting category="Window Bar Options" name="Show Optimal" description="Adds theoretical/Optimal best time to the window header"]
bool showTheoreticalBest = true;

[Setting category="Window Bar Options" name="Show session Optimal" description="Combine the fastest sectors from completed laps in this map visit. Uses your existing hot-lap pooling setting. Nothing is written to disk."]
bool showSessionOptimal = false;

[Setting category="Window Bar Options" name="Show estimated time" description="Adds estimated finish time to the window header"]
bool showEstimated = true;

[Setting category="Window Bar Options" name="Show race PB" description="Uses the fastest full race recorded by this plugin."]
bool showPersonalBest = false;

[Setting category="Window Bar Options" name="Show Delta against PB" description="will match the value the game displays on the screen"]
bool showTopPBDelta = false;

[Setting category="Window Bar Options" name="Show delta against Best" description="will display the current delta against Best times"]
bool showTopBestDelta = false;

[Setting category="Window Bar Options" name="Current vs previous lap" description="will display the current delta against the last lap"]
bool showTopLapDelta = false;

[Setting category="Window Bar Options" name="Average speed since last checkpoint" description="will display the current average speed for this checkpoint"]
bool showTopCPAverageSpeed = false;

// ---------------- Main Display Settings ------------

[Setting category="Window Options" name="Show checkpoints" description="Adds a number to the left for each checkpoint in the map"]
bool showCheckpoints = true;

[Setting category="Window Options" name="Show current best times" description="Adds current best times to the window"]
bool showCurrentBest = false;

[Setting category="Window Options" name="Show current sectors" description="Adds current times to the window"]
bool showCurrent = false;

[Setting category="Window Options" name="Previous lap sectors" description="Adds last lap time to the window (only for multi lap)"]
bool showLastLap = false;

[Setting category="Window Options" name="Current vs previous lap sectors" description="Adds delta to the last lap to the window (only for multi lap)"]
bool showLastLapDelta = false;

[Setting category="Window Options" name="Best sectors" description="Adds best times to the window"]
bool showBest = true;

[Setting category="Window Options" name="Show typical session sector loss" description="Median of up to nine recent complete comparable laps minus the session best sector. Requires at least three samples."]
bool showSessionLoss = false;

[Setting category="Window Options" name="Current vs Best" description="Adds best delta to the window"]
bool showBestDelta = true;

[Setting category="Window Options" name="Race PB sectors" description="Adds personal best times to the window"]
bool showPB = true;

[Setting category="Window Options" name="Current vs race PB" description="Adds personal best delta to the window"]
bool showPBDelta = true;

[Setting category="Window Options" name="Color race PB at finish" description="Shows red on the PB times when it's below your pb"]
bool showPBColor = true;

[Setting category="Window Options" name="Best vs race PB" description="Adds best to personal best delta to the window"]
bool showBestPBDelta = false;


[Setting category="Display Settings" name="Maximum visible checkpoints" description="Maximum number of checkpoints allowed to be on screen"]//, min="3"]
int numCheckpointsOnScreen = 15;


// ---------------- Speed Display Settings ------------

[Setting category="Speed" name="Show checkpoint speed" description="shows the speed the car hit the checkpoint at"]
bool showCurrentSpeed = false;

[Setting category="Speed" name="Show last lap speed (multi lap)" description="Adds last lap speed to the window (only for multi lap)"]
bool showLastLapSpeed = false;

[Setting category="Speed" name="Show last lap speed Delta (multi lap)" description="Adds delta of the last lap speed to the window (only for multi lap)"]
bool showLastLapSpeedDelta = false;

[Setting category="Speed" name="Show best speed" description="Shows the highest speed you have gone through this checkpoint at"]
bool showBestSpeed = false;

[Setting category="Speed" name="Show best to current speed Delta" description="shows Delta between best and current speed"]
bool showBestSpeedDelta = false;

[Setting category="Speed" name="Show PB speed" description="Shows the speed you have gone through this checkpoint for the last stored PB"]
bool showPBSpeed = false;

[Setting category="Speed" name="Show PB to current speed Delta" description="shows Delta between last PB speed and current speed"]
bool showPBSpeedDelta = false;
//average speed
[Setting category="Speed" name="Show checkpoint average speed" description="shows the average speed the car hit the checkpoint at"]
bool showCurrentAverageSpeed = false;

[Setting category="Speed" name="Show last lap average speed (multi lap)" description="Adds last lap average speed to the window (only for multi lap)"]
bool showLastLapAverageSpeed = false;

[Setting category="Speed" name="Show last lap average speed Delta (multi lap)" description="Adds delta of the last lap average speed to the window (only for multi lap)"]
bool showLastLapAverageSpeedDelta = false;

[Setting category="Speed" name="Show best average speed" description="Shows the highest average speed you have gone through this checkpoint at"]
bool showBestAverageSpeed = false;

[Setting category="Speed" name="Show best to current average speed Delta" description="shows Delta between best and current average speed"]
bool showBestAverageSpeedDelta = false;

[Setting category="Speed" name="Show PB average speed" description="Shows the average speed you have gone through this checkpoint for the last stored PB"]
bool showPBAverageSpeed = false;

[Setting category="Speed" name="Show PB to current average speed Delta" description="shows Delta between last PB average speed and current average speed"]
bool showPBAverageSpeedDelta = false;

#if TURBO
// ---------------- comparison settings ------------
[Setting category="STM comparison" name="Show current to STM comparison" description="Displays the delta for the STM time to your current run"]
bool showSTMcomparison = true;
[Setting category="STM comparison" name="Show Best to STM comparison" description="Displays the delta for the STM time to your best times run"]
bool showBestSTMcomparison = true;
[Setting category="STM comparison" name="Show PB to STM comparison" description="Displays the delta for the STM time to your stored personal best"]
bool showPBSTMcomparison = true;
#endif

// ---------------- JSON Data settings ------------

[Setting category="Data" name="Save on disk" description="Turn off to read existing records without writing changes."]
bool saveData = true;

[Setting category="Data" name="Save race sectors only on finish" description="Require a full finish for race sectors. Completed lap records are saved at each lap line."]
bool saveWhenCompleted = true;

[Setting category="Data" name="Reset map records" description="This will clear the best times for this map (does not delete file)"]
bool resetMapData = false;
[Setting category="Display Settings" name="Fit window to screen" description="Use a smaller font for wide or tall tables and limit the number of rows around your current checkpoint."]
bool autoFit = true;

[Setting category="Window Bar Options" name="Show optimal lap 1" description="Fastest standing-start sectors combined."]
bool showOpeningOptimal = false;

[Setting category="Window Bar Options" name="Show optimal hot lap" description="Fastest sectors across all hot laps, even when race pooling is off."]
bool showRunningOptimal = false;

[Setting category="Window Bar Options" name="Show best lap 1" description="Fastest complete standing-start lap."]
bool showOpeningPB = false;

[Setting category="Window Bar Options" name="Show best hot lap" description="Fastest complete hot lap."]
bool showRunningPB = false;

[Setting category="Window Options" name="Show lap number in Cp heading" description="Uses the checkpoint heading on multilap maps."]
bool showLapNumber = true;

[Setting category="Window Options" name="Show current splits automatically on lap maps"]
bool autoLapCurrent = true;

[Setting category="Window Options" name="Enable lap 1 comparisons" description="Use your fastest complete standing start on lap 1."]
bool showOpening = true;

[Setting category="Window Options" name="Enable hot lap comparisons" description="Use your fastest complete hot lap from lap 2 onward."]
bool showRunning = true;

[Setting category="Window Options" name="Show lap record sectors" description="L1 PB or Hot PB shows sectors from the fastest complete lap of that type."]
bool showLapSplits = false;

[Setting category="Window Options" name="Current vs lap record (sector)" description="Sector delta at each checkpoint."]
bool showLapSplitGap = false;

[Setting category="Window Options" name="Current vs lap record (cumulative)" description="L1 +/- or Hot +/- shows time gained or lost since this lap started."]
bool showLapGap = true;

[Setting category="Window Options" name="Best vs lap record" description="Best sector minus the corresponding sector of the lap record."]
bool showLapBestGap = false;

[Setting category="Window Options" name="PB vs lap record" description="Race PB sector minus the corresponding sector of the lap record."]
bool showLapPBGap = false;

[Setting category="Speed" name="Show lap record speed"]
bool showLapSpeed = false;

[Setting category="Speed" name="Current vs lap record speed"]
bool showLapSpeedGap = false;

[Setting category="Speed" name="Show lap record average speed"]
bool showLapAvg = false;

[Setting category="Speed" name="Current vs lap record average speed"]
bool showLapAvgGap = false;
