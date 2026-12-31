int lastCpTime = 0;
int currentLap = 0;
// incrementing cp
int currCP = 0;

int finishRaceTime = 0;
// map data
int numCps = 0;
string currentMap;
int numLaps = 0;

class Record {
  int checkpointId = -1;
  int time;
  int speed;
  int speedAverage;

  Record(int checkpointId, int time, int speed, int speedAverage) {
    this.checkpointId = checkpointId;
    this.time = time;
    this.speed = speed;
    this.speedAverage = speedAverage;
  }

}

// storage
// this Race Best times
Record @[] currTimesRec;
// overall best times
Record @[] bestTimesRec;
Record @[] storedBests;
// personal best times (times for the personal best score)
Record @[] pbTimesRec;
int pbTime;

// storage of which checkpoint we have been through
Record @[] currLapTimesRec;
Record @[] lastLapTimesRec;

// speed Tracker
class SpeedTracker {
  int averageTotal;
  int averageNum;
  float interval = 0.0f;
  int lastCheck = -1;

  int GetNumEntries() { return averageNum; }

  int GetAverage() {
    int length = GetNumEntries();
    if (length == 0) {
      return 0;
    }
    return averageTotal / length;
  }

  void Reset() { CheckpointReset(); }
  void CheckpointReset() {
    averageTotal = 0;
    averageNum = 0;
    lastCheck = -1;
  }
  void AddSpeed(int speed) {
    averageTotal += speed;
    averageNum += 1;
    lastCheck = GetCurrentPlayerRaceTime();
  }
  // adds a new time if the last check time is atleast an interval behind
  void TryAddTime(int speed) {
    int checkTime = GetCurrentPlayerRaceTime() - int(interval * 1000.0f);
    if (checkTime > lastCheck) {
      // should take into account slowmo, average is skewed when slowmo is
      // affecting the car
      AddSpeed(speed);
    }
  }
};
SpeedTracker speedTracker;

// extra
bool waitForCarReset = true;

bool resetData = true;
int playerStartTime = -1;
bool firstLoad = false;
bool isMultiLap = false;
bool isFinished = false;

// font
string loadedFontFace = "";
int loadedFontSize = 0;
UI::Font@ font = null;

// file io
string jsonFile = '';
Json::Value jsonData = Json::Object();
string jsonVersion = "1.5";

// ui timing

bool isRenderingCurrentCheckpoint = false;

bool hasFinishedMap = false;
int lapWidth = 0;
int activeLapStart = 0;
UI::Font @compactFont;
bool compact = false;
bool lastPooling = true;

void DebugText(const string &in text) {
  if (enableLogging) {
    print(text);
  }
}

void Main() { lastPooling = multiLapOverride; LoadFont(); }
void OnDestroyed() { UpdateSaveBestData(); }

void ResetRace() {
  ResetLapReferences();
  sessionProcessedLaps = 0;
  sessionAttemptInvalid = false;
  currTimesRec = {};
  currLapTimesRec = {};
  lastLapTimesRec = {};
  isFinished = false;
  lastCpTime = currentLap = currCP = finishRaceTime = activeLapStart = 0;

  speedTracker.Reset();
}

void ResetCommon() {
  ClearLapBests();
  ResetSession();
  ResetRace();
  waitForCarReset = true;
  resetData = true;
  bestTimesRec = {};
  storedBests = {};
  pbTimesRec = {};
  pbTime = numCps = lapWidth = 0;
  hasFinishedMap = false;
  jsonData = Json::Object();
}

void CreateOrUpdateBestTime(int checkpoint, int time, int speed, int average) {
  Record sample(checkpoint, time, speed, average);
  if (checkpoint == int(storedBests.Length) + 1) storedBests.InsertLast(sample);
  else if (checkpoint > 0 && checkpoint <= int(storedBests.Length))
    MergeSplit(storedBests[checkpoint - 1], sample);
}

void CreateOrUpdatePBTime(int checkpoint, int time, int speed, int average) {
  pbTimesRec.InsertLast(Record(checkpoint, time, speed, average));
}

void UpdatePersonalBestTimes() {
  if (isFinished && finishRaceTime != 0 &&
      (finishRaceTime < pbTime || pbTime == 0)) {
    pbTime = finishRaceTime;
    pbTimesRec = {};
    for (uint i = 0; i < currLapTimesRec.Length; i++) {
      CreateOrUpdatePBTime(currLapTimesRec[i].checkpointId, currLapTimesRec[i].time,
                           currLapTimesRec[i].speed, currLapTimesRec[i].speedAverage);
    }
  }
}

void UpdateSaveBestData() {
  if (!currentCarWritable || (currentCarStrict && !isFinished) || currLapTimesRec.Length == 0 || (saveWhenCompleted && !isFinished)) return;
  for (uint i = 0; i < currLapTimesRec.Length; i++) {
    auto r = currLapTimesRec[i];
    CreateOrUpdateBestTime(int(i + 1), r.time, r.speed, r.speedAverage);
  }
  UpdatePersonalBestTimes();
  BuildBestView();
  SaveFile();
}

int GetLowestTime(int checkpoint) {
  int live = checkpoint;
  if (multiLapOverride && lapWidth > 0 && checkpoint >= lapWidth)
    live = lapWidth + checkpoint % lapWidth;
  int saved = checkpoint < int(bestTimesRec.Length) ? bestTimesRec[checkpoint].time : 0;
  if (live >= int(currTimesRec.Length)) return saved;
  int t = currTimesRec[live].time;
  return saved > 0 ? Math::Min(saved, t) : t;
}

CTrackManiaRaceNew @GetPlayground() {
  CTrackManiaRaceNew @playground =
      cast<CTrackManiaRaceNew>(GetApp().CurrentPlayground);
  return playground;
}
int GetCurrentGameTime() {
  auto playground = GetPlayground();
  if (playground is null || playground.Interface is null ||
      playground.Interface.ManialinkScriptHandler is null) {
    return -1;
  }

  // ); return aimsh.ArenaNow;
  return playground.Interface.ManialinkScriptHandler.GameTime;
}

