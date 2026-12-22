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

void DrawLapRow(const string &in label, int start, int count, const Record@[] &in best,
                const Record@[] &in reference) {
  int current = LapSum(currLapTimesRec, start, count);
  int record = LapSum(best, 0, lapWidth);
  int target = LapSum(reference, 0, count);
  UI::TableNextColumn();
  UI::Text(label);
  if (showLapTime) {
    UI::TableNextColumn();
    UI::Text(current > 0 ? Time::Format(current) : "-");
  }
  if (showLapRecord) {
    UI::TableNextColumn();
    UI::Text(record > 0 ? Time::Format(record) : "-");
  }
  if (showLapGap) {
    UI::TableNextColumn();
    if (target > 0 && current > 0) DrawDeltaText(current - target);
    else UI::Text("-");
  }
}

void DrawLapSummary() {
  if (showLapNumber) UI::Text("Lap " + (currentLap + 1) + "/" + numLaps +
      (currentLap == 0 ? "   Standing start" : "   Running start"));
  if ((!showOpening && !showRunning) || (!showLapTime && !showLapRecord && !showLapGap)) return;
  int cols = 1 + BoolToInt(showLapTime) + BoolToInt(showLapRecord) + BoolToInt(showLapGap);
  if (!UI::BeginTable("lap summary", cols, UI::TableFlags::SizingFixedFit)) return;
  UI::TableNextColumn();
  UI::Text("Lap");
  if (showLapTime) { UI::TableNextColumn(); UI::Text("Current"); }
  if (showLapRecord) { UI::TableNextColumn(); UI::Text("Best lap"); }
  if (showLapGap) { UI::TableNextColumn(); UI::Text("Delta"); }
  if (showOpening && (!activeLapOnly || currentLap == 0))
    DrawLapRow("First", 0, lapWidth > 0 ? Math::Min(currCP, lapWidth) : currCP, openingBest, openingReference);
  if (showRunning && (!activeLapOnly || currentLap > 0)) {
    int start = Math::Max(lapWidth, activeLapStart);
    if (currentLap > 1 && currCP == start) start -= lapWidth;
    int count = currentLap == 0 ? 0 : Math::Max(0, currCP - start);
    DrawLapRow("Running", start, count, runningBest, runningReference);
  }
  UI::EndTable();
}
