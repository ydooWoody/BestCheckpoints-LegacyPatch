const fs=require("fs"), assert=require("node:assert/strict");
let t=fs.readFileSync(__dirname+"/plugin/CarScope.as","utf8");
let src=t.slice(t.indexOf("string KnownCar"), t.indexOf("string MapDefaultVehicle"))+
t.slice(t.indexOf("string ScopeForVehicle"),t.indexOf("CGameCtnGhost@ ghostAtStart"))+
t.slice(t.indexOf("string ChooseCarScope"),t.indexOf("string ResolveCarScope"))+
t.slice(t.indexOf("string VerifiedFinishScope"),t.indexOf("string ClientVehicleName"))+
t.slice(t.indexOf("bool FinishModelMatches"),t.indexOf("#else"));
src=src.replace(/^(string|bool) (\w+)\(([^)]*)\) \{/gm,(_,t,n,args)=>"function "+n+"("+args.replace(/(string|bool|int) /g,"")+") {")
.replace(/\b(int|string|uint|bool) (\w+) =/g,"let $2 =")
.replaceAll(".ToLower()",".toLowerCase()").replaceAll(".Length",".length").replaceAll(".EndsWith(",".endsWith(").replaceAll(".SubStr(",".substr(").replaceAll("model[i]","model.charCodeAt(i)").replaceAll("int(i)","i")
  .replaceAll("int(ghost.RaceTime)","ghost.RaceTime").replaceAll(" is null"," == null").replaceAll(" is ghostAtStart"," === ghostAtStart").replaceAll("auto pg =","let pg =").replaceAll("auto ghost =","let ghost =");
let trackAlternateCars=false,legacyHistoryView=false,currentCarStrict=true,ghostAtStartTime=0,ghostAtStartModel="",ghostAtStart=null,recorded=null,client="";
const GetPlayground=()=>({PlayerRecordedGhost:recorded}),MapDefaultVehicle=()=>"stadiumcar",ClientVehicleName=()=>client;
const ghost=(name,time)=>({RaceTime:time,ModelIdentName:{Value:1,GetName:()=>name}});
eval(src+`
assert.equal(KnownCar("CanyonCar"),"canyoncar");
assert.equal(KnownCar("ValleyVehicle"),"valleycar");
assert.equal(KnownCar("Cars\\\\RallyCar.Item.Gbx"),"rallycar");
assert.equal(KnownCar("Cars/CustomSkin.zip"),"");
assert.equal(KnownCar("StadiumCarCustom"),"");
assert.equal(DefaultCar("Stadium"),"stadiumcar");
assert.equal(DefaultCar("Bogus"),"");
assert(StockTitle("TMStadium@nadeo","stadiumcar"));
assert(!StockTitle("TMStadium@someone","stadiumcar"));
assert.equal(ChooseCarScope("","","","StadiumCar","stadiumcar",true),"vanilla-stadiumcar");
assert.equal(ChooseCarScope("StadiumCar","","","StadiumCar","stadiumcar",true),"vanilla-stadiumcar");
assert.equal(ChooseCarScope("CommonVehicles\\\\RallyCar.Item.Gbx","","","StadiumCar","stadiumcar",false),"");
trackAlternateCars=true;
assert.equal(ChooseCarScope("CommonVehicles\\\\RallyCar.Item.Gbx","","","StadiumCar","stadiumcar",false),"alternate-rallycar");
assert.equal(ChooseCarScope("CommonVehicles\\\\CanyonCar.Item.Gbx","","","StadiumCar","stadiumcar",false),"alternate-canyoncar");
assert.equal(ChooseCarScope("StadiumCar","","","StadiumCar","stadiumcar",false),"vanilla-stadiumcar");
assert.equal(ChooseCarScope("","","","StadiumCar","stadiumcar",false),"deferred");
assert.equal(ChooseCarScope("UnknownModel","","","StadiumCar","stadiumcar",false),"");
legacyHistoryView=true;
assert.equal(ChooseCarScope("StadiumCar","","","StadiumCar","stadiumcar",false),"legacy-stadiumcar");
assert.equal(ChooseCarScope("RallyCar","","","StadiumCar","stadiumcar",false),"alternate-rallycar");
assert.equal(ChooseCarScope("StadiumCar","","","StadiumCar","",true),"");
legacyHistoryView=false;
// Recorded ghost can remain the previous attempt while the current car drives.
recorded=ghost("CommonVehicles\\\\RallyCar.Item.Gbx",26123);
ghostAtStart=recorded;ghostAtStartTime=recorded.RaceTime;ghostAtStartModel=recorded.ModelIdentName.GetName();
assert.equal(VerifiedFinishScope(26123),""); // same unchanged ghost/time
assert.equal(VerifiedFinishScope(26120),""); // old time differs
recorded=ghost("CommonVehicles\\\\CanyonCar.Item.Gbx",25000);
assert.equal(VerifiedFinishScope(25000),"alternate-canyoncar");
trackAlternateCars=false;
assert.equal(VerifiedFinishScope(25000),"ignored");
recorded=ghost("StadiumCar",30000);
assert.equal(VerifiedFinishScope(30000),"vanilla-stadiumcar");
client="CommonVehicles\\\\RallyCar.Item.Gbx";
assert(!FinishModelMatches("vanilla-stadiumcar",30000)); // actual selected client contradicts key
assert(!FinishModelMatches("alternate-rallycar",30000)); // actual fresh ghost contradicts client
recorded=ghost("CommonVehicles\\\\RallyCar.Item.Gbx",29000);
assert(FinishModelMatches("alternate-rallycar",29000));
recorded=null;
assert(FinishModelMatches("alternate-rallycar",29000)); // verified client remains present
client="";
assert(!FinishModelMatches("alternate-rallycar",29000)); // no independent identity evidence
`);
console.log("30 vehicle/ghost policy assertions passed");