CTrackManiaPlayer @GetPlayer() {
  auto playground = GetPlayground();
  if (playground is null || playground.GameTerminals.Length != 1) {
    return null;
  }
  return cast<CTrackManiaPlayer>(playground.GameTerminals[0].ControlledPlayer);
}
bool IsPlayerReady() {
  CTrackManiaPlayer @smPlayer = GetPlayer();
  if (smPlayer is null) {
    return false;
  }
  return smPlayer.RaceState == CTrackManiaPlayer::ERaceState::Running;
}
// current time for race
// not accurate for ui
int GetCurrentPlayerRaceTime() {
  return GetCurrentGameTime() - GetPlayerStartTime();
}

int GetPlayerSpeed() {
  CTrackManiaPlayer @smPlayer = GetPlayer();
  int speed = smPlayer.DisplaySpeed;
  if (speed == 0) {
    // backup incase DisplaySpeed is 0 #18
    speed = int(Math::Round(smPlayer.Speed * 3.6f));
  }
  return speed;
}

int GetPlayerStartTime() {
  CTrackManiaPlayer @smPlayer = GetPlayer();
  if (smPlayer is null) {
    return -1;
  }

#if MP4
  if (smPlayer.ScriptAPI is null) return -1;
  return smPlayer.ScriptAPI.RaceStartTime;
#else
  return smPlayer.RaceStartTime;
#endif
}
string GetMapId() {
#if MP4
  if (GetApp().RootMap is null) {
    return "";
  }
  return GetApp().RootMap.IdName;
#elif TURBO
  auto map = GetApp().Challenge;
  if (map is null || map.MapInfo is null) {
    return "";
  }
  return map.MapInfo.MapUid;
#endif
}

int CalculateEstimatedTime() {
  Record@[]@ estCompTimes = bestTimesRec;
  if (!estimatedTimeUseOptimal) @estCompTimes = pbTimesRec;

  if (int(estCompTimes.Length) != numCps) {
    return 0;
  }
  int currentFinishTime = 0;
  int currentLapTime = 0;
  for (int i = 0; i < int(estCompTimes.Length); i++) {
    if (currCP > i) {
      currentFinishTime += currLapTimesRec[i].time;
      currentLapTime += currLapTimesRec[i].time;
    } else {
      currentFinishTime += estimatedTimeUseOptimal ? GetLowestTime(i) : estCompTimes[i].time;
    }
  }

  // problem here in multiplayer matched when they end the cars timer keeps
  // going up
  if (updatingEstimatedTime && int(estCompTimes.Length) > currCP &&
      !isFinished && !waitForCarReset && GetCurrentPlayerRaceTime() > 0) {
    currentLapTime += estimatedTimeUseOptimal ? GetLowestTime(currCP) : estCompTimes[currCP].time;
    if (currentLapTime < GetCurrentPlayerRaceTime()) {
      int different = GetCurrentPlayerRaceTime() - currentLapTime;
      currentFinishTime += different;
    }
  }

  return currentFinishTime;
}

// file io
void LoadFile() {
  if (currentMap == "" || !DataCarScope(currentCarScope)) {
    return;
  }

  string baseFolder = IO::FromDataFolder('');
  string folder = baseFolder + 'BestCP';
  if (!IO::FolderExists(folder)) {
    IO::CreateFolder(folder);
    DebugText("Created folder: " + folder);
  }

  string key = currentMap + (isMultiLap ? '.laps-' + numLaps : '');
#if MP4
  if (!currentCarScope.StartsWith("legacy-")) {
    string carFolder = folder + "/CarScoped";
    if (!IO::FolderExists(carFolder)) IO::CreateFolder(carFolder);
    jsonFile = carFolder + "/" + key + "." + currentCarScope + ".json";
  } else {
    jsonFile = folder + "/" + key + ".json";
  }
#else
  jsonFile = folder + "/" + key + ".json";
#endif

  firstLoad = !IO::FileExists(jsonFile);

  DebugText("Loading - " + jsonFile + " newFile?" + firstLoad);

  if (firstLoad) {
    // file doesnt exist, dont load
    return;
  }

  IO::File f(jsonFile);
  f.Open(IO::FileMode::Read);
  auto content = f.ReadToEnd();
  f.Close();
  if (content == "" || content == "null") {
    DebugText("Invalid bestCPs file detected");
    jsonData = Json::Object();
  } else {
    jsonData = Json::FromFile(jsonFile);
  }

#if MP4
  if (!currentCarScope.StartsWith("legacy-") &&
      (!jsonData.HasKey("vehicleScope") || string(jsonData["vehicleScope"]) != currentCarScope)) {
    // Don't trust or overwrite a file placed in the wrong bucket.
    currentCarWritable = false;
    jsonData = Json::Object();
    warn("Best CP: ignored mismatched car history.");
    return;
  }
#endif
  if (jsonData.HasKey("version") && jsonData.HasKey("size")) {
    string version = jsonData["version"];
    float versionFloat = Text::ParseFloat(version);
    if (version >= "1.1") {
      numCps = jsonData["size"];
      if (jsonData.HasKey("lapWidth")) lapWidth = jsonData["lapWidth"];
      if (versionFloat >= 1.2) {
        pbTime = jsonData["pb"];
      }
      if (versionFloat >= 1.3) {
        hasFinishedMap = jsonData["finished"];
        DebugText("loaded finished map " + hasFinishedMap);
      } else {
        hasFinishedMap = pbTime > 1;
      }
      for (int i = 0; i < numCps; i++) {
        string key = "" + i;
        if (jsonData.HasKey(key)) {
          if (version == "1.0") {
            // 1.0 stored in seperate data, with no checkpoint index
            CreateOrUpdateBestTime(-1, jsonData[key], -1, -1);
          } else { // current
            int speed = 0;
            int pbSpeed = 0;
            int speedAverage = 0;
            int pbSpeedAverage = 0;
            if (versionFloat >= 1.4) {
              if (jsonData[key].HasKey("speed")) {
                speed = jsonData[key]["speed"];
              }
              if (jsonData[key].HasKey("pbSpeed")) {
                pbSpeed = jsonData[key]["pbSpeed"];
              }
            }
            if (versionFloat >= 1.5) {
              if (jsonData[key].HasKey("speedAverage")) {
                speedAverage = jsonData[key]["speedAverage"];
              }
              if (jsonData[key].HasKey("pbSpeedAverage")) {
                pbSpeedAverage = jsonData[key]["pbSpeedAverage"];
              }
            }
            if (jsonData[key].HasKey("cp")) {
              if (jsonData[key].HasKey("time")) {
                CreateOrUpdateBestTime(jsonData[key]["cp"],
                                       jsonData[key]["time"], speed,
                                       speedAverage);
              }
              if (versionFloat >= 1.2) {
                if (jsonData[key].HasKey("pbTime")) {
                  CreateOrUpdatePBTime(jsonData[key]["cp"],
                                       jsonData[key]["pbTime"], pbSpeed,
                                       pbSpeedAverage);
                }
              }
            }
          }
        } else {
          DebugText("json missing key " + i);
        }
        if (i >= int(storedBests.Length) || storedBests[i].checkpointId == -1) {
          DebugText("-1 checkpoint id, invalid file");
          ResetCommon();
          return;
        }
      }
    }
  } else {
    DebugText("invalid json file");
  }
}

