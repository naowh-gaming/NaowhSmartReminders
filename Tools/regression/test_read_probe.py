# Runs Tools/probe/read_probe.py over two probe files written the way the game writes saved variables.
# Run from the repo root: python Tools/regression/test_read_probe.py
import json
import os
import sys
import tempfile

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "probe"))
import read_probe  # noqa: E402


def lua(v, depth=1):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        return '"%s"' % v.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
    tab = "\t" * depth
    lines = ["{"]
    if isinstance(v, list):
        for i, item in enumerate(v, 1):
            lines.append("%s%s, -- [%d]" % (tab, lua(item, depth + 1), i))
    else:
        for k, item in v.items():
            key = "[%s]" % (lua(k) if isinstance(k, str) else k)
            lines.append("%s%s = %s," % (tab, key, lua(item, depth + 1)))
    lines.append("\t" * (depth - 1) + "}")
    return "\n".join(lines)


def write(path, db):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\nNaowhSmartRemindersProbeDB = %s\n" % lua(db))


def pull(epoch, date, rows, result="wipe", length=60.0):
    return {"build": "12.2.0.70000", "date": date, "epoch": epoch, "encounterID": 3009, "name": "Vexie",
            "difficultyID": 16, "difficulty": "Mythic", "size": 20, "instance": "Liberation of Undermine",
            "result": result, "length": length, "player": {"class": "WARRIOR", "specID": 73, "role": "TANK"},
            "timeline": {"available": True, "enabled": True}, "rows": rows}


