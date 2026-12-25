# Runs Tools/probe/build_timeline.py from a reader result to a loaded Lua data file.
# Run from the repo root: python Tools/regression/test_build_timeline.py
import json
import os
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "probe"))
import build_timeline  # noqa: E402

cases = 0


def check(ok, why):
    global cases
    if not ok:
        raise SystemExit("FAIL: " + why)
    cases += 1


def boss(pulls):
    return {"encounterID": 3009, "difficultyID": 16, "name": "Vexie", "difficulty": "Mythic",
            "abilities": [{"title": "Tank Buster", "spellID": 459627}],
            "pulls": [{"bars": bars} for bars in pulls]}


def bosses(path, *entries):
    with open(path, "w", encoding="utf-8") as f:
        json.dump({"bosses": list(entries)}, f)


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def bar(data, duration):
    return build_timeline.find(load(data)["bosses"][0]["bars"], duration)


def lua_table(path):
    script = ("_G.NaowhSmartReminders = { Reminders = {} }; dofile([[%s]]); "
              "local t = NaowhSmartReminders.Reminders.TIMELINE[3009][16]; "
              "for _, a in ipairs(t) do io.write(a.spellID, ':', table.concat(a.durations, ','), ';') end") % path
    return subprocess.run([shutil.which("lua5.1"), "-e", script], capture_output=True, text=True, check=True).stdout


with tempfile.TemporaryDirectory() as tmp:
    recorded, names, out = (os.path.join(tmp, n) for n in ("bosses.json", "names.json", "Timeline.lua"))
    bosses(recorded, boss([[{"duration": 30.0, "hit": 32.0}, {"duration": 45.0, "hit": 50.0}, {"duration": "secret"}],
                           [{"duration": 30.02, "hit": 31.9}, {"duration": 12.5}]]))
    build_timeline.main(["names", recorded, "--names", names])
    listed = load(names)["bosses"][0]
    check([b["duration"] for b in listed["bars"]] == [12.5, 30.0, 45.0],
          "each bar length is listed once, a length within 0.05s counted as the same one")
    thirty = bar(names, 30.0)
    check(thirty["seen"] == 2 and thirty["pulls"] == 2 and thirty["firstHits"] == [31.9, 32.0],
          "a length says how often and when it was seen")
    check(thirty["spellID"] is None and listed["guide"][0]["spellID"] == 459627,
          "lengths start unnamed, with the Adventure Guide abilities to pick from")

    data = load(names)
    for b in data["bosses"][0]["bars"]:
        if b["duration"] in (30.0, 45.0):
            b["spellID"], b["name"], b["listed"], b["requeue"] = 459627, "Tank Buster", False, False
    with open(names, "w", encoding="utf-8") as f:
        json.dump(data, f)
    bosses(recorded, boss([[{"duration": 30.0, "hit": 32.0}, {"duration": 60.0, "hit": 61.0}]]))
    build_timeline.main(["names", recorded, "--names", names])
    check(bar(names, 30.0)["spellID"] == 459627 and bar(names, 45.0)["spellID"] == 459627
          and bar(names, 60.0)["spellID"] is None,
          "listing new recordings keeps the names given, even for lengths not seen again")
    check(bar(names, 30.0)["listed"] is False and bar(names, 30.0)["requeue"] is False,
          "and keeps a bar's listed and requeue marks")

    build_timeline.main(["build", names, "--out", out])
    with open(out, "rb") as f:
        text = f.read()
    check(b"\r\n" in text and b"-- Tank Buster" in text, "the data file is CRLF and notes each ability's name")
    check(lua_table(out) == "459627:30,45;", "the data file loads, with each named ability and its lengths")

    data = load(names)
    bar_60 = build_timeline.find(data["bosses"][0]["bars"], 60.0)
    bar_60["spellID"], bar_60["duration"] = 1234, 45.03
    with open(names, "w", encoding="utf-8") as f:
        json.dump(data, f)
    try:
        build_timeline.main(["build", names, "--out", out])
        refused = False
    except SystemExit as e:
        refused = "too close to tell apart" in str(e)
    check(refused, "two abilities with lengths the addon cannot tell apart are refused")

    bar_60["spellID"] = "1234"
    with open(names, "w", encoding="utf-8") as f:
        json.dump(data, f)
    try:
        build_timeline.main(["build", names, "--out", out])
        refused = False
    except SystemExit as e:
        refused = "not a number" in str(e)
    check(refused, "a spellID typed as text is refused")

