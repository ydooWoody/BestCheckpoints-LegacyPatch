const fs = require("node:fs"), assert = require("node:assert/strict");
const read = file => fs.readFileSync(__dirname + "/plugin/" + file, "utf8").replaceAll("\r", "");
const main = read("Main.as"), stm = read("STMCPTimes.as");
const viewport = main.slice(main.indexOf("int viewportW"), main.indexOf("void OnSettingsChanged"))
  .replace("bool ViewportReady(int w, int h, uint64 now)", "function ViewportReady(w, h, now)")
  .replace(/^(int|uint64) /gm,"let ");
eval(viewport + `
  assert(ViewportReady(1600,900,0));
  for(let i=1;i<=100;i++) assert(!ViewportReady(1600+i,900,i*10));
  assert(!ViewportReady(1700,900,1149));
  assert(ViewportReady(1700,900,1150));
  assert(!ViewportReady(0,0,1200));
  assert(!ViewportReady(1700,900,1201));
  assert(ViewportReady(1700,900,1350));
`);
const records = [...stm.matchAll(/^STMRecord\(".*?\/(\d{3}).*?",\{([\d,]+)\}/gm)];
assert.equal(records.length, 200);
records.forEach((m,i) => assert.equal(Number(m[1]),i+1));
const index = require("./stm-times.json");
for (const [,id,list] of records) {
  const splits=list.split(",").map(Number);
  assert(splits.every(t=>t>0));
  assert.equal(splits.reduce((a,b)=>a+b), id==="009" ? 26316 : index[id],id);
}
const times = records[4][2].split(",").map(Number);
assert.equal(times.reduce((a,b)=>a+b),73910);
for (const game of ["MP4","TURBO"]) {
  // Run the race functions with mocked Openplanet objects. Translate the small
  // AngelScript subset used here, including integer division and handle arrays.
  let src = main.slice(main.indexOf("void ResetRace"),main.indexOf("CTrackManiaRaceNew @GetPlayground")) +
    read("Laps.as").split("void WriteLap")[0] + read("Session.as") + read("CarSessions.as") + read("Race.as") + stm.slice(stm.indexOf("void UpdateSTM"),stm.indexOf("STMRecord @[] STMRecords"));
  const laps=read("Laps.as");
  // Exercise the real scroll offset and row accumulation with a clipped table.
  src+="\nvoid ScrollTest(int offset, const Record@[] &in reference) {\n"+
    main.slice(main.indexOf("      int cumulativeGap ="), main.indexOf("      for (int q = 0; q < visibleRows"))+
    "for (int i = activeLapStart + offset; i < currCP; i++) {"+
    main.slice(main.indexOf("          int localCP = int(i) - activeLapStart;"), main.indexOf("          LapCells(int(i), reference, cumulativeGap);"))+
    "LapCells(i, reference, cumulativeGap); }}\n";

  src+=laps.slice(laps.indexOf("int LapOptimal")).replaceAll("const string &in ","")
    .replaceAll("UI::","UI.").replaceAll("Time::Format","String").replace("bool running","running");
  // Apply app-specific conditional compilation before translating the subset.
  const levels=[]; let active=true;
  src=src.split("\n").filter(line=>{
    const m=line.match(/^#if (MP4|TURBO)$/);
    if(m){levels.push({parent:active,match:m[1]===game});active=active&&m[1]===game;return false;}
    if(line==="#else"){const top=levels[levels.length-1];active=top.parent&&!top.match;return false;}
    if(line==="#endif"){active=levels.pop().parent;return false;}
    return active;
  }).join("\n");
  src=src.replace(/class CarSession \{[\s\S]*?\}/, "class CarSession { scope=''; width=0; }")
    .replace("CarSession@[] carSessions;","let carSessions=[];")
    .replace("CarSession@ found = null;","let found=null;")
    .replaceAll("@found","found").replace("found = CarSession()","found = new CarSession()")
    .replace(/Record@\[\] (\w+) = (\w+);/g,"let $1=$2.slice();")
    .replace(/(found\.\w+) = (session\w+);/g,(_m,k,v)=>k+" = "+(v==="sessionWidth"?v:v+".slice()")+";")
    .replace(/(session\w+) = (f\.\w+);/g,(_m,k,v)=>k+" = "+(k==="sessionWidth"?v:v+".slice()")+";")
    .replace(/Record@\[\] (\w+);/g,"let $1=[];")
    .replace(/int\[\] (\w+);/g,"let $1=[];")
    .replace(/(?:const )?(?:Record@|int)\[\] &in(?:out)? /g,"")
    .replaceAll("best.Resize(0)", "best.length=0")
    .replace(/(\w+)\.Resize\(([^;]+)\);/g,"resize($1,$2);")
    .replace(/(\w+Reference) = (\w+Best);/g, "$1 = $2.slice();")
    .replace(/#if MP4\n([\s\S]*?)#else\n([\s\S]*?)#endif/g,game==="MP4"?"$1":"$2")
    .replace(/#if MP4\n([\s\S]*?)#endif/g,game==="MP4"?"$1":"")
    .replace(/#if TURBO\n([\s\S]*?)#endif/g,game==="TURBO"?"$1":"")
    .replace(/^(void|int|bool) (\w+)\(([^)]*)\) \{/gm,(_,t,n,args)=>"function "+n+"("+args.replace(/(Record@|int|float|bool) /g,"")+") {")
    .replace(/\b(int|uint|auto|bool|string|Record) (\w+) =/g,"let $2 =")
    .replace("Record sample(","let sample = Record(").replaceAll(" = {};"," = [];")
    .replaceAll(".Length",".length").replaceAll(".StartsWith(", ".startsWith(").replaceAll(".EndsWith(", ".endsWith(").replaceAll(".InsertLast(",".push(")
    .replaceAll(" !is null"," != null").replaceAll(" is null"," == null")
    .replaceAll("Math::Min","Math.min").replaceAll("Math::Max","Math.max")
    .replaceAll("currCP / lapWidth","Math.floor(currCP / lapWidth)")
    .replaceAll("(count[i] - 1) / 2", "int((count[i] - 1)/2)")
    .replaceAll("count[i] / 2", "int(count[i]/2)")
    .replaceAll("(upper - lower) / 2", "int((upper - lower)/2)")
    .replace(/^(int|bool) (session\w+) =/gm,"let $2 =")
    .replaceAll("CTrackManiaPlayer::ERaceState::Finished","2").replaceAll("Json::Object()","{}")
    .replaceAll("Text::StripFormatCodes","String").replaceAll("Text::ParseInt","Number")
    .replaceAll("name[i]", "name.charCodeAt(i)");
  src=src.replaceAll("cast<CTrackManiaRaceRules>","");
  const int=Math.trunc,uint=Math.trunc,string=String;
  const resize=(a,n)=>{while(a.length<n)a.push(0);a.length=n;};
  const Record=(checkpointId,time,speed,speedAverage)=>({checkpointId,time,speed,speedAverage});
  let currTimesRec=[],currLapTimesRec=[],lastLapTimesRec=[],bestTimesRec=[],storedBests=[],pbTimesRec=[];
  let isFinished,lastCpTime,currentLap,currCP,finishRaceTime,activeLapStart,waitForCarReset,resetData,pbTime,numCps,lapWidth,hasFinishedMap,jsonData,currentMap="",jsonFile,numLaps=0,isMultiLap,playerStartTime;
  let saveWhenCompleted=true,multiLapOverride=true,STMRecordIndex=-1,STMRecords=records;
  let currentCarScope="",currentCarWritable=false,currentCarStrict=false,resolvedCarStrict=false,desiredScope=game==="MP4"?"vanilla-stadiumcar":"turbo",desiredStrict=false,finishMatches=true,blockedScopeMap="",blockedScopeStart=-1,desiredFinishScope="";
  const ResolveCarScope=()=>{resolvedCarStrict=desiredStrict;return desiredScope},FinishModelMatches=()=>finishMatches,VerifiedFinishScope=()=>desiredFinishScope,RememberRaceGhost=()=>{};
  const DataCarScope=s=>s!==""&&s!=="deferred"&&s!=="ignored",WritableCarScope=s=>DataCarScope(s)&&!s.startsWith("legacy-");
  const map={TMObjective_IsLapRace:true,TMObjective_NbLaps:3,MapInfo:{NameForUi:"005",AuthorNickName:"Nadeo"}};
  const player={RaceState:1,RaceStartTime:100,LapStartTime:100,CurRace:{Checkpoints:[],Time:0},CurLap:{Checkpoints:[]},CurCheckpointRaceTime:-1,CurrentNbLaps:0};
  player.ScriptAPI=player;
  let playground=null; const GetPlayground=()=>playground;
  const GetApp=()=>({Challenge:map,RootMap:map,PlaygroundScript:null}),GetMapId=()=>map.MapInfo.NameForUi,GetPlayer=()=>player,GetPlayerSpeed=()=>200,GetPlayerStartTime=()=>player.RaceStartTime,IsPlayerReady=()=>player.RaceState===1;
  const speedTracker={Reset(){},CheckpointReset(){},TryAddTime(){},GetAverage(){return 170}};
  const ReadLap=()=>{};
  const saves=new Map();
  const LoadFile=()=>{
    const file=saves.get(currentMap+":"+numLaps+":"+currentCarScope);
    if(!file)return;
    ({pbTime,pbTimesRec,storedBests,lapWidth,numCps,hasFinishedMap}=JSON.parse(file));
  },SaveFile=()=>currentCarWritable && saves.set(currentMap+":"+numLaps+":"+currentCarScope,JSON.stringify({pbTime,pbTimesRec,storedBests,lapWidth,numCps,hasFinishedMap}));
  const BoolToInt=Number, SetMinWidth=()=>{};
  let cells=[];
  const UI={TableNextColumn(){cells.push(null)},Text(t){cells[cells.length-1]=t}};
  const DrawDeltaText=UI.Text,DrawSpeedDeltaText=UI.Text;
  let showOpening=true,showRunning=true,showLapSplits,showLapSplitGap,showLapGap,showLapBestGap,
    showLapPBGap,showLapSpeed,showLapSpeedGap,showLapAvg,showLapAvgGap;
  eval(src + `
    Update(0);
    if(game==="TURBO")assert.equal(STMRecordIndex,4);
    let elapsed=0;
    for (let i=0;i<times.length;i++) {
      elapsed+=times[i];
      player.CurCheckpointRaceTime=elapsed;
      player.CurRace.Checkpoints.push(elapsed);
      player.CurrentNbLaps=Math.floor((i+1)/4);
      player.CurCheckpointLapTime=elapsed-times.slice(0,Math.floor(i/4)*4).reduce((a,b)=>a+b,0);
      if (i===11) player.RaceState=2;
      if (i===1) continue;
      Update(0);Update(0);
      assert.equal(currCP,i+1);
      assert.equal(currentLap,Math.min(2,player.CurrentNbLaps));
    }
    assert.equal(lapWidth,4);
    assert.equal(LapSum(openingBest,0,4),28536);
    assert.equal(LapSum(runningBest,0,4),22642);
    assert.equal(LapSum(runningReference,0,4),22732);
    assert.deepEqual(runningReference.map(r=>r.time),times.slice(4,8));
    assert.equal(LapOptimal(false),28536);
    assert.equal(LapOptimal(true),22642);
    for(let mask=0;mask<512;mask++){
      [showLapSplits,showLapSplitGap,showLapGap,showLapBestGap,showLapPBGap,showLapSpeed,
       showLapSpeedGap,showLapAvg,showLapAvgGap]=Array.from({length:9},(_,bit)=>!!(mask&(1<<bit)));
      cells=[]; LapHeaders(53,60);
      assert.equal(cells.length,LapColumns());
      assert(cells.every(label=>label.includes("Hot")));
      cells=[]; LapCells(9,[],0);
      assert.equal(cells.length,LapColumns());assert(cells.every(x=>x===null));
      cells=[]; LapCells(9,runningReference,-51);
      assert.equal(cells.length,LapColumns());
    }
    assert.deepEqual(cells.slice(0,5),["6174",-34,-51,-34,-34]);
    let lapCols=LapColumns();
    cells=[];ScrollTest(1,runningReference);
    assert.equal(cells[2],-51);
    assert.equal(cells[2+2*lapCols],-90);
    showRunning=false;assert.equal(LapColumns(),0);showRunning=true;
    assert.equal(pbTime,73910);
    assert.deepEqual(pbTimesRec.map(r=>r.time),times);
    assert.equal(lastLapTimesRec[8].time,times[4]);
    assert.equal(OptimalTime(),28536+2*(5250+6140+5238+6014));
    assert.equal(SessionOptimal(),OptimalTime());
    assert.equal(SessionTypicalLoss(0),-1);
    assert.equal(SessionTypicalLoss(4),-1);
    multiLapOverride=false;BuildBestView();RefreshLap();assert.equal(OptimalTime(),73910);
    assert.equal(SessionOptimal(),73910);
    multiLapOverride=true;BuildBestView();
    player.RaceState=0;Update(0);
    player.RaceState=1;player.CurCheckpointRaceTime=0;player.CurrentNbLaps=0;
    player.CurRace.Checkpoints=[];Update(0);
    assert.equal(currCP,0);assert.equal(currentLap,0);
    assert.equal(SessionOptimal(),73820);
    cells=[];LapHeaders(53,60);assert.equal(cells[0],"L1 PB");
    showOpening=false;assert.equal(LapColumns(),0);showOpening=true;
    player.CurCheckpointRaceTime=9000;Update(0);
    assert.equal(currCP,1);
    map.MapInfo.NameForUi="011";map.TMObjective_IsLapRace=false;player.CurCheckpointRaceTime=-1;
    Update(0);assert.equal(numLaps,1);assert.equal(lapWidth,0);
    assert.equal(SessionOptimal(),0);
    assert.equal(SessionTypicalLoss(0),-1);
    player.CurCheckpointRaceTime=5000;Update(0);player.RaceState=2;Update(0);
    assert.equal(pbTime,5000);assert.equal(OptimalTime(),5000);
    assert.equal(SessionOptimal(),5000);
    if(game==="TURBO") assert.equal(STMRecordIndex,10);
    {
      map.MapInfo.NameForUi="005";map.TMObjective_IsLapRace=true;map.MapInfo.AuthorNickName="";Update(0);
      assert.equal(LapSum(openingBest,0,4),28536);
      assert.equal(LapSum(runningBest,0,4),22642);
      assert.equal(OptimalTime(),73820);assert.equal(pbTime,73910);
      assert.equal(SessionOptimal(),0);
      assert.deepEqual(pbTimesRec.map(r=>r.time),times);
      if(game==="TURBO") assert.equal(STMRecordIndex,-1);
      map.MapInfo.AuthorNickName="Nadeo";Update(0);
      if(game==="TURBO") assert.equal(STMRecordIndex,4);
    }
    map.TMObjective_IsLapRace=false; playground={LapCount:4}; Update(0);
    assert.equal(numLaps,4);assert.equal(isMultiLap,true);
    map.TMObjective_IsLapRace=true;playground=null;
    assert.equal(SessionOptimal(),0);
    for(const count of [2,3,5]) {
      map.MapInfo.NameForUi="test-"+count; map.TMObjective_NbLaps=count;
      player.RaceState=1;player.CurrentNbLaps=0;player.CurRace.Checkpoints=[];
      player.CurCheckpointRaceTime=-1;player.LapStartTime=100;Update(0);
      for(let i=0;i<count;i++) {
        player.CurCheckpointRaceTime=10000+i*7000;
        player.CurCheckpointLapTime=i===0?10000:7000;
        player.LapStartTime=100+player.CurCheckpointRaceTime;
        if(i===count-1)player.RaceState=2;
        Update(0);
        player.CurrentNbLaps=i+1;Update(0);
        assert.equal(lapWidth,1);
      }
      assert.equal(OptimalTime(),10000+7000*(count-1));
      assert.equal(pbTime,OptimalTime());
      assert.equal(SessionOptimal(),OptimalTime());
    }
    for(const [,track,list] of records) {
      const raw=list.split(",").map(Number);
      const n=Number(track)%5===0 && raw.length%3===0 ? 3 : 1;
      const width=raw.length/n;
      map.MapInfo.NameForUi="verify"+track; map.TMObjective_NbLaps=n;
      player.RaceState=1;player.RaceStartTime+=100000;player.CurrentNbLaps=0;
      player.CurRace.Checkpoints=[];player.CurCheckpointRaceTime=-1;
      player.LapStartTime=player.RaceStartTime;Update(0);
      let total=0;
      for(let j=0;j<raw.length;j++){
        total+=raw[j];player.CurRace.Checkpoints.push(total);
        player.CurCheckpointRaceTime=total;
        player.CurCheckpointLapTime=total+player.RaceStartTime-player.LapStartTime;
        if((j+1)%width===0){
          player.CurrentNbLaps++;
          player.LapStartTime=player.RaceStartTime+total;
        }
        if(j+1===raw.length)player.RaceState=2;
        Update(0);
        assert.equal(currCP,j+1);
      }
      assert.equal(pbTime,total,track);
      assert.deepEqual(pbTimesRec.map(r=>r.time),raw);
      const expected=raw.slice(0,width).reduce((sum,x,j)=>sum+x+(n===1?0:2*Math.min(raw[width+j],raw[2*width+j])),0);
      assert.equal(OptimalTime(),expected,track);
      assert.equal(SessionOptimal(),expected,track);
      if(n===3) {
        const sum=a=>a.reduce((acc,t)=>acc+t,0);
        assert.equal(LapOptimal(false)+2*LapOptimal(true),expected,track);
        assert.equal(LapSum(openingBest,0,width),sum(raw.slice(0,width)));
        assert.equal(LapSum(runningBest,0,width),Math.min(sum(raw.slice(width,2*width)),sum(raw.slice(2*width))));
      }
    }
    // Single-lap sessions: minimum uses only completed attempts; median excludes
    // incomplete, duplicate CP polls and a malformed final checkpoint count.
    map.MapInfo.NameForUi="session-solo";map.TMObjective_IsLapRace=false;
    function begin(name, laps=1) {
      if(name!==undefined)map.MapInfo.NameForUi=name;
      map.TMObjective_IsLapRace=laps>1;map.TMObjective_NbLaps=laps;
      player.RaceState=1;player.RaceStartTime+=100000;
      player.CurrentNbLaps=0;player.CurRace.Checkpoints=[];
      player.CurCheckpointRaceTime=-1;player.CurRace.Time=0;
      player.LapStartTime=player.RaceStartTime;Update(0);
    }
    function attempt(sectors, finish=true, width=sectors.length) {
      let total=0;
      for(let j=0;j<sectors.length;j++){
        total+=sectors[j];player.CurRace.Checkpoints.push(total);
        player.CurCheckpointRaceTime=total;
        player.CurCheckpointLapTime=total+player.RaceStartTime-player.LapStartTime;
        if((j+1)%width===0){
          player.CurrentNbLaps++;
          player.LapStartTime=player.RaceStartTime+total;
        }
        if(finish && j===sectors.length-1){player.RaceState=2;player.CurRace.Time=total;}
        Update(0);Update(0);
      }
    }
    begin("session-solo");attempt([100,250,300]);
    assert.equal(SessionOptimal(),650);assert.equal(SessionTypicalLoss(1),-1);
    begin();attempt([90,200,330]);assert.equal(SessionOptimal(),590);
    begin();attempt([1,1],false);assert.equal(SessionOptimal(),590);
    begin();attempt([90,240,330]);assert.equal(SessionOptimal(),590);
    assert.equal(SessionTypicalLoss(0),0); // duplicate times are real samples
    assert.equal(SessionTypicalLoss(1),40);
    assert.equal(SessionTypicalLoss(2),30);
    assert.equal(sessionCount[1],3); // partial/duplicate frame ignored
    begin();attempt([1,1]); // malformed finish against known three-CP layout
    assert.equal(SessionOptimal(),590); // previously verified session layout still valid
    assert.equal(sessionCount[1],3);assert.equal(sessionBest[0],90);
    begin();attempt([100,200,350]); // correct finish after malformed checkpoint count
    assert.equal(sessionCount[1],4);assert.equal(SessionOptimal(),590);
    begin();
    // A true duplicate native CP entry is different from repeatedly polling the
    // same CP; it corrupts alignment and the new session sample is rejected.
    player.CurRace.Checkpoints=[100,100,200,300];
    player.CurCheckpointRaceTime=300;player.CurRace.Time=300;player.RaceState=2;
    Update(0);Update(0);
    assert.equal(sessionCount[1],4);assert(sessionAttemptInvalid);
    for(let j=0;j<11;j++){
      // Directly feed valid completed laps after restoring known map dimensions.
      numCps=3; currLapTimesRec=[Record(1,100,0,0),Record(2,500+j,0,0),Record(3,400,0,0)];
      assert(RecordSessionLap(0,3));
    }
    assert.equal(sessionCount[1],9);assert.equal(SessionTypicalLoss(1),306);
    assert.equal(SessionOptimal(),590);
    const before=JSON.stringify(sessionBest);
    currLapTimesRec=[Record(1,1,0,0),Record(1,1,0,0),Record(3,1,0,0)];
    assert(!RecordSessionLap(0,3));assert.equal(JSON.stringify(sessionBest),before);
    // Standing and hot never mix; pooling may fill all hot positions based on
    // one completed hot lap, even before a full race is finished.
    begin("session-laps",3);attempt([100,100,70,90,5],false,2);
    assert.equal(lapWidth,2);assert.equal(SessionOptimal(),520);
    assert.deepEqual(sessionBest,[100,100,70,90]);
    multiLapOverride=false;assert.equal(SessionOptimal(),0);
    multiLapOverride=true;
    begin(undefined,3);attempt([90,110,80,80,60,100],true,2);
    assert.equal(SessionOptimal(),190+2*(60+80));
    assert.equal(SessionTypicalLoss(0),-1); // two standing samples only
    assert.equal(SessionTypicalLoss(2),10); // hot median 70 vs best 60
    assert.equal(SessionTypicalLoss(3),10); // hot median 90 vs best 80
    assert.deepEqual(sessionHotCount,[3,3]);
    multiLapOverride=false;
    assert.equal(SessionOptimal(),190+150+160);
    assert.equal(SessionTypicalLoss(2),-1);
    multiLapOverride=true;
    // A raw lap crossing without the native lap-completion flag must not
    // count early; wait until its flag arrives on a later frame.
    begin("session-delayed",3);
    player.CurRace.Checkpoints=[100,200];player.CurCheckpointRaceTime=200;
    player.LapStartTime=player.RaceStartTime+200;player.CurCheckpointLapTime=0;
    Update(0);assert.equal(sessionBest.length,0);
    player.CurrentNbLaps=1;Update(0);assert.deepEqual(sessionBest,[100,100]);
    begin(undefined,4); // same UID but different lap count
    assert.equal(SessionOptimal(),0);assert.equal(SessionTypicalLoss(2),-1);
    ResetCommon();assert.equal(SessionOptimal(),0);
    if(game==="MP4"){
      begin("car-scope");attempt([100,200,300]);assert.equal(pbTime,600);
      const vanillaFile=saves.get("car-scope:1:vanilla-stadiumcar");
            // A mid-run identity change with checkpoints present invalidates that attempt.
      begin();attempt([30,40],false);
      desiredScope="alternate-canyoncar";desiredStrict=true;
      Update(0);assert.equal(currentMap,"");assert.equal(currCP,0);
      Update(0);assert.equal(currentMap,"");assert.equal(currCP,0);
      begin();attempt([40,40,40]);assert.equal(pbTime,120);
      assert.equal(SessionOptimal(),120);
      const alternateFile=saves.get("car-scope:1:alternate-canyoncar");
      assert(vanillaFile&&alternateFile);assert.equal(saves.get("car-scope:1:vanilla-stadiumcar"),vanillaFile);
      // A mismatched ghost is never saved to the chosen car's file.
      finishMatches=false;begin();attempt([1,1,1]);
      assert.equal(saves.get("car-scope:1:alternate-canyoncar"),alternateFile);
      finishMatches=true;
      desiredScope="";desiredStrict=false;begin();attempt([1,1,1]);
      assert.equal(currentMap,"");assert.equal(currCP,0);assert.equal(SessionOptimal(),0);
      desiredScope="vanilla-stadiumcar";begin();assert.equal(pbTime,600);
      // Legacy mode isn't writable; a quick alternate race can't modify it.
      desiredScope="legacy-stadiumcar";begin();attempt([1,1,1]);
      assert(!saves.has("car-scope:1:legacy-stadiumcar"));
      desiredScope="vanilla-stadiumcar";begin();assert.equal(pbTime,600);

      // Actual live Envimix probe: map+mode say Stadium, previous ghost Rally.
      // During an uncertain attempt no bucket is loaded or written. A matching
      // current finish ghost selects the actual car, and only that car.
      desiredScope="deferred";desiredStrict=true;desiredFinishScope="";begin("deferred-scope");
      attempt([100,90,80]);assert.equal(currentCarScope,"deferred");
      assert.equal(SessionOptimal(),0);assert.equal(pbTime,0);
      assert(!saves.has("deferred-scope:1:deferred"));
      // Finish ghost arrives after the finished race state.
      desiredFinishScope="alternate-rallycar";Update(0);
      assert.equal(currentCarScope,"alternate-rallycar");
      assert.equal(pbTime,270);assert.equal(SessionOptimal(),270);
      const rally=saves.get("deferred-scope:1:alternate-rallycar");assert(rally);
      assert(!saves.has("deferred-scope:1:vanilla-stadiumcar"));
      // Next attempt is unknown again until same-current ghost proof.
      desiredFinishScope="vanilla-stadiumcar";begin();attempt([220,250,260]);
      assert.equal(pbTime,730);assert.equal(SessionOptimal(),730);
      assert.equal(saves.get("deferred-scope:1:alternate-rallycar"),rally);
      // Return to Rally with a faster finish; retain Rally's own session best.
      desiredFinishScope="alternate-rallycar";begin();attempt([200,40,100]);
      assert.equal(pbTime,270);assert.equal(SessionOptimal(),220);
      assert.deepEqual(sessionBest,[100,40,80]);
      const rallyUpdated=saves.get("deferred-scope:1:alternate-rallycar");
      desiredFinishScope="ignored";begin();attempt([1,1,1]);
      assert.equal(saves.get("deferred-scope:1:alternate-rallycar"),rallyUpdated);
      assert.equal(currentCarScope,"deferred");
    }
  `);
  console.log(game,"passed");
}