PULL_1 = pull(1000, "2026-12-14 20:00:00", [
    {"k": "add", "t": 2.0, "id": 11, "duration": 10.0, "queue": 2.0, "spellID": "secret", "name": "secret",
     "severity": "secret", "approx": False},
    {"k": "state", "t": 12.0, "id": 11, "state": 2},
    {"k": "add", "t": 5.0, "id": 12, "duration": 30.0, "spellID": "secret"},
    {"k": "state", "t": 20.0, "id": 12, "state": 3},
    {"k": "cast start", "t": 11.5, "unit": "boss1", "spellID": 459627, "name": "Tank Buster", "health": 98.5},
    {"k": "boss emote", "t": 30.0, "text": 'Vexie says "Gas!"\nduck', "from": "Vexie"},
    {"k": "warning", "t": 11.0, "spellID": "secret", "severity": 2},
    {"k": "note", "t": 40.0, "text": "tank swapped"},
    {"k": "health", "t": 1.0, "unit": "boss1", "health": 99, "power": "secret"},
    {"k": "target", "t": 3.0, "unit": "boss1", "target": "Tankman", "role": "TANK"},
    {"k": "aura added", "t": 4.0, "unit": "boss1", "npcID": 227000, "spellID": "secret", "name": "secret"},
    {"k": "interrupted", "t": 6.0, "unit": "boss1", "npcID": 227000, "spellID": 459628, "name": "Kick Me"},
    {"k": "own cast", "t": 7.0, "spellID": 871, "name": "Shield Wall"},
    {"k": "cooldown after cast", "t": 7.2, "spellID": 871, "active": True, "gcd": False, "start": "secret",
     "duration": "secret", "predicted": True},
    {"k": "own aura", "t": 7.2, "spellID": 871, "found": True, "readable": True},
    {"k": "big defensive", "t": 7.3, "spellID": 871, "name": "Shield Wall", "big": True},
    {"k": "trinket", "t": 1.0, "slot": 13, "start": "secret", "duration": "secret", "enable": 1},
    {"k": "aura scan", "t": 1.0, "tables": 3, "locked": 0, "secret": 0, "secretID": 0, "big": 0, "bigSecret": 0},
    {"k": "aura scan after cast", "t": 7.2, "spellID": 871, "tables": 4, "locked": 0, "secret": 0, "secretID": 0,
     "big": 1, "bigSecret": 0, "bigIDs": "871"},
    {"k": "aura scan", "t": 30.0, "tables": 0, "locked": 0, "secret": 2, "secretID": 0, "big": 0, "bigSecret": 0,
     "err": "refused"},
])
PULL_1["auraEvents"] = {"player": 4, "added": 6}
PULL_1["zone"] = {"zone": "Undermine", "sub": "Arena", "mapID": 2406}
PULL_1["chatLockdown"] = True
LOOSE = [
    {"k": "cast start", "at": "2026-12-14 19:55:00", "instance": "Liberation of Undermine", "unit": "nameplate3",
     "npcID": 1111, "spellID": 300001, "name": "Trash Bolt"},
    {"k": "cast start", "at": "2026-12-14 19:55:09", "instance": "Liberation of Undermine", "unit": "nameplate3",
     "npcID": 1111, "spellID": 300001, "name": "Trash Bolt"},
    {"k": "aura added", "at": "2026-12-14 19:55:10", "instance": "Liberation of Undermine", "unit": "player",
     "spellID": 400001, "name": "Bleed", "harmful": True},
]
PULL_2 = pull(2000, "2026-12-14 20:10:00", [
    {"k": "add", "t": 2.8, "id": 21, "duration": 10.0, "spellID": "secret"},
    {"k": "add", "t": 50.0, "id": 22, "duration": 15.0, "spellID": "secret"},
    {"k": "add", "t": 1.0, "id": "secret"},
], result="kill", length=90.0)
TRASH = {"build": "12.2.0.70000", "date": "2026-12-14 19:50:00", "epoch": 900, "instance": "Liberation of Undermine",
         "instanceID": 2769, "difficultyID": 16, "result": "out of combat", "length": 30.0, "rows": [
    {"k": "mob", "t": 0.0, "mob": 1, "npcID": 2222, "name": "Caster", "combat": True},
    {"k": "mob", "t": 0.0, "mob": 2, "npcID": 2222, "name": "Caster", "combat": False},
    {"k": "mob", "t": 0.0, "mob": 3, "npcID": "secret", "name": "secret", "combat": "secret"},
    {"k": "mob combat", "t": 2.0, "mob": 2},
    {"k": "cast start", "t": 3.0, "mob": 1, "npcID": 2222, "spellID": 600001, "name": "Bolt", "length": 2.5,
     "notInterruptible": False, "aimed": True},
    {"k": "cast", "t": 5.5, "mob": 1, "npcID": 2222, "spellID": 600001, "name": "Bolt"},
    {"k": "cast", "t": 6.0, "mob": 1, "npcID": 2222, "spellID": 600002, "name": "Shout"},
    {"k": "cast start", "t": 7.0, "mob": 2, "npcID": 2222, "spellID": 600001, "name": "Bolt", "length": 2.5},
    {"k": "interrupted", "t": 8.0, "mob": 2, "npcID": 2222, "spellID": 600001, "name": "Bolt"},
    {"k": "cast start", "t": 11.0, "mob": 1, "npcID": 2222, "spellID": 600001, "name": "Bolt", "length": 2.5},
    {"k": "channel", "t": 12.0, "mob": 3, "npcID": "secret", "spellID": "secret", "length": "secret"},
    {"k": "mob gone", "t": 20.0, "mob": 1, "dead": True},
]}
KEY_TRASH = {"build": "12.2.0.71371", "date": "2026-12-15 15:00:00", "epoch": 950, "instance": "The Stonecore",
             "instanceID": 725, "difficultyID": 8, "result": "out of combat", "length": 20.0,
             "auraEvents": {"player": 3, "fullUpdate": 3}, "rows": [
    {"k": "mob", "t": 0.0, "mob": 1, "npcID": "secret", "name": "secret", "level": 91, "classification": "elite",
     "powerType": 0, "combat": True},
    {"k": "mob", "t": 0.0, "mob": 2, "npcID": "secret", "name": "secret", "level": 91, "classification": "elite",
     "powerType": 0, "combat": True},
    {"k": "cast start", "t": 1.0, "mob": 1, "unit": "nameplate1", "spellID": "secret", "length": "secret", "took": 2.48},
    {"k": "cast start", "t": 1.0, "unit": "target", "spellID": "secret", "length": "secret", "took": 2.48},
    {"k": "cast", "t": 3.5, "mob": 1, "unit": "nameplate1", "spellID": "secret"},
    {"k": "cast start", "t": 2.0, "mob": 2, "unit": "nameplate2", "spellID": "secret", "length": "secret", "took": 2.52},
    {"k": "cast start", "t": 6.0, "mob": 2, "unit": "nameplate2", "spellID": "secret", "length": "secret", "took": 0.8,
     "interrupted": True},
    {"k": "interrupted", "t": 6.8, "mob": 2, "unit": "nameplate2", "spellID": "secret"},
    {"k": "channel", "t": 9.0, "mob": 1, "unit": "nameplate1", "spellID": "secret", "length": "secret", "took": 6.0},
]}
JOURNAL = {"build": "12.2.0.70000", "at": "2026-12-14 19:00:00", "tier": 12, "instances": [
    {"journalID": 1296, "name": "Liberation of Undermine", "isRaid": True, "bosses": [
        {"name": "Vexie and the Geargrinders", "journalEncounterID": 2639, "encounterID": 3009, "sections": [
            {"id": 1, "title": "Tank Buster", "spellID": 459627, "depth": 2, "difficulties": [14, 15, 16]},
            {"id": 2, "title": "Phase One", "spellID": 0, "depth": 1, "difficulties": [16]},
        ]}]}]}