void SaveFile() {
  firstLoad = false;

  if (jsonFile == "") {
    return;
  }

  if (!currentCarWritable || saveData == false) {
    return;
  }

  jsonData = Json::Object();

  jsonData["version"] = jsonVersion;
#if MP4
  jsonData["vehicleScope"] = currentCarScope;
#endif

  jsonData["lapWidth"] = lapWidth;
  if (isMultiLap) {
    WriteLap("openingBest", openingBest);
    WriteLap("runningBest", runningBest);
  }
  jsonData["size"] = storedBests.Length;
  jsonData["pb"] = pbTime;
  jsonData["finished"] = hasFinishedMap;

  for (uint i = 0; i < storedBests.Length; i++) {
    Json::Value arrayData = Json::Object();
    arrayData["cp"] = storedBests[i].checkpointId;

    arrayData["time"] = storedBests[i].time;
    arrayData["speed"] = storedBests[i].speed;
    arrayData["speedAverage"] = storedBests[i].speedAverage;
    if (pbTimesRec.Length > i) {
      arrayData["pbTime"] = pbTimesRec[i].time;
      arrayData["pbSpeed"] = pbTimesRec[i].speed;
      arrayData["pbSpeedAverage"] = pbTimesRec[i].speedAverage;
    }
    jsonData["" + i] = arrayData;
  }

  Json::ToFile(jsonFile, jsonData);
}

// During a device resize TM2 can report multiple transient sizes, including
// zero. Leave race updates alone and wait for a stable viewport to draw.
int viewportW = 0;
int viewportH = 0;
uint64 resumeHudAt = 0;

bool ViewportReady(int w, int h, uint64 now) {
  if (w < 1 || h < 1) {
    resumeHudAt = now + 150;
    return false;
  }
  if (viewportW != w || viewportH != h) {
    if (viewportW > 0) resumeHudAt = now + 150;
    viewportW = w;
    viewportH = h;
  }
  return now >= resumeHudAt;
}

void OnSettingsChanged() {
  if (resetMapData) {
    DebugText("saved data reset");
    resetMapData = false;

    if (currentCarWritable) {
      ResetCommon();
      SaveFile();
    }
  }

  // Display and position edits do not change any split records.
  if (lastPooling != multiLapOverride) {
    lastPooling = multiLapOverride;
    BuildBestView();
    RefreshLap();
  }
}

