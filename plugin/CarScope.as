// MP4 car scope: use mannequin/model identifiers exposed by the map, mode
// and title, not skin names. Unknown or contradictory identity fails closed.
// Legacy map-only data is never automatically imported into a verified bucket.
string currentCarScope = "";
bool currentCarWritable = false;
bool currentCarStrict = false;
bool resolvedCarStrict = false;
string blockedScopeMap = "";
int blockedScopeStart = -1;
bool DataCarScope(string scope) { return scope != "" && scope != "deferred" && scope != "ignored"; }
bool WritableCarScope(string scope) { return DataCarScope(scope) && !scope.StartsWith("legacy-"); }

#if MP4
string KnownCar(string model) {
  model = model.ToLower();
  // Known physics models only; don't turn arbitrary item/skin paths into keys.
  int sep = -1;
  for (uint i = 0; i < model.Length; i++) if (model[i] == 47 || model[i] == 92) sep = int(i);
  if (sep >= 0) model = model.SubStr(sep + 1);
  if (model.EndsWith(".item.gbx")) model = model.SubStr(0, model.Length - 9);
  if (model == "canyonvehicle") return "canyoncar";
  if (model == "valleyvehicle") return "valleycar";
  if (model == "carsport") return "stadiumcar";
  if (model == "canyoncar" || model == "valleycar" || model == "lagooncar" ||
      model == "stadiumcar" || model == "baycar" || model == "baycarnew" ||
      model == "snowcar" || model == "desertcar" || model == "rallycar" ||
      model == "islandcar" || model == "coastcar" || model == "trafficcar") return model;
  return "";
}

string DefaultCar(string environment) {
  environment = environment.ToLower();
  if (environment == "canyon") return "canyoncar";
  if (environment == "valley") return "valleycar";
  if (environment == "lagoon") return "lagooncar";
  if (environment == "stadium") return "stadiumcar";
  return "";
}

bool StockTitle(string title, string car) {
  title = title.ToLower();
  return (title == "tmcanyon@nadeo" && car == "canyoncar") ||
         (title == "tmvalley@nadeo" && car == "valleycar") ||
         (title == "tmlagoon@nadeo" && car == "lagooncar") ||
         (title == "tmstadium@nadeo" && car == "stadiumcar") ||
         title == "tmall@nadeo";
}

string MapDefaultVehicle() {
  auto map = GetApp().RootMap;
  if (map is null) return "";
  string vanilla = DefaultCar(map.CollectionName);
  if (map.Collection !is null && map.Collection.VehicleName.Value != 0) {
    string collectionCar = KnownCar(map.Collection.VehicleName.GetName());
    if (collectionCar != "" && vanilla != "" && collectionCar != vanilla) return "";
    if (vanilla == "") vanilla = collectionCar;
  }
  // A map explicitly authored for a known vehicle takes precedence over the
  // environment's default. Envimix title overrides are deliberately not used.
  string declared = map.VehicleName.Value == 0 ? "" : KnownCar(map.VehicleName.GetName());
  return declared != "" ? declared : vanilla;
}

string ScopeForVehicle(string car, string vanilla) {
  if (car == "" || vanilla == "") return "";
  if (car != vanilla && !trackAlternateCars) return "ignored";
  if (legacyHistoryView && car == vanilla) return "legacy-" + car;
  return (car == vanilla ? "vanilla-" : "alternate-") + car;
}

CGameCtnGhost@ ghostAtStart;
uint ghostAtStartTime = 0;
string ghostAtStartModel = "";
void RememberRaceGhost() {
  @ghostAtStart = null;
  ghostAtStartTime = 0;
  ghostAtStartModel = "";
  auto pg = GetPlayground();
  if (pg is null || pg.PlayerRecordedGhost is null) return;
  @ghostAtStart = pg.PlayerRecordedGhost;
  ghostAtStartTime = ghostAtStart.RaceTime;
  ghostAtStartModel = ghostAtStart.ModelIdentName.GetName();
}

