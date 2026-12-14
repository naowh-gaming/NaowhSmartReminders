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
            b["spellID"], b["name"] = 459627, "Tank Buster"
    with open(names, "w", encoding="utf-8") as f:
        json.dump(data, f)
    bosses(recorded, boss([[{"duration": 30.0, "hit": 32.0}, {"duration": 60.0, "hit": 61.0}]]))
    build_timeline.main(["names", recorded, "--names", names])
    check(bar(names, 30.0)["spellID"] == 459627 and bar(names, 45.0)["spellID"] == 459627
          and bar(names, 60.0)["spellID"] is None,
          "listing new recordings keeps the names given, even for lengths not seen again")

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

print("test_build_timeline: %d checks passed" % cases)