// modified https://github.com/Phlarx/tm-ultimate-medals
void Render() {
  if (!windowVisible || currentMap == "" || !DataCarScope(currentCarScope)) return;
  float scale = UI::GetScale();
  if (scale <= 0) return;
#if TURBO
  float screenW = Draw::GetWidth() / scale;
  float screenH = Draw::GetHeight() / scale;
#else
  float screenW = Display::GetWidth() / scale;
  float screenH = Display::GetHeight() / scale;
  if (!ViewportReady(int(screenW), int(screenH), Time::Now)) return;
#endif
  if (screenW < 1 || screenH < 1) return;
  auto app = cast<CTrackMania>(GetApp());

#if MP4
  auto map = app.RootMap;
#elif TURBO
  auto map = app.Challenge;
#endif

  if (map is null || map.MapInfo is null || currentMap == "") return;
  int timeWidth = 53;
  int deltaWidth = 60;

  // show theoretical after finishing all checkpoints
  bool shouldShowTheoretical =
      showTheoreticalBest && int(bestTimesRec.Length) == numCps;
  bool shouldShowEstimated = showEstimated &&
                             int(bestTimesRec.Length) == numCps && numCps > 0;
  bool shouldShowPersonalBest = showPersonalBest && pbTime != 0;
  bool shouldShowLastLapDelta = isMultiLap && numLaps != 1;
#if TURBO
  bool shouldShowSTMcomparison = STMRecordIndex >= 0;
#endif
  // number of cols we show checkpoint data for
  bool displayCurrent = showCurrent || (isMultiLap && autoLapCurrent) || (!hasFinishedMap && showBest && !showCurrentBest);
  int sessionOpt = showSessionOptimal ? SessionOptimal() : 0;
  int lapCols = LapColumns();
  int dataCols = lapCols + BoolToInt(showSessionLoss);
  int openingOpt = isMultiLap && showOpeningOptimal ? LapOptimal(false) : 0;
  int runningOpt = isMultiLap && showRunningOptimal ? LapOptimal(true) : 0;
  int openingPB = isMultiLap && showOpeningPB ? LapSum(openingBest, 0, lapWidth) : 0;
  int runningPB = isMultiLap && showRunningPB ? LapSum(runningBest, 0, lapWidth) : 0;
  int lapTotals = BoolToInt(openingOpt > 0) + BoolToInt(runningOpt > 0) +
                  BoolToInt(openingPB > 0) + BoolToInt(runningPB > 0);
  dataCols += BoolToInt(showCheckpoints);
  dataCols += BoolToInt(showCurrentBest);
  dataCols += BoolToInt(displayCurrent);
  dataCols += BoolToInt(shouldShowLastLapDelta && showLastLap);
  dataCols += BoolToInt(shouldShowLastLapDelta && showLastLapDelta);
  dataCols += BoolToInt(showBest);
  dataCols += BoolToInt(showBestDelta);
  dataCols += BoolToInt(showPB);
  dataCols += BoolToInt(showPBDelta);
  dataCols += BoolToInt(showBestPBDelta);
  // speed
  dataCols += BoolToInt(showCurrentSpeed);
  dataCols += BoolToInt(shouldShowLastLapDelta && showLastLapSpeed);
  dataCols += BoolToInt(shouldShowLastLapDelta && showLastLapSpeedDelta);
  dataCols += BoolToInt(showBestSpeed);
  dataCols += BoolToInt(showBestSpeedDelta);
  dataCols += BoolToInt(showPBSpeed);
  dataCols += BoolToInt(showPBSpeedDelta);
  // Average Speed
  dataCols += BoolToInt(showCurrentAverageSpeed);
  dataCols += BoolToInt(shouldShowLastLapDelta && showLastLapAverageSpeed);
  dataCols += BoolToInt(shouldShowLastLapDelta && showLastLapAverageSpeedDelta);
  dataCols += BoolToInt(showBestAverageSpeed);
  dataCols += BoolToInt(showBestAverageSpeedDelta);
  dataCols += BoolToInt(showPBAverageSpeed);
  dataCols += BoolToInt(showPBAverageSpeedDelta);
#if TURBO
  if (shouldShowSTMcomparison) {
    dataCols += BoolToInt(showSTMcomparison);
    dataCols += BoolToInt(showBestSTMcomparison);
    dataCols += BoolToInt(showPBSTMcomparison);
  }
#endif

  bool isDisplayingSomething =
      lapTotals > 0 || sessionOpt > 0 ||
      shouldShowEstimated || shouldShowTheoretical || shouldShowPersonalBest ||
      showTopBestDelta || (shouldShowLastLapDelta && showTopLapDelta) ||
      showTopCPAverageSpeed || showTopPBDelta || dataCols != 0;

  if (hideWithIFace) {
    auto playground = app.CurrentPlayground;
    if (playground is null || playground.Interface is null ||
        !UI::IsGameUIVisible()) {
      return;
    }
  }

  int rows = Math::Max(int(bestTimesRec.Length), currCP);
#if TURBO
  if (shouldShowSTMcomparison && !hasFinishedMap)
    rows = Math::Max(rows, int(STMRecords[STMRecordIndex].trackTimes.Length));
#endif
  if (isMultiLap) rows = lapWidth > 0 ? lapWidth : currCP;
  int visibleRows = Math::Min(rows, int(Math::Abs(numCheckpointsOnScreen)));
  int extraRows = (lapTotals + BoolToInt(sessionOpt > 0) + 1) / 2;
  compact = autoFit && compactFont !is null &&
      (dataCols * (fontSize * 4 + 10) > screenW * 0.38f ||
       (visibleRows + 4 + extraRows) * (fontSize + 5) > screenH * 0.34f);
  if (compact) {
    timeWidth = 40;
    deltaWidth = 45;
  }
  bool invalidRun = !isFinished && waitForCarReset;

  if (invalidRun) {
    UI::PushStyleColor(UI::Col::Text, vec4(1.0, 0.0, 0.0, 1.0));
  }

  if (isDisplayingSomething && windowVisible && map !is null &&
      map.MapInfo.MapUid != "") {
    if (lockPosition) {
      UI::SetNextWindowPos(int(anchor.x), int(anchor.y), UI::Cond::Always);
    } else {
      UI::SetNextWindowPos(int(anchor.x), int(anchor.y),
                           UI::Cond::FirstUseEver);
    }

    int windowFlags =
        UI::WindowFlags::NoTitleBar | UI::WindowFlags::NoCollapse |
        UI::WindowFlags::AlwaysAutoResize | UI::WindowFlags::NoDocking;
    if (!UI::IsOverlayShown()) {
      windowFlags |= UI::WindowFlags::NoInputs;
    }

    if (compact) UI::PushFont(compactFont);
    else UI::PushFont(font);
    if (autoFit) {
      int fit = int(screenH * 0.34f / Math::Max(1.0f, UI::GetTextLineHeightWithSpacing())) - 4 - extraRows;
      visibleRows = Math::Min(visibleRows, Math::Max(2, fit));
    }

    UI::Begin("Best Cp", windowFlags);
#if MP4
    if (currentCarScope.StartsWith("alternate-")) UI::Text("Car: " + currentCarScope.SubStr(10));
    if (currentCarScope.StartsWith("legacy-")) UI::Text("Legacy history (read-only)");
    else if (!currentCarWritable) UI::Text("Car history unavailable (read-only)");
#endif

    if (autoFit && !lockPosition && !UI::IsOverlayShown()) {
      vec2 pos = UI::GetWindowPos();
      vec2 size = UI::GetWindowSize();
      float x = Math::Max(0.0f, Math::Min(pos.x, screenW - size.x));
      float y = Math::Max(0.0f, Math::Min(pos.y, screenH - size.y));
      if (x != pos.x || y != pos.y) UI::SetWindowPos(vec2(x, y));
    }
    if (!lockPosition && UI::IsOverlayShown()) {
      vec2 moved = UI::GetWindowPos();
      if (moved.x != anchor.x || moved.y != anchor.y) anchor = moved;
    }

    UI::BeginGroup();

    int availableTopBar = Math::Min(dataCols, compact ? 4 : 6);
    if (availableTopBar % 2 == 1) {
      availableTopBar--;
    }
    if (availableTopBar < 2) {
      availableTopBar = 2;
    }

    if (UI::BeginTable("info", availableTopBar / 2,
                       UI::TableFlags::SizingFixedFit)) {
      PushPBColor();
      if (hasFinishedMap && shouldShowTheoretical) {
        UI::TableNextColumn();
        string text = "Optimal: ";
        text += "~" + Time::Format(OptimalTime());
        UI::Text(text);
      }

      LapTotal("Session opt: ~", sessionOpt);

      if (hasFinishedMap && shouldShowEstimated) {
        int time = isFinished ? finishRaceTime : CalculateEstimatedTime();
        if (time != 0) {
          UI::TableNextColumn();
          string text = "Estimated: ";
          text += "~" + Time::Format(time);
          UI::Text(text);
        }
      }

      if (hasFinishedMap && shouldShowPersonalBest) {
        UI::TableNextColumn();
        string text = "PB: ";
        text += Time::Format(pbTime);
        UI::Text(text);
      }

      if (hasFinishedMap && showTopPBDelta) {
        UI::TableNextColumn();
        string text = "PB Delta:";
        int delta = 0;
        for (uint i = 0; i < currTimesRec.Length; i++) {
          if (pbTimesRec.Length > i) {
            delta += currLapTimesRec[i].time - pbTimesRec[i].time;
          }
        }
        UI::Text(text);
        UI::SameLine();
        DrawDeltaText(delta);
      }
      PopPBColor();

      if (hasFinishedMap && showTopBestDelta) {
        UI::TableNextColumn();
        string text = "Best Delta:";
        int delta = 0;
        for (uint i = 0; i < currTimesRec.Length; i++) {
          if (bestTimesRec.Length > i) {
            delta += currLapTimesRec[i].time - bestTimesRec[i].time;
          }
        }
        UI::Text(text);
        UI::SameLine();
        DrawDeltaText(delta);
      }

      if (currentLap > 0 && showTopLapDelta) {
        UI::TableNextColumn();
        string text = "Lap Delta:";
        int delta = 0;
        for (int i = activeLapStart; i < currCP; i++)
          delta += currLapTimesRec[i].time - lastLapTimesRec[i].time;
        UI::Text(text);
        UI::SameLine();
        DrawDeltaText(delta);
      }

      if (showTopCPAverageSpeed) {
        UI::TableNextColumn();
        string text = "Average Speed: ";
        text += "" + speedTracker.GetAverage();
        UI::Text(text);
      }

      LapTotal("Optimal L1: ", openingOpt);
      LapTotal("Optimal Hot: ", runningOpt);
      LapTotal("Best L1: ", openingPB);
      LapTotal("Best Hot: ", runningPB);
      UI::EndTable();
    }

    if (dataCols != 0 &&
        UI::BeginTable("table", dataCols, UI::TableFlags::SizingFixedFit)) {

      {
        if (showCheckpoints) {
          UI::TableNextColumn();
          SetMinWidth(0);
          if (isMultiLap && showLapNumber) UI::Text("L" + (currentLap + 1) + "/" + numLaps);
          else UI::Text("Cp");
        }

        if (showCurrentBest) {
          UI::TableNextColumn();
          SetMinWidth(timeWidth);
          UI::Text("Current B.");
        }

        if (displayCurrent) {
          UI::TableNextColumn();
          SetMinWidth(timeWidth);
          UI::Text("Current");
        }

        if (lapCols > 0) LapHeaders(timeWidth, deltaWidth);
        if (showSessionLoss) LapHeader(compact ? "Med. loss" : "Typical loss", deltaWidth);
        if (shouldShowLastLapDelta) {
          if (showLastLap) {
            UI::TableNextColumn();
            SetMinWidth(timeWidth);
            UI::Text("Last Lap");
          }

          if (showLastLapDelta) {
            UI::TableNextColumn();
            SetMinWidth(timeWidth);
            UI::Text("Lap Delta");
          }
        }

        if (showBest) {
          UI::TableNextColumn();
          SetMinWidth(timeWidth);
          UI::Text("Best");
        }
        if (showBestDelta) {
          UI::TableNextColumn();
          SetMinWidth(deltaWidth);
          UI::Text("B. Delta");
        }

        PushPBColor();
        if (showPB) {
          UI::TableNextColumn();
          SetMinWidth(timeWidth);
          UI::Text("PB");
        }
        if (showPBDelta) {
          UI::TableNextColumn();
          SetMinWidth(deltaWidth);
          UI::Text("PB. Delta");
        }

        if (showBestPBDelta) {
          UI::TableNextColumn();
          SetMinWidth(deltaWidth);
          UI::Text("B-PB. Delta");
        }
        PopPBColor();

        if (showCurrentSpeed) {
          UI::TableNextColumn();
          SetMinWidth(deltaWidth);
          UI::Text("Speed");
        }
        if (shouldShowLastLapDelta) {
          if (showLastLapSpeed) {
            UI::TableNextColumn();
            SetMinWidth(deltaWidth);
            UI::Text("Lap Speed");
          }
          if (showLastLapSpeedDelta) {
            UI::TableNextColumn();
            SetMinWidth(deltaWidth);
            UI::Text("Lap S. Delta");
          }
        }
        if (showBestSpeed) {
          UI::TableNextColumn();
          SetMinWidth(deltaWidth);
          UI::Text("B. speed");
        }
        if (showBestSpeedDelta) {
          UI::TableNextColumn();
          SetMinWidth(deltaWidth);
          UI::Text("B. S. Delta");
        }

        PushPBColor();
        if (showPBSpeed) {
          UI::TableNextColumn();
          SetMinWidth(deltaWidth);
          UI::Text("PB. speed");
        }
        if (showPBSpeedDelta) {
          UI::TableNextColumn();
          SetMinWidth(deltaWidth);
          UI::Text("PB. S. Delta");
        }
        PopPBColor();

        if (showCurrentAverageSpeed) {
          UI::TableNextColumn();
          SetMinWidth(deltaWidth);
          UI::Text("A. speed");
        }
        if (shouldShowLastLapDelta) {
          if (showLastLapAverageSpeed) {
            UI::TableNextColumn();
            SetMinWidth(deltaWidth);
            UI::Text("Lap A. speed");
          }
          if (showLastLapAverageSpeedDelta) {
            UI::TableNextColumn();
            SetMinWidth(deltaWidth);
            UI::Text("Lap A. S. Delta");
          }
        }
        if (showBestAverageSpeed) {
          UI::TableNextColumn();
          SetMinWidth(deltaWidth);
          UI::Text("A. B. speed");
        }
        if (showBestAverageSpeedDelta) {
          UI::TableNextColumn();
          SetMinWidth(deltaWidth);
          UI::Text("A. B. S. Delta");
        }

        PushPBColor();
        if (showPBAverageSpeed) {
          UI::TableNextColumn();
          SetMinWidth(deltaWidth);
          UI::Text("A. PB. speed");
        }
        if (showPBAverageSpeedDelta) {
          UI::TableNextColumn();
          SetMinWidth(deltaWidth);
          UI::Text("A. PB. S. Delta");
        }
        PopPBColor();
#if TURBO
        if (shouldShowSTMcomparison) {
          if (showSTMcomparison) {
            UI::TableNextColumn();
            SetMinWidth(deltaWidth);
            UI::Text(compact ? "STM" : "STM Delta");
          }
          if (showBestSTMcomparison) {
            UI::TableNextColumn();
            SetMinWidth(deltaWidth);
            UI::Text(compact ? "B.STM" : "B.STM Delta");
          }
          if (showPBSTMcomparison) {
            UI::TableNextColumn();
            SetMinWidth(deltaWidth);
            UI::Text(compact ? "PB.STM" : "PB.STM Delta");
          }
        }
#endif
      } // end header

      int offset = Math::Max(0, Math::Min(rows - visibleRows,
                          currCP - activeLapStart - visibleRows / 2));
      Record@[]@ reference = openingReference;
      if (currentLap > 0) {
        if (currCP == activeLapStart) @reference = runningBest;
        else @reference = runningReference;
      }
      int cumulativeGap = 0;
      if (lapCols > 0 && showLapGap && offset > 0)
        cumulativeGap = LapSum(currLapTimesRec, activeLapStart, offset) - LapSum(reference, 0, offset);
      for (int q = 0; q < visibleRows; q++) {
        uint i = uint(activeLapStart + offset + q);
        UI::TableNextRow();
        isRenderingCurrentCheckpoint = int(i) == currCP && !isFinished &&
                                       !invalidRun && darkenCurrentLap;

        if (isRenderingCurrentCheckpoint) {
          UI::PushStyleColor(UI::Col::Text, vec4(0.7, 0.7, 0.7, 1.0));
        }

        // CP
        if (showCheckpoints) {
          UI::TableNextColumn();
          UI::Text("" + (int(i) - activeLapStart + 1));
        }

        if (showCurrentBest) {
          UI::TableNextColumn();
          if (currTimesRec.Length > i) {
            UI::Text(Time::Format(currTimesRec[i].time));
          }
        }

        if (displayCurrent) {
          UI::TableNextColumn();
          if (currLapTimesRec.Length > i) {
            UI::Text(Time::Format(currLapTimesRec[i].time));
          }
        }

        if (lapCols > 0) {
          int localCP = int(i) - activeLapStart;
          if (showLapGap && i < currLapTimesRec.Length && localCP < int(reference.Length))
            cumulativeGap += currLapTimesRec[i].time - reference[localCP].time;
          LapCells(int(i), reference, cumulativeGap);
        }

        if (showSessionLoss) {
          UI::TableNextColumn();
          int loss = SessionTypicalLoss(int(i));
          if (loss >= 0) DrawDeltaText(loss);
          else UI::Text("-");
        }

        if (shouldShowLastLapDelta) {
          if (showLastLap) {
            UI::TableNextColumn();
            if (currentLap != 0 && lastLapTimesRec.Length > i &&
                lastLapTimesRec[i].time != -1) {
              UI::Text(Time::Format(lastLapTimesRec[i].time));
            }
          }
          if (showLastLapDelta) {
            UI::TableNextColumn();
            if (currentLap != 0 && isCurrentCPValid(i) &&
                currLapTimesRec.Length > i && currLapTimesRec[i].time != -1 &&
                lastLapTimesRec.Length > i && lastLapTimesRec[i].time != -1) {
              int delta = currLapTimesRec[i].time - lastLapTimesRec[i].time;
              DrawDeltaText(delta);
            }
          }
        }

        // Best
        if (showBest) {
          UI::TableNextColumn();
          if (bestTimesRec.Length > i) {
            UI::Text(Time::Format(bestTimesRec[i].time));
          }
        }
        if (showBestDelta) {
          UI::TableNextColumn();
          if (bestTimesRec.Length > i && isCurrentCPValid(i)) {
            int delta = getCurrentCPTime(i) - bestTimesRec[i].time;
            DrawDeltaText(delta);
          }
        }

        if (pbTimesRec.Length > i) {
          PushPBColor();

          // Personal Best
          if (showPB) {
            UI::TableNextColumn();
            UI::Text(Time::Format(pbTimesRec[i].time));
          }
          if (showPBDelta) {
            UI::TableNextColumn();
            if (isCurrentCPValid(i)) {
              int delta = currLapTimesRec[i].time - pbTimesRec[i].time;
              DrawDeltaText(delta);
            }
          }

          if (showBestPBDelta) {
            UI::TableNextColumn();
            int compTime = pbTimesRec[i].time;
            int delta = compTime - bestTimesRec[i].time;
            DrawDeltaText(delta);
          }

          PopPBColor();
        } else {
          if (showPB) UI::TableNextColumn();
          if (showPBDelta) UI::TableNextColumn();
          if (showBestPBDelta) UI::TableNextColumn();
        }

        // speed
        if (showCurrentSpeed) {
          UI::TableNextColumn();
          if (currTimesRec.Length > i) {
            UI::Text("" + currTimesRec[i].speed);
          }
        }
        if (shouldShowLastLapDelta) {
          if (showLastLapSpeed) {
            UI::TableNextColumn();
            if (currentLap != 0 && lastLapTimesRec.Length > i &&
                lastLapTimesRec[i].speed != -1) {
              UI::Text("" + lastLapTimesRec[i].speed);
            }
          }
          if (showLastLapSpeedDelta) {
            UI::TableNextColumn();
            if (currentLap != 0 && isCurrentCPValid(i) &&
                currLapTimesRec.Length > i && currLapTimesRec[i].speed != -1 &&
                lastLapTimesRec.Length > i && lastLapTimesRec[i].speed != -1) {
              int delta = currLapTimesRec[i].speed - lastLapTimesRec[i].speed;
              DrawSpeedDeltaText(delta);
            }
          }
        }
        if (showBestSpeed) {
          UI::TableNextColumn();
          if (bestTimesRec.Length > i) {
            UI::Text("" + bestTimesRec[i].speed);
          }
        }
        if (showBestSpeedDelta) {
          UI::TableNextColumn();
          if (bestTimesRec.Length > i && currTimesRec.Length > i) {
            DrawSpeedDeltaText(bestTimesRec[i].speed - currTimesRec[i].speed);
          }
        }

        PushPBColor();
        if (showPBSpeed) {
          UI::TableNextColumn();
          if (pbTimesRec.Length > i) {
            UI::Text("" + pbTimesRec[i].speed);
          }
        }
        if (showPBSpeedDelta) {
          UI::TableNextColumn();
          if (pbTimesRec.Length > i && currTimesRec.Length > i) {
            DrawSpeedDeltaText(pbTimesRec[i].speed - currTimesRec[i].speed);
          }
        }
        PopPBColor();

        // speedAverage
        if (showCurrentAverageSpeed) {
          UI::TableNextColumn();
          if (currTimesRec.Length > i) {
            UI::Text("" + currTimesRec[i].speedAverage);
          }
        }
        if (shouldShowLastLapDelta) {
          if (showLastLapAverageSpeed) {
            UI::TableNextColumn();
            if (currentLap != 0 && lastLapTimesRec.Length > i &&
                lastLapTimesRec[i].speedAverage != -1) {
              UI::Text("" + lastLapTimesRec[i].speedAverage);
            }
          }
          if (showLastLapAverageSpeedDelta) {
            UI::TableNextColumn();
            if (currentLap != 0 && isCurrentCPValid(i) &&
                currLapTimesRec.Length > i &&
                currLapTimesRec[i].speedAverage != -1 &&
                lastLapTimesRec.Length > i &&
                lastLapTimesRec[i].speedAverage != -1) {
              int delta = currLapTimesRec[i].speedAverage -
                          lastLapTimesRec[i].speedAverage;
              DrawSpeedDeltaText(delta);
            }
          }
        }
        if (showBestAverageSpeed) {
          UI::TableNextColumn();
          if (bestTimesRec.Length > i) {
            UI::Text("" + bestTimesRec[i].speedAverage);
          }
        }
        if (showBestAverageSpeedDelta) {
          UI::TableNextColumn();
          if (bestTimesRec.Length > i && currTimesRec.Length > i) {
            DrawSpeedDeltaText(bestTimesRec[i].speedAverage -
                               currTimesRec[i].speedAverage);
          }
        }

        PushPBColor();
        if (showPBAverageSpeed) {
          UI::TableNextColumn();
          if (pbTimesRec.Length > i) {
            UI::Text("" + pbTimesRec[i].speedAverage);
          }
        }
        if (showPBAverageSpeedDelta) {
          UI::TableNextColumn();
          if (pbTimesRec.Length > i && currTimesRec.Length > i) {
            DrawSpeedDeltaText(pbTimesRec[i].speedAverage -
                               currTimesRec[i].speedAverage);
          }
        }
        PopPBColor();

#if TURBO
        if (shouldShowSTMcomparison) {
          if (showSTMcomparison) {
            UI::TableNextColumn();
            if (STMRecords[STMRecordIndex].trackTimes.Length > i &&
                currTimesRec.Length > i) {
              DrawDeltaText(currLapTimesRec[i].time -
                            STMRecords[STMRecordIndex].trackTimes[i]);
            }
          }
          if (showBestSTMcomparison) {
            UI::TableNextColumn();
            if (STMRecords[STMRecordIndex].trackTimes.Length > i &&
                bestTimesRec.Length > i) {
              DrawDeltaText(bestTimesRec[i].time -
                            STMRecords[STMRecordIndex].trackTimes[i]);
            }
          }
          if (showPBSTMcomparison) {
            UI::TableNextColumn();
            if (STMRecords[STMRecordIndex].trackTimes.Length > i &&
                pbTimesRec.Length > i) {
              DrawDeltaText(pbTimesRec[i].time -
                            STMRecords[STMRecordIndex].trackTimes[i]);
            }
          }
        }
#endif

        if (isRenderingCurrentCheckpoint) {
          UI::PopStyleColor();
          isRenderingCurrentCheckpoint = false;
        }
      } // end cp data

      UI::EndTable();
    }

    UI::EndGroup();

    UI::End();

    UI::PopFont();
  }

  if (invalidRun) {
    UI::PopStyleColor();
  }
}

