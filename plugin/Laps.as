// A reference is one complete lap, never a mix of fastest sectors.
Record@[] openingBest;
Record@[] runningBest;
Record@[] openingReference;
Record@[] runningReference;
int processedLaps = 0;

int LapSum(const Record@[] &in splits, int start, int count) {
  if (count <= 0 || start < 0 || start + count > int(splits.Length)) return 0;
  int total = 0;
  for (int i = 0; i < count; i++) total += splits[start + i].time;
  return total;
}

void ConsiderLap(Record@[] &inout best, const Record@[] &in source, int start) {
  int candidate = LapSum(source, start, lapWidth);
  int previous = LapSum(best, 0, lapWidth);
  if (candidate <= 0 || (previous > 0 && previous <= candidate)) return;
  best.Resize(0);
  for (int i = 0; i < lapWidth; i++) best.InsertLast(source[start + i]);
}

void ResetLapReferences() {
  openingReference = openingBest;
  runningReference = runningBest;
  processedLaps = 0;
}

void ClearLapBests() {
  openingBest = {};
  runningBest = {};
  ResetLapReferences();
}

// Keep the comparison fixed for the duration of each lap. A completed
// running lap becomes eligible as soon as the next one starts.
void TrackLaps() {
  if (!isMultiLap || lapWidth <= 0) return;
  while (processedLaps < numLaps && (processedLaps + 1) * lapWidth <= currCP) {
    int offset = processedLaps * lapWidth;
    if (processedLaps == 0) ConsiderLap(openingBest, currLapTimesRec, offset);
    else {
      runningReference = runningBest;
      ConsiderLap(runningBest, currLapTimesRec, offset);
    }
    processedLaps++;
  }
  if (currCP > processedLaps * lapWidth) runningReference = runningBest;
}

void SeedLapBests() {
  if (!isMultiLap || lapWidth <= 0 || int(pbTimesRec.Length) != lapWidth * numLaps) return;
  ConsiderLap(openingBest, pbTimesRec, 0);
  for (int lap = 1; lap < numLaps; lap++)
    ConsiderLap(runningBest, pbTimesRec, lap * lapWidth);
}

void WriteLap(const string &in key, const Record@[] &in splits) {
  if (lapWidth <= 0 || int(splits.Length) != lapWidth) return;
  Json::Value lap = Json::Array();
  for (int i = 0; i < lapWidth; i++) {
    Json::Value cp = Json::Object();
    cp["time"] = splits[i].time;
    cp["speed"] = splits[i].speed;
    cp["avg"] = splits[i].speedAverage;
    lap.Add(cp);
  }
  jsonData[key] = lap;
}

void ReadLap(const string &in key, Record@[] &inout best) {
  if (!jsonData.HasKey(key) || lapWidth <= 0) return;
  auto lap = jsonData[key];
  if (lap.GetType() != Json::Type::Array || int(lap.Length) != lapWidth) return;
  Record@[] candidate;
  for (int i = 0; i < lapWidth; i++) {
    auto cp = lap[i];
    if (!cp.HasKey("time") || !cp.HasKey("speed") || !cp.HasKey("avg") || int(cp["time"]) <= 0) return;
    candidate.InsertLast(Record(i + 1, cp["time"], cp["speed"], cp["avg"]));
  }
  ConsiderLap(best, candidate, 0);
}

// A running optimal always uses the fastest running sectors across laps,
// even when the full race is configured to keep lap positions separate.
int LapOptimal(bool running) {
  if (!isMultiLap || lapWidth <= 0) return 0;
  int total = 0;
  for (int cp = 0; cp < lapWidth; cp++) {
    int fastest = 0;
    if (running && cp < int(runningBest.Length)) fastest = runningBest[cp].time;
    if (!running && cp < int(openingBest.Length)) fastest = openingBest[cp].time;
    int end = running ? numLaps : 1;
    for (int lap = running ? 1 : 0; lap < end; lap++) {
      int i = lap * lapWidth + cp;
      if (i < int(storedBests.Length)) {
        int saved = storedBests[i].time;
        if (saved > 0 && (fastest == 0 || saved < fastest)) fastest = saved;
      }
      if (i < int(currLapTimesRec.Length)) {
        int live = currLapTimesRec[i].time;
        if (live > 0 && (fastest == 0 || live < fastest)) fastest = live;
      }
    }
    if (fastest == 0) return 0;
    total += fastest;
  }
  return total;
}

