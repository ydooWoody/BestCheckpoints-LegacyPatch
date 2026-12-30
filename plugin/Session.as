// Session statistics stay in memory. Only complete laps enter either the best
// sector or the rolling sample; abandoned partial laps cannot bias the result.
int sessionWidth = 0;
int sessionProcessedLaps = 0;
bool sessionAttemptInvalid = false;
int[] sessionBest;
int[] sessionRecent;
int[] sessionCount;
int[] sessionCursor;
int[] sessionMedianLoss;
int[] sessionHotBest;
int[] sessionHotRecent;
int[] sessionHotCount;
int[] sessionHotCursor;
int[] sessionHotMedianLoss;

void ResetSession() {
  sessionWidth = 0;
  sessionProcessedLaps = 0;
  sessionBest = {};
  sessionRecent = {};
  sessionCount = {};
  sessionCursor = {};
  sessionMedianLoss = {};
  sessionHotBest = {};
  sessionHotRecent = {};
  sessionHotCount = {};
  sessionHotCursor = {};
  sessionHotMedianLoss = {};
}

void ObserveSessionSector(int i, int value, int[] &inout best, int[] &inout recent,
                          int[] &inout count, int[] &inout cursor, int[] &inout loss) {
  if (i < 0 || value <= 0) return;
  if (i >= int(best.Length)) {
    best.Resize(i + 1);
    recent.Resize((i + 1) * 9);
    count.Resize(i + 1);
    cursor.Resize(i + 1);
    loss.Resize(i + 1);
  }
  if (best[i] <= 0 || value < best[i]) best[i] = value;
  int slotBase = i * 9;
  recent[slotBase + cursor[i]] = value;
  cursor[i] = (cursor[i] + 1) % 9;
  count[i] = Math::Min(9, count[i] + 1);

  // Median of the last nine comparable completed laps (at least three).
  // Recompute only at a completed lap, never on every render frame.
  loss[i] = -1;
  if (count[i] < 3) return;
  int[] sorted;
  for (int j = 0; j < count[i]; j++) {
    sorted.InsertLast(recent[slotBase + j]);
    for (int k = j; k > 0 && sorted[k] < sorted[k - 1]; k--) {
      int tmp = sorted[k];
      sorted[k] = sorted[k - 1];
      sorted[k - 1] = tmp;
    }
  }
  int lower = sorted[(count[i] - 1) / 2];
  int upper = sorted[count[i] / 2];
  loss[i] = lower + (upper - lower) / 2 - best[i];
}

bool RecordSessionLap(int lap, int width) {
  if (lap < 0 || lap >= numLaps || width <= 0) return false;
  if (sessionWidth > 0 && sessionWidth != width) return false;
  int start = lap * width;
  if (start + width > int(currLapTimesRec.Length)) return false;
  // Validate the entire lap before recording any of it.
  for (int cp = 0; cp < width; cp++) {
    auto r = currLapTimesRec[start + cp];
    if (r is null || r.checkpointId != start + cp + 1 || r.time <= 0) return false;
  }
  sessionWidth = width;
  for (int cp = 0; cp < width; cp++) {
    int i = start + cp;
    int value = currLapTimesRec[i].time;
    ObserveSessionSector(i, value, sessionBest, sessionRecent, sessionCount,
                         sessionCursor, sessionMedianLoss);
    if (lap > 0)
      ObserveSessionSector(cp, value, sessionHotBest, sessionHotRecent, sessionHotCount,
                           sessionHotCursor, sessionHotMedianLoss);
  }
  return true;
}

bool SessionPending(int confirmedLaps) {
  if (sessionAttemptInvalid) return false;
  if (!isMultiLap) return isFinished && sessionProcessedLaps == 0;
  return lapWidth > 0 && sessionProcessedLaps < confirmedLaps &&
         (sessionProcessedLaps + 1) * lapWidth <= currCP;
}

void TrackSession(bool validFinish, int confirmedLaps) {
  if (sessionAttemptInvalid) return;
  if (isMultiLap) {
    if (lapWidth <= 0) return;
    // A completed hot/standing lap is eligible even if the driver later restarts.
    while (sessionProcessedLaps < confirmedLaps && sessionProcessedLaps < numLaps &&
           (sessionProcessedLaps + 1) * lapWidth <= currCP) {
      if (isFinished && !validFinish) return;
      RecordSessionLap(sessionProcessedLaps, lapWidth);
      sessionProcessedLaps++;
    }
  } else if (isFinished && validFinish && sessionProcessedLaps == 0 && currCP == numCps) {
    RecordSessionLap(0, numCps);
    sessionProcessedLaps = 1;
  }
}

// Use the same pooling rule as lifetime Optimal, without reading saved records.
int SessionOptimal() {
  if (sessionWidth <= 0 || numLaps <= 0 || sessionWidth > 0x7fffffff / numLaps) return 0;
  int total = 0;
  for (int i = 0; i < sessionWidth * numLaps; i++) {
    int value = 0;
    if (isMultiLap && multiLapOverride && i >= sessionWidth) {
      int cp = i % sessionWidth;
      if (cp < int(sessionHotBest.Length)) value = sessionHotBest[cp];
    } else if (i < int(sessionBest.Length)) {
      value = sessionBest[i];
    }
    if (value <= 0 || total > 0x7fffffff - value) return 0;
    total += value;
  }
  return total;
}

int SessionTypicalLoss(int i) {
  if (i < 0 || sessionWidth <= 0 || i >= sessionWidth * numLaps) return -1;
  if (isMultiLap && multiLapOverride && i >= sessionWidth) {
    int cp = i % sessionWidth;
    if (cp < int(sessionHotCount.Length) && sessionHotCount[cp] >= 3)
      return sessionHotMedianLoss[cp];
  } else if (i < int(sessionCount.Length) && sessionCount[i] >= 3) {
    return sessionMedianLoss[i];
  }
  return -1;
}