void PushPBColor() {
  if (showPBColor && isFinished) {
    if (pbTime >= finishRaceTime) {
      UI::PushStyleColor(UI::Col::Text, vec4(1.0, 1.0, 1.0, 1.0));
    } else {
      UI::PushStyleColor(UI::Col::Text, vec4(1.0, 0.0, 0.0, 1.0));
    }
  }
}

void PopPBColor() {
  if (showPBColor && isFinished) {
    UI::PopStyleColor();
  }
}

vec4 lerpMap(float t, float min, float max, vec4 minCol, vec4 maxCol) {
  float value = (t - min) / (max - min);
  return Math::Lerp(minCol, maxCol, value);
}

void DrawDeltaText(int delta) {
  int scale = 1;
  if (!shouldDeltaLerpColor) {
    scale *= 0;
  }
  vec4 colorScale;
  if (isRenderingCurrentCheckpoint) {
    colorScale = vec4(0.8, 0.8, 0.8, 1.0);
  } else {
    colorScale = vec4(1.0, 1.0, 1.0, 1.0);
  }
  vec4 negDelta;
  vec4 negDeltaLight;
  vec4 posDelta = vec4(1.0, 0.0, 0.0, 1.0);
  vec4 posDeltaLight = vec4(1.0, 0.4, 0.4, 1.0);
  if (shouldDeltaBeBlue) {
    negDelta = vec4(0.4, 0.4, 1.0, 1.0);
    negDeltaLight = vec4(0.5, 0.5, 1.0, 1.0);
    // negDelta = negDeltaLight;
  } else {
    negDelta = vec4(0.0, 1.0, 0.0, 1.0);
    negDeltaLight = vec4(0.5, 1.0, 0.5, 1.0);
  }
  if (delta > 0) {
    UI::PushStyleColor(UI::Col::Text, lerpMap(delta, 0, 100 * scale + 1,
                                              posDeltaLight * colorScale,
                                              posDelta * colorScale));
    UI::Text("+" + Time::Format(delta));
  } else if (delta == 0) {
    UI::PushStyleColor(UI::Col::Text, negDelta * colorScale);
    UI::Text(Time::Format(0));
  } else {
    UI::PushStyleColor(UI::Col::Text, lerpMap(delta, -100 * scale - 1, 0,
                                              negDelta * colorScale,
                                              negDeltaLight * colorScale));
    UI::Text("-" + Time::Format(-delta));
  }
  UI::PopStyleColor();
}