void LapTotal(const string &in label, int value) {
  if (value <= 0) return;
  UI::TableNextColumn();
  UI::Text(label + Time::Format(value));
}

int LapColumns() {
  if (!isMultiLap || !(currentLap == 0 ? showOpening : showRunning)) return 0;
  return BoolToInt(showLapSplits) + BoolToInt(showLapSplitGap) +
    BoolToInt(showLapGap) + BoolToInt(showLapBestGap) + BoolToInt(showLapPBGap) +
    BoolToInt(showLapSpeed) + BoolToInt(showLapSpeedGap) +
    BoolToInt(showLapAvg) + BoolToInt(showLapAvgGap);
}

void LapHeader(const string &in label, int width) {
  UI::TableNextColumn();
  SetMinWidth(width);
  UI::Text(label);
}

void LapHeaders(int timeWidth, int deltaWidth) {
  string name = currentLap == 0 ? "L1" : "Hot";
  if (showLapSplits) LapHeader(name + " PB", timeWidth);
  if (showLapSplitGap) LapHeader("vs " + name, deltaWidth);
  if (showLapGap) LapHeader(name + " +/-", deltaWidth);
  if (showLapBestGap) LapHeader("B vs " + name, deltaWidth);
  if (showLapPBGap) LapHeader("PB vs " + name, deltaWidth);
  if (showLapSpeed) LapHeader(name + " km/h", timeWidth);
  if (showLapSpeedGap) LapHeader(name + " S. Delta", deltaWidth);
  if (showLapAvg) LapHeader(name + " Avg", timeWidth);
  if (showLapAvgGap) LapHeader(name + " A. Delta", deltaWidth);
}

void LapCells(int i, const Record@[] &in reference, int cumulativeGap) {
  int cp = i - activeLapStart;
  bool valid = cp >= 0 && cp < int(reference.Length);
  bool live = valid && i < int(currLapTimesRec.Length);
  if (showLapSplits) {
    UI::TableNextColumn();
    if (valid) UI::Text(Time::Format(reference[cp].time));
  }
  if (showLapSplitGap) {
    UI::TableNextColumn();
    if (live) DrawDeltaText(currLapTimesRec[i].time - reference[cp].time);
  }
  if (showLapGap) {
    UI::TableNextColumn();
    if (live) DrawDeltaText(cumulativeGap);
  }
  if (showLapBestGap) {
    UI::TableNextColumn();
    if (valid && i < int(bestTimesRec.Length)) DrawDeltaText(bestTimesRec[i].time - reference[cp].time);
  }
  if (showLapPBGap) {
    UI::TableNextColumn();
    if (valid && i < int(pbTimesRec.Length)) DrawDeltaText(pbTimesRec[i].time - reference[cp].time);
  }
  if (showLapSpeed) {
    UI::TableNextColumn();
    if (valid && reference[cp].speed > 0) UI::Text("" + reference[cp].speed);
  }
  if (showLapSpeedGap) {
    UI::TableNextColumn();
    if (live && reference[cp].speed > 0 && currLapTimesRec[i].speed > 0)
      DrawSpeedDeltaText(reference[cp].speed - currLapTimesRec[i].speed);
  }
  if (showLapAvg) {
    UI::TableNextColumn();
    if (valid && reference[cp].speedAverage > 0) UI::Text("" + reference[cp].speedAverage);
  }
  if (showLapAvgGap) {
    UI::TableNextColumn();
    if (live && reference[cp].speedAverage > 0 && currLapTimesRec[i].speedAverage > 0)
      DrawSpeedDeltaText(reference[cp].speedAverage - currLapTimesRec[i].speedAverage);
  }
}