with tempfile.TemporaryDirectory() as tmp:
    recorded, names, out = (os.path.join(tmp, n) for n in ("bosses.json", "names.json", "Timeline.lua"))
    entry = boss([[{"added": 0, "duration": 9.0, "atPull": True, "outcome": "open"},
                   {"added": 0, "duration": 5.0, "hit": 5.0}, {"added": 0, "duration": 12.0, "hit": 12.0},
                   {"added": 5.0, "duration": 29.0, "hit": 34.0}, {"added": 12.02, "duration": 29.0, "hit": 41.0},
                   {"added": 34.0, "duration": 29.0, "hit": 63.0}, {"added": 41.0, "duration": 5.0, "hit": 46.0},
                   {"added": 41.0, "duration": 12.0, "hit": 53.0}]])
    entry["pulls"][0]["length"] = 60.5
    bosses(recorded, entry)
    build_timeline.main(["names", recorded, "--names", names])
    check(bar(names, 9.0) is None, "a bar left over from the pull before is not a length of this boss")
    check(bar(names, 5.0)["firstHits"] == [5.0, 34.0, 46.0] and bar(names, 12.0)["firstHits"] == [12.0, 41.0, 53.0]
          and bar(names, 29.0)["firstHits"] == [],
          "a recast lands under the length its ability opened with, a rotation reset under its own, and nothing after the"
          " pull ended")
    data = load(names)
    for duration, sid in ((5.0, 459627), (12.0, 459700)):
        build_timeline.find(data["bosses"][0]["bars"], duration)["spellID"] = sid
    with open(names, "w", encoding="utf-8") as f:
        json.dump(data, f)
    build_timeline.main(["build", names, "--out", out])
    with open(os.path.join(tmp, "Casts.lua"), encoding="utf-8") as f:
        text = f.read()
    check("length = 61," in text and "[459627] = { 5, 34, 46 }" in text and "[459700] = { 12, 41, 53 }" in text,
          "cast times cover the whole recording, the recasts two abilities share a length for included")

MODULE = """local mod, CL = BigWigs:NewBoss("Vexie", 2769, 2639)
mod:SetEncounterID(3009)
function mod:GetOptions()
	return {
		459627, -- Tank Buster
		459700, -- Oil Slick
		459800, -- Spin Out
	}
end
function mod:OnBossEnable()
	if self:ShouldShowBars() then
		self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_ADDED")
	end
end
function mod:ENCOUNTER_TIMELINE_EVENT_ADDED(_, eventInfo)
	if eventInfo.source ~= 0 then return end
	local durationRounded = self:RoundNumber(eventInfo.duration, 0)
	local barInfo
	if durationRounded == 30 or durationRounded == 46 then
		barInfo = self:TankBuster(eventInfo)
	elseif durationRounded == (self:Mythic() and 20 or 25) then
		barInfo = self:OilSlick(eventInfo)
	elseif durationRounded == 12 then
		count = count + 1
		if count % 2 == 1 then
			barInfo = self:OilSlick(eventInfo)
		else
			barInfo = self:SpinOut(eventInfo)
		end
	elseif durationRounded == 61 then
		barInfo = self:SpinOut(eventInfo)
	end
end
function mod:TankBuster(eventInfo)
	return { key = 459627 }
end
function mod:OilSlick(eventInfo)
	self:Bar(459700, eventInfo.duration)
end
function mod:SpinOut(eventInfo)
	return { key = 459800 }
end
"""

