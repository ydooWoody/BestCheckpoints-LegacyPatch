// Retain completed-session samples independently across car changes on the
// same map visit. No snapshot is ever persisted or reused across maps.
class CarSession {
  string scope;
  int width;
  int[] best, recent, count, cursor, loss;
  int[] hotBest, hotRecent, hotCount, hotCursor, hotLoss;
}
CarSession@[] carSessions;

void ClearCarSessions() { carSessions = {}; }
void CacheCarSession() {
  if (!DataCarScope(currentCarScope) || sessionWidth <= 0) return;
  CarSession@ found = null;
  for (uint i = 0; i < carSessions.Length; i++) {
    if (carSessions[i].scope == currentCarScope) { @found = carSessions[i]; break; }
  }
  if (found is null) {
    @found = CarSession();
    found.scope = currentCarScope;
    carSessions.InsertLast(found);
  }
  found.width = sessionWidth;
  found.best = sessionBest; found.recent = sessionRecent; found.count = sessionCount;
  found.cursor = sessionCursor; found.loss = sessionMedianLoss;
  found.hotBest = sessionHotBest; found.hotRecent = sessionHotRecent; found.hotCount = sessionHotCount;
  found.hotCursor = sessionHotCursor; found.hotLoss = sessionHotMedianLoss;
}
void RestoreCarSession() {
  for (uint i = 0; i < carSessions.Length; i++) {
    auto f = carSessions[i];
    if (f.scope != currentCarScope) continue;
    sessionWidth = f.width;
    sessionBest = f.best; sessionRecent = f.recent; sessionCount = f.count;
    sessionCursor = f.cursor; sessionMedianLoss = f.loss;
    sessionHotBest = f.hotBest; sessionHotRecent = f.hotRecent; sessionHotCount = f.hotCount;
    sessionHotCursor = f.hotCursor; sessionHotMedianLoss = f.hotLoss;
    break;
  }
}
