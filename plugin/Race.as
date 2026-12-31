// Race arrays use absolute checkpoint order, including every lap line.
// Only best splits share a reference across flying laps. PB stays chronological.
void MergeSplit(Record@ best, Record@ sample) {
  best.time = Math::Min(best.time, sample.time);
  best.speed = Math::Max(best.speed, sample.speed);
  best.speedAverage = Math::Max(best.speedAverage, sample.speedAverage);
}

// Pool copies for display only. The save file retains per-lap records.
void BuildBestView() {
  bestTimesRec = {};
  for (uint i = 0; i < storedBests.Length; i++) {
    auto r = storedBests[i];
    if (multiLapOverride && lapWidth > 0 && int(i) >= 2 * lapWidth) {
      auto running = bestTimesRec[lapWidth + int(i) % lapWidth];
      MergeSplit(running, r);
      bestTimesRec.InsertLast(running);
    } else {
      bestTimesRec.InsertLast(Record(r.checkpointId, r.time, r.speed, r.speedAverage));
    }
  }
}

int OptimalTime() {
  int total = 0;
  for (int i = 0; i < numCps; i++) {
    int t = GetLowestTime(i);
    if (t <= 0) return 0;
    total += t;
  }
  return total;
}

void AddSplit(int stamp, int speed, int average) {
  if (stamp <= lastCpTime || stamp <= 0) return;
  int duration = stamp - lastCpTime;
  lastCpTime = stamp;
  currCP++;
  currLapTimesRec.InsertLast(Record(currCP, duration, speed, average));
  currTimesRec.InsertLast(Record(currCP, duration, speed, average));
  speedTracker.CheckpointReset();
}

// Derive the lap length from a real crossing, or from the complete race.
// Rebuild the previous-lap column even when the lap flag arrives a frame late.
void SetLapWidth(int width) {
  if (width <= 0 || width == lapWidth) return;
  if (lapWidth > 0) {
    ClearLapBests();
    ResetSession();
  }
  lapWidth = width;
  numCps = width * numLaps;
  if (hasFinishedMap && int(bestTimesRec.Length) != numCps) {
    bestTimesRec = {};
    storedBests = {};
    pbTimesRec = {};
    pbTime = 0;
    hasFinishedMap = false;
  }
  BuildBestView();
  lastLapTimesRec = {};
}

void RefreshLap() {
  if (!isMultiLap || lapWidth <= 0) return;
  currentLap = Math::Min(numLaps - 1, currCP / lapWidth);
  activeLapStart = currentLap * lapWidth;
  while (int(lastLapTimesRec.Length) < currCP + lapWidth) {
    int prev = int(lastLapTimesRec.Length) - lapWidth;
    if (prev < 0) lastLapTimesRec.InsertLast(Record(0, -1, -1, -1));
    else lastLapTimesRec.InsertLast(currLapTimesRec[prev]);
  }
  for (int i = lapWidth; i < currCP; i++) {
    auto r = currLapTimesRec[i];
    currTimesRec[i].time = r.time;
    currTimesRec[i].speed = r.speed;
    currTimesRec[i].speedAverage = r.speedAverage;
  }
  if (!multiLapOverride) return;
  for (int i = 2 * lapWidth; i < currCP; i++)
    MergeSplit(currTimesRec[lapWidth + i % lapWidth], currLapTimesRec[i]);
  for (int i = 2 * lapWidth; i < currCP; i++)
    MergeSplit(currTimesRec[i], currTimesRec[lapWidth + i % lapWidth]);
}

bool PromoteDeferredCar(int stamp) {
  string verified = VerifiedFinishScope(stamp);
  if (verified == "") return false; // recorded ghost can arrive a frame later
  if (verified == "ignored") {
    ResetRace();
    resetData = true;
    isFinished = true;
    return false;
  }
  Record@[] raw = currLapTimesRec;
  Record@[] live = currTimesRec;
  int pendingCount = currCP;
  ResetCommon();
  currentCarScope = verified;
  currentCarWritable = WritableCarScope(verified);
  jsonFile = "";
  LoadFile();
  if (hasFinishedMap && numCps != pendingCount) {
    // Never merge changed checkpoint layouts into an existing bucket.
    resetData = true;
    isFinished = true;
    return false;
  }
  if (isMultiLap && lapWidth > 0) {
    ReadLap("openingBest", openingBest);
    ReadLap("runningBest", runningBest);
    SeedLapBests();
    ResetLapReferences();
  }
  BuildBestView();
  RestoreCarSession();
  currLapTimesRec = raw;
  currTimesRec = live;
  currCP = pendingCount;
  lastCpTime = stamp;
  resetData = waitForCarReset = false;
  return true;
}