with tempfile.TemporaryDirectory() as tmp:
    addons, names, out = (os.path.join(tmp, n) for n in ("AddOns", "names.json", "Timeline.lua"))
    os.makedirs(os.path.join(addons, "BigWigs_Test"))
    with open(os.path.join(addons, "BigWigs_Test", "Vexie.lua"), "w", encoding="utf-8") as f:
        f.write(MODULE)
    with open(names, "w", encoding="utf-8") as f:
        json.dump({"bosses": [{"encounterID": 3009, "difficultyID": 16, "boss": "Vexie", "difficulty": "Mythic",
                               "guide": [], "bars": [{"duration": 60.5, "spellID": 459999, "name": "Recorded",
                                                              "requeue": False, "seen": 6,
                                                              "firstHits": [5, 5.8, 65.52, 126, 186.5]},
                                        {"duration": 30.0, "spellID": None, "seen": 1, "firstHits": [30]},
                                        {"duration": 70.0, "spellID": 459888, "name": "Quiet", "listed": False,
                                         "seen": 2, "firstHits": [70, 200]}]}]}, f)
    build_timeline.main(["seed", addons, "--names", names])
    seeded = {(b["difficultyID"], bar["duration"]): bar for b in load(names)["bosses"] for bar in b["bars"]}
    check(seeded[(0, 30.0)]["spellID"] == 459627 and seeded[(0, 46.0)]["name"] == "Tank Buster"
          and seeded[(0, 30.0)]["round"] == 0, "each length a module names an ability by is seeded, for every difficulty")
    check(seeded[(16, 20.0)]["spellID"] == 459700 and seeded[(14, 25.0)]["spellID"] == 459700
          and (0, 20.0) not in seeded and (16, 25.0) not in seeded,
          "a length that differs by difficulty is seeded on the difficulties it holds on")
    check((0, 12.0) not in seeded, "a length the module tells apart by counting casts is left out")
    check(seeded[(16, 60.5)]["spellID"] == 459999, "seeding keeps recorded names")
    build_timeline.main(["seed", addons, "--names", names])
    check(len(load(names)["bosses"][0]["bars"]) == len([k for k in seeded if k[0] == 0]), "seeding again replaces the seeds")

    hits = os.path.join(tmp, "TankHits.lua")
    with open(hits, "w") as f:
        f.write("ns.Reminders.TANK_HITS = {\n    [459627] = \"Physical\",\n}\n")
    build_timeline.main(["build", names, "--out", out, "--tank-hits", hits])
    script = ("_G.NaowhSmartReminders = { Reminders = {} }; dofile([[%s]]); "
              "for _, a in ipairs(NaowhSmartReminders.Reminders.TIMELINE[3009][16]) do "
              "io.write(a.spellID, ':', table.concat(a.durations, ','), ':', tostring(a.round), ':', "
              "tostring(a.listed), ':', tostring(a.requeue), ';') end") % out
    mythic = subprocess.run([shutil.which("lua5.1"), "-e", script], capture_output=True, text=True,
                            check=True).stdout
    check(mythic == "459700:20:0:false:nil;459627:30,46:0:nil:nil;459999:60.5:nil:nil:false;"
          "459888:70:nil:false:nil;",
          "a named difficulty gets the seeds for every difficulty, rounded, switched on only for tank hits, besides its own,"
          " and a seed clashing with a recorded name is dropped")
    check(mythic.endswith("459888:70:nil:false:nil;"), "a recorded name marked listed false is recognised but not switched on")
    script = ("_G.NaowhSmartReminders = { Reminders = {} }; dofile([[%s]]); "
              "local boss = NaowhSmartReminders.Reminders.CASTS[3009]; io.write(boss.length); "
              "for _, sid in ipairs({ 459999, 459888, 459627, 459700 }) do "
              "io.write(';', boss[sid] and table.concat(boss[sid], ',') or 'none') end") % os.path.join(tmp, "Casts.lua")
    casts = subprocess.run([shutil.which("lua5.1"), "-e", script], capture_output=True, text=True, check=True).stdout
    check(casts == "187;5,65.5,126,186.5;70;30;none",
          "cast times go in beside it, one per cast, under a seeded name too, up to where the recording stops counting")
    check("459999:60.5:nil:nil:false;" in mythic, "a recorded name marked requeue false carries it into the data")

print("test_build_timeline: %d checks passed" % cases)