def main():
    checks = 0

    def check(ok, why):
        nonlocal checks
        if not ok:
            raise SystemExit("FAIL: " + why)
        checks += 1

    with tempfile.TemporaryDirectory() as tmp:
        run(tmp, check)
    print("test_read_probe: %d checks passed" % checks)


def run(tmp, check):
    first, second, out = (os.path.join(tmp, n) for n in ("a.lua", "b.lua", "out"))
    write(first, {"pulls": [PULL_1], "trash": [TRASH], "runs": [], "loose": LOOSE, "notes": [{"at": "x", "text": "before"}],
                  "journal": JOURNAL, "catalogue": {"build": "12.2.0.70000", "at": "2026-12-14 19:00:00",
                  "events": [{"id": 1, "spellID": 459627, "name": "Tank Buster"}, {"id": 2, "secretTable": True}]},
                  "enums": {"EncounterTimelineEventState": {"Active": 0, "Finished": 2}}})
    write(second, {"pulls": [PULL_1, PULL_2], "trash": [TRASH, KEY_TRASH], "runs": [], "loose": LOOSE[:2], "notes": []})

    result = read_probe.main([first, second, "--out", out])
    check(len(result["bosses"]) == 1, "both files' pulls of one boss land in one group")
    boss = result["bosses"][0]
    check(len(boss["pulls"]) == 2, "a pull repeated in a later file is kept once")
    check(boss["name"] == "Vexie and the Geargrinders" and boss["abilities"][0]["spellID"] == 459627,
          "the boss is named and given its abilities from the Adventure Guide")

    first_bars = {b["id"]: b for b in boss["pulls"][0]["bars"]}
    check(first_bars[11]["hit"] == 12.0 and first_bars[11]["outcome"] == "Finished",
          "a finished bar lands when it finished")
    check("hit" not in first_bars[12] and first_bars[12]["outcome"] == "Canceled", "a canceled bar never lands")
    second_bars = {b["id"]: b for b in boss["pulls"][1]["bars"]}
    check(second_bars[21]["hit"] == 12.8, "an open bar lands at its start plus its length")
    tied = [{"hit": 5.0, "duration": d, "paused": False} for d in (5, 3)]
    check(read_probe.cluster([tied])[0]["durations"] == [3, 5], "two bars of one pull can land at the same moment")
    check(len(second_bars) == 2, "a bar with a secret id is left out")
    held = read_probe.bars({"rows": dict(enumerate([
        {"k": "add", "t": 20.0, "id": 1, "duration": 10.0, "queue": 6}, {"k": "state", "t": 36.0, "id": 1, "state": 3},
        {"k": "add", "t": 20.0, "id": 2, "duration": 5.0, "queue": 6}, {"k": "state", "t": 36.0, "id": 2, "state": 3}], 1))})
    check(held[0]["hit"] == 30.0 and "hit" not in held[1],
          "a canceled bar landed when it was held no longer than its cast can queue")

    schedule = boss["schedule"]
    check(len(schedule) == 2 and schedule[0]["pulls"] == 2 and schedule[0]["at"] == 12.4,
          "bars landing together across pulls form one schedule line")
    check(schedule[1]["at"] == 65.0 and schedule[1]["pulls"] == 1, "a later bar is its own line")

    events = boss["pulls"][0]["events"]
    check(any(e["k"] == "boss emote" and e["text"] == 'Vexie says "Gas!"\nduck' for e in events),
          "quotes and new lines in strings read back exactly")
    check(any(e["k"] == "cast start" and e["spellID"] == 459627 for e in events), "boss casts are kept")
    read = result["readability"]
    check(read["add.spellID"] == {"readable": 0, "secret": 4} and read["cast start.spellID"]["readable"] == 6,
          "the readability table counts secret and readable fields")
    check(boss["pulls"][0]["zone"]["sub"] == "Arena", "each pull keeps its zone")
    check(read["aura added.spellID"] == {"readable": 1, "secret": 1} and read["target.role"]["readable"] == 1,
          "aura and target fields are counted too")
    check(read["cooldown after cast.active"] == {"readable": 1, "secret": 0}
          and read["cooldown after cast.start"] == {"readable": 0, "secret": 1}
          and read["trinket.start"] == {"readable": 0, "secret": 1}, "the engine checks are counted in the table")
    engine = result["engine"]
    check(engine["ownAura"] == [{"spellID": 871, "found": 1, "missing": 0}] and engine["chatLocked"] == 1
          and engine["bigDefensives"][0]["name"] == "Shield Wall",
          "own auras, big defensives and the chat lockdown are summed up")
    trash = result["trash"][0]
    check(trash["casts"] == [{"npcID": 1111, "spellID": 300001, "name": "Trash Bolt", "count": 2}],
          "trash casts are counted per mob and spell, once across files")
    check(trash["debuffs"][0]["spellID"] == 400001, "your debuffs from trash are listed")
    keyed = result["trashPulls"][1]
    check(keyed["instance"] == "The Stonecore" and [m["mob"] for m in keyed["mobs"]] == ["level 91 elite, power 0"],
          "mobs with a secret identity are grouped by level, classification and power type")
    by_key = {sp["spellID"]: sp for sp in keyed["mobs"][0]["spells"]}
    check(set(by_key) == {"secret, 2.5s cast", "secret, interrupted", "secret, 6.0s channel"},
          "secret spells are told apart by how long they took, got %s" % sorted(by_key))
    check(by_key["secret, 2.5s cast"]["casts"] == 2 and by_key["secret, 2.5s cast"]["lengths"] == [2.48, 2.52],
          "a cast seen from the target as well as its nameplate counts once, and its success is not another cast")
    check(by_key["secret, interrupted"]["interrupted"] == 1 and by_key["secret, interrupted"]["lengths"] == ["secret"],
          "an interrupted secret cast is counted without a length")
    pulled = result["trashPulls"][0]
    check(pulled["pulls"] == 1 and [m["mob"] for m in pulled["mobs"]] == [2222, "unknown"],
          "a trash pull repeated in a later file is kept once, its mobs grouped by NPC ID")
    caster = pulled["mobs"][0]
    bolt, shout = caster["spells"]
    check(caster["seen"] == 2 and caster["name"] == "Caster", "both casters count as one kind of mob")
    check(bolt["spellID"] == 600001 and bolt["casts"] == 3 and bolt["interrupted"] == 1 and bolt["lengths"] == [2.5],
          "a cast-time spell counts by its start, not its success too")
    check(bolt["first"] == [3.0, 5.0] and bolt["gaps"] == [8.0],
          "first casts count from each mob's combat start, gaps from that mob's last cast of the spell")
    check(bolt["notInterruptible"] == [False] and bolt["aimed"] == [True], "kick state and aim are kept")
    check(shout["casts"] == 1 and shout["first"] == [6.0], "an instant counts by its success")
    check(pulled["mobs"][1]["spells"][0]["lengths"] == ["secret"], "a secret mob's channel is still listed")
    check(read["cast start.length"] == {"readable": 3, "secret": 4} and read["mob.npcID"] == {"readable": 2, "secret": 3},
          "trash pull fields are counted in the readability table")
    auras = engine["auras"]
    check(auras["events"] == {"added": 6, "fullUpdate": 3, "player": 7},
          "aura events are summed over boss and trash pulls, got %s" % auras["events"])
    scans = auras["scans"]
    check(scans["rows"] == 3 and scans["withAuras"] == 2 and scans["secret"] == 1 and scans["big"] == 1
          and scans["bigIDs"] == {"871": 1} and scans["errors"] == ["refused"],
          "by-index aura reads are summarised")
    check(scans["afterCast"] == [{"spellID": 871, "big": 1, "none": 0}], "the read after each cooldown cast is listed")
    check(result["catalogue"]["events"] == 2 and result["catalogue"]["withSpell"] == 1,
          "the encounter event catalogue is summed up")

    with open(os.path.join(out, "summary.md"), encoding="utf-8") as f:
        summary = f.read()
    check("Vexie and the Geargrinders (Mythic)" in summary and "| 12.4s | 12.0-12.8s | 2/2 |" in summary,
          "summary.md shows the boss and its schedule")
    check("target Tankman (TANK)" in summary and "interrupted Kick Me" in summary and "| 1.0 | health" not in summary,
          "the pull's timeline shows targets and interrupts but not health samples")
    check("| 1111 | Trash Bolt (300001) | 2 |" in summary, "summary.md has the trash table")
    check("| Caster (2222) | 2 | Bolt (600001) | 3 | 1 | 2.5 | 3.0, 5.0 | 8.0 | False | True |" in summary,
          "summary.md has the trash pull table")
    check("Aura events: added 6, fullUpdate 3, player 7." in summary and "| 871 | 1 | 0 |" in summary
          and "3 reads: 2 saw buffs" in summary, "summary.md has the aura checks")
    with open(os.path.join(out, "bosses.json"), encoding="utf-8") as f:
        check(json.load(f)["bosses"][0]["encounterID"] == 3009, "bosses.json is written")


if __name__ == "__main__":
    main()