void DrawSpeedDeltaText(int delta) {
  int scale = 1;
  if (!shouldDeltaLerpColor) {
    scale *= 0;
  }
  vec4 colorScale;
  if (isRenderingCurrentCheckpoint) {
    colorScale = vec4(0.8, 0.8, 0.8, 1.0);
  } else {
    colorScale = vec4(1.0, 1.0, 1.0, 1.0);
  }
  vec4 negDelta;
  vec4 negDeltaLight;
  vec4 posDelta = vec4(1.0, 0.0, 0.0, 1.0);
  vec4 posDeltaLight = vec4(1.0, 0.4, 0.4, 1.0);
  if (shouldDeltaBeBlue) {
    negDelta = vec4(0.4, 0.4, 1.0, 1.0);
    negDeltaLight = vec4(0.5, 0.5, 1.0, 1.0);
    // negDelta = negDeltaLight;
  } else {
    negDelta = vec4(0.0, 1.0, 0.0, 1.0);
    negDeltaLight = vec4(0.5, 1.0, 0.5, 1.0);
  }
  if (delta > 0) {
    UI::PushStyleColor(UI::Col::Text, lerpMap(delta, 0, 50 * scale + 1,
                                              posDeltaLight * colorScale,
                                              posDelta * colorScale));
    UI::Text("-" + delta);
  } else if (delta == 0) {
    UI::PushStyleColor(UI::Col::Text, negDelta * colorScale);
    UI::Text("+" + -delta);
  } else {
    UI::PushStyleColor(UI::Col::Text,
                       lerpMap(delta, -50 * scale - 1, 0, negDelta * colorScale,
                               negDeltaLight * colorScale));
    UI::Text("+" + -delta);
  }
  UI::PopStyleColor();
}