void Update(float dt) {
  string uid = GetMapId();
#if MP4
  auto map = GetApp().RootMap;
#else
  auto map = GetApp().Challenge;
#endif
  int laps = 1;
  if (map !is null && map.TMObjective_IsLapRace && int(map.TMObjective_NbLaps) > 1)
    laps = int(map.TMObjective_NbLaps);

  auto pg = GetPlayground();
  if (pg !is null && map !is null && int(pg.LapCount) > 1 && int(pg.LapCount) < 10000)
    laps = int(pg.LapCount);

  string scope = ResolveCarScope();
#if MP4
  // A car or history-mode change during a run must not re-read the already
  // crossed native checkpoints under a different bucket. Wait for a restart.
  int scopeStart = GetPlayerStartTime();
  auto scopePlayer = GetPlayer();
  if (scope == "deferred" && uid == currentMap && isFinished && scopeStart == playerStartTime && scopePlayer !is null && scopePlayer.RaceState == CTrackManiaPlayer::ERaceState::Finished) scope = currentCarScope;
  if (uid != "" && uid == currentMap && scope != currentCarScope &&
      playerStartTime >= 0 && scopeStart == playerStartTime && !isFinished) {
    blockedScopeMap = uid;
    blockedScopeStart = scopeStart;
  }
  if (blockedScopeMap == uid && blockedScopeStart == scopeStart) scope = "";
  else {
    blockedScopeMap = "";
    blockedScopeStart = -1;
  }
#endif
  if (scope == "") uid = "";
  if (uid != currentMap || laps != numLaps || scope != currentCarScope || resolvedCarStrict != currentCarStrict) {
    // Never save a partial attempt across an identity change on the same map.
    if (scope == currentCarScope && resolvedCarStrict == currentCarStrict) UpdateSaveBestData();
    if (uid == currentMap && laps == numLaps) CacheCarSession();
    else ClearCarSessions();
    ResetCommon();
    currentMap = uid;
    currentCarScope = scope;
    currentCarStrict = resolvedCarStrict;
    currentCarWritable = WritableCarScope(scope);
    jsonFile = "";
    numLaps = laps;
    isMultiLap = laps > 1;
    LoadFile();
    if (isMultiLap && lapWidth > 0) {
      ReadLap("openingBest", openingBest);
      ReadLap("runningBest", runningBest);
      SeedLapBests();
      ResetLapReferences();
    }
    if (isMultiLap && lapWidth > 0) numCps = lapWidth * numLaps;
    BuildBestView();
    RestoreCarSession();
#if TURBO
    STMRecordIndex = -1;
#endif
  }
  if (uid == "") return;
#if TURBO
  if (STMRecordIndex < 0) UpdateSTMRecordIndex();
#endif
  auto player = GetPlayer();
  if (player is null) return;
  bool finished = player.RaceState == CTrackManiaPlayer::ERaceState::Finished;
  if (!finished && !IsPlayerReady()) {
    resetData = true;
    waitForCarReset = false;
    return;
  }
#if MP4
  auto api = player.ScriptAPI;
  if (api is null) return;
#else
  auto api = player;
#endif
  int start = int(api.RaceStartTime);
  if (!finished && (resetData || start != playerStartTime || isFinished)) {
    if (!isFinished) UpdateSaveBestData();
    ResetRace();
    resetData = waitForCarReset = false;
    playerStartTime = start;
    RememberRaceGhost();
  }
  if (isFinished || resetData) return;

  int stamp = int(player.CurCheckpointRaceTime);
  if (stamp == 0x7fffffff) stamp = -1;
  int before = currCP;
  int speed = GetPlayerSpeed();
  speedTracker.TryAddTime(speed);
  // Recover intermediate checkpoints skipped between frames. The live stamp
  // may include the line before CurRace does, or survive after it clears.
  auto race = api.CurRace;
  if (race !is null) {
    if (finished && race.Time > stamp && race.Time < 0x7fffffff) stamp = race.Time;
    if (race.Checkpoints.Length > 0) {
      int tail = race.Checkpoints[race.Checkpoints.Length - 1];
      if (tail > stamp && tail < 0x7fffffff) stamp = tail;
    }
    for (uint i = uint(currCP); i < race.Checkpoints.Length; i++) {
      int t = race.Checkpoints[i];
      if (t > lastCpTime && t < stamp) AddSplit(t, 0, 0);
    }

  }
  AddSplit(stamp, speed, speedTracker.GetAverage());
  if (currCP == 0) return;
  if (isMultiLap && lapWidth == 0 && !finished) {
    int lapTime = int(player.CurCheckpointLapTime);
    int boundary = lapTime > 0 ? stamp - lapTime : 0;
    int line = int(api.LapStartTime) - start;
    if (line > 0 && line <= stamp) boundary = line;
    if (boundary > 0 && boundary <= stamp) {
      int elapsed = 0;
      for (int i = 0; i < currCP; i++) {
        elapsed += currLapTimesRec[i].time;
        if (elapsed == boundary) {
          int completed = Math::Max(1, int(player.CurrentNbLaps));
          if (completed > 0 && (i + 1) % completed == 0)
            SetLapWidth((i + 1) / completed);
          break;
        }
      }
    }
    if (lapWidth == 0 && int(player.CurrentNbLaps) == 1) {
      int passed = api.CurLap is null ? 0 : int(api.CurLap.Checkpoints.Length);
      SetLapWidth(passed > 0 && passed < currCP ? currCP - passed : currCP);
    }
  }
  int expectedSessionCPs = sessionWidth > 0 ? sessionWidth * numLaps : (hasFinishedMap ? numCps : 0);
  bool validSessionFinish = !finished || expectedSessionCPs == 0 || expectedSessionCPs == currCP;
  if (finished) {
    if (stamp <= 0 || stamp != lastCpTime || currCP % numLaps != 0) return;
    if (currentCarScope == "deferred") {
      if (!PromoteDeferredCar(stamp)) return;
    } else if (!FinishModelMatches(currentCarScope, stamp)) {
      // A conflicting completed ghost means this attempt cannot contribute.
      // Reload the existing bucket; do not commit any candidate splits.
      ResetCommon();
      LoadFile();
      if (isMultiLap && lapWidth > 0) {
        ReadLap("openingBest", openingBest);
        ReadLap("runningBest", runningBest);
        SeedLapBests();
        ResetLapReferences();
      }
      BuildBestView();
      resetData = true;
      isFinished = true;
      return;
    }
    if (lapWidth > 0 && hasFinishedMap && currCP != lapWidth * numLaps) return;
    if (isMultiLap) SetLapWidth(currCP / numLaps);
    numCps = currCP;
    isFinished = hasFinishedMap = true;
    finishRaceTime = lastCpTime;
  }
  if (before != currCP || finished || (lapWidth > 0 && lastLapTimesRec.Length == 0))
    RefreshLap();
  int previousCount = processedLaps;
  if (currentCarStrict && !finished) return;
  if (currentCarWritable) TrackLaps();
  int confirmedLaps = isFinished ? numLaps : Math::Max(0, Math::Min(numLaps, int(player.CurrentNbLaps)));
  // When the native checkpoint list is available, reject an inconsistent
  // cumulative sequence before sampling a completed lap. A missing list is
  // allowed: the original game may clear it at the finish.
  if (SessionPending(confirmedLaps) && race !is null && race.Checkpoints.Length > 0) {
    int elapsed = 0;
    int compare = Math::Min(currCP, int(race.Checkpoints.Length));
    for (int i = 0; i < compare; i++) {
      elapsed += currLapTimesRec[i].time;
      if (race.Checkpoints[i] != elapsed) {
        sessionAttemptInvalid = true;
        break;
      }
    }
  }
  TrackSession(validSessionFinish, confirmedLaps);
  if (finished) UpdateSaveBestData();
  else if (previousCount != processedLaps) SaveFile();
}