string VerifiedFinishScope(int stamp) {
  auto pg = GetPlayground();
  if (pg is null || pg.PlayerRecordedGhost is null) return "";
  auto ghost = pg.PlayerRecordedGhost;
  if (int(ghost.RaceTime) != stamp || ghost.ModelIdentName.Value == 0) return "";
  string actualName = ghost.ModelIdentName.GetName();
  // The exposed "recorded ghost" can still be from the previous attempt
  // while the player is driving. Reject an unchanged object/time/model.
  if (ghost is ghostAtStart && ghost.RaceTime == ghostAtStartTime && actualName == ghostAtStartModel) return "";
  string actual = KnownCar(actualName);
  if (actual == "") return "ignored";
  return ScopeForVehicle(actual, MapDefaultVehicle());
}

string ClientVehicleName() {
  auto app = cast<CTrackMania>(GetApp());
  if (app is null || app.Network is null || app.Network.PlaygroundClientScriptAPI is null) return "";
  auto id = app.Network.PlaygroundClientScriptAPI.SettingsPlayerModelId;
  if (id.Value == 0) return "";
  string model = id.GetName();
  return model.ToLower() == "unassigned" ? "" : model;
}

string ChooseCarScope(string client, string rawMap, string rawTitle, string rawMode, string vanilla, bool stock) {
  if (vanilla == "") return "";
  if (client != "") {
    // Verified in Envimix Nations while the map and mode falsely report
    // StadiumCar; SettingsPlayerModelId reports CommonVehicles\RallyCar.Item.Gbx.
    string effective = KnownCar(client);
    if (effective == "") return "";
    string scope = ScopeForVehicle(effective, vanilla);
    return scope == "ignored" ? "" : scope;
  }
  if (stock && (rawMap == "" || KnownCar(rawMap) == vanilla) &&
      (rawTitle == "" || KnownCar(rawTitle) == vanilla) &&
      (rawMode == "" || KnownCar(rawMode) == vanilla))
    return ScopeForVehicle(vanilla, vanilla);
  return "deferred";
}

string ResolveCarScope() {
  resolvedCarStrict = false;
  auto app = cast<CTrackMania>(GetApp());
  if (app is null || app.RootMap is null || app.LoadedManiaTitle is null || GetPlayground() is null) return "";
  auto map = app.RootMap;
  auto title = app.LoadedManiaTitle;
  string vanilla = MapDefaultVehicle();
  if (vanilla == "") return "";
  string rawMap = map.VehicleName.Value == 0 ? "" : map.VehicleName.GetName();
  string rawTitle = title.VehicleIdentId.Value == 0 ? "" : title.VehicleIdentId.GetName();
  string rawMode = app.PlaygroundScript is null ? "" : string(app.PlaygroundScript.MapPlayerModelName);
  if (rawMap.ToLower() == "unassigned") rawMap = "";
  if (rawTitle.ToLower() == "unassigned") rawTitle = "";
  if (rawMode.ToLower() == "unassigned") rawMode = "";
  string client = ClientVehicleName();
  bool stock = StockTitle(title.TitleId, vanilla);
  string scope = ChooseCarScope(client, rawMap, rawTitle, rawMode, vanilla, stock);
  resolvedCarStrict = scope == "deferred" || (!stock && client == "");
  return scope;
}
// At a complete finish reject disagreement from the native recorded ghost.
// A missing/stale ghost is not independent proof of a new vehicle.
bool FinishModelMatches(string scope, int stamp) {
  auto pg = GetPlayground();
  string clientCar = KnownCar(ClientVehicleName());
  bool clientMatches = clientCar != "" && scope.EndsWith("-" + clientCar);
  if (clientCar != "" && !clientMatches) return false;
  if (pg is null || pg.PlayerRecordedGhost is null) return clientMatches || !currentCarStrict;
  auto ghost = pg.PlayerRecordedGhost;
  if (int(ghost.RaceTime) != stamp || ghost.ModelIdentName.Value == 0) return clientMatches || !currentCarStrict;
  if (ghost is ghostAtStart && ghost.RaceTime == ghostAtStartTime && ghost.ModelIdentName.GetName() == ghostAtStartModel) return clientMatches || !currentCarStrict;
  string actual = KnownCar(ghost.ModelIdentName.GetName());
  return actual != "" && scope.EndsWith("-" + actual);
}
#else
string ResolveCarScope() { return "turbo"; }
bool FinishModelMatches(string scope, int stamp) { return true; }
string VerifiedFinishScope(int stamp) { return ""; }
void RememberRaceGhost() {}
#endif