bool isCurrentCPValid(uint index) {
  if (shouldCompareToCurrentLap) {
    return currLapTimesRec.Length > index;
  } else {
    return currTimesRec.Length > index;
  }
}

int getCurrentCPTime(int index) {
  if (isCurrentCPValid(index)) { // useless check?
    if (shouldCompareToCurrentLap) {
      return currLapTimesRec[index].time;
    } else {
      return currTimesRec[index].time;
    }
  }
  return -1;
}

void SetMinWidth(int width) {
  UI::PushStyleVar(UI::StyleVar::ItemSpacing, vec2(0, 0));
  UI::Dummy(vec2(width, 0));
  UI::PopStyleVar();
}

void LoadFont() {
  string fontFaceToLoad = fontFace.Length == 0 ? "DroidSans.ttf" : fontFace;
  if (fontFaceToLoad != loadedFontFace || fontSize != loadedFontSize) {
    @font = UI::LoadFont(fontFaceToLoad, fontSize);
    @compactFont = UI::LoadFont(fontFaceToLoad, Math::Max(8, fontSize * 4 / 5));
    if (font !is null) {
      loadedFontFace = fontFaceToLoad;
      loadedFontSize = fontSize;
    }
  }
}

// HELPERS

int BoolToInt(bool value) {
  if (value) {
    return 1;
  }
  return 0;
}

