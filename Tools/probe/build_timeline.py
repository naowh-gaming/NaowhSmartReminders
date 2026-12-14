# Turns the reader's bosses.json into a list of bar lengths to name, and the named list into the addon's
# Reminders/Data/Timeline.lua. Run from the repo root:
#   python Tools/probe/build_timeline.py names probe-out/bosses.json --names Tools/probe/names.json
#   (fill in spellID, and a name for reference, on each bar that needs a defensive; leave the rest null)
#   python Tools/probe/build_timeline.py build Tools/probe/names.json
# Running names again after new recordings adds the new lengths and keeps what is already named.
import argparse
import json
import os
import sys

MATCH = 0.05
FIRST_HITS = 5
DATA_FILE = os.path.join("Reminders", "Data", "Timeline.lua")
HEADER = [
    "-- Timeline.lua: the boss abilities each encounter's timeline bars are recognised by, from our own PTR"
    " recordings.",
    "-- [encounterID] = { [difficultyID] = { { spellID = n, durations = { seconds, ... } }, ... } };"
    " difficulty 0 covers the rest.",
    "-- Written by Tools/probe/build_timeline.py from the named recordings; edit those, not this file.",
    "local ns = _G.NaowhSmartReminders",
    "",
]


def number(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def find(bars, duration):
    for bar in bars:
        if abs(bar["duration"] - duration) <= MATCH:
            return bar


def lengths(boss):
    bars = []
    for index, pull in enumerate(boss["pulls"]):
        for bar in pull["bars"]:
            if not number(bar.get("duration")):
                continue
            entry = find(bars, bar["duration"])
            if not entry:
                entry = {"duration": bar["duration"], "seen": 0, "pulls": set(), "firstHits": []}
                bars.append(entry)
            entry["seen"] += 1
            entry["pulls"].add(index)
            if number(bar.get("hit")) and len(entry["firstHits"]) < FIRST_HITS:
                entry["firstHits"].append(bar["hit"])
    for entry in bars:
        entry["pulls"] = len(entry["pulls"])
        entry["firstHits"].sort()
    return sorted(bars, key=lambda b: b["duration"])


def names(bosses_path, names_path):
    with open(bosses_path, encoding="utf-8") as f:
        recorded = json.load(f)["bosses"]
    kept = {}
    if os.path.exists(names_path):
        with open(names_path, encoding="utf-8") as f:
            for boss in json.load(f)["bosses"]:
                kept[(boss["encounterID"], boss["difficultyID"])] = boss
    for boss in recorded:
        key = (boss["encounterID"], boss["difficultyID"])
        old = kept.get(key, {"bars": []})
        bars = lengths(boss)
        for bar in bars:
            named = find(old["bars"], bar["duration"])
            bar["spellID"] = named["spellID"] if named else None
            bar["name"] = named["name"] if named else ""
        bars += [b for b in old["bars"] if not find(bars, b["duration"])]
        kept[key] = {"encounterID": boss["encounterID"], "difficultyID": boss["difficultyID"],
                     "boss": boss["name"], "difficulty": boss["difficulty"],
                     "guide": [{"title": a["title"], "spellID": a["spellID"]} for a in boss["abilities"]],
                     "bars": sorted(bars, key=lambda b: b["duration"])}
    out = sorted(kept.values(), key=lambda b: (str(b["boss"]), b["difficultyID"]))
    with open(names_path, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"bosses": out}, f, indent=1, ensure_ascii=False)
        f.write("\n")
    unnamed = sum(1 for b in out for bar in b["bars"] if bar["spellID"] is None)
    print("%d bosses, %d bar lengths still unnamed, in %s" % (len(out), unnamed, os.path.normpath(names_path)))


def seconds(v):
    return ("%.3f" % v).rstrip("0").rstrip(".")


def build(names_path, out_path):
    with open(names_path, encoding="utf-8") as f:
        bosses = json.load(f)["bosses"]
    data, problems = {}, []
    for boss in bosses:
        abilities = {}
        for bar in boss["bars"]:
            if bar["spellID"] is None:
                continue
            if not isinstance(bar["spellID"], int) or isinstance(bar["spellID"], bool):
                problems.append("%s %s: %ss has spellID %r, which is not a number"
                                % (boss["boss"], boss["difficulty"], seconds(bar["duration"]), bar["spellID"]))
                continue
            ability = abilities.setdefault(bar["spellID"], {"names": set(), "durations": []})
            ability["durations"].append(bar["duration"])
            if bar["name"]:
                ability["names"].add(bar["name"])
        named = sorted((d, sid) for sid, a in abilities.items() for d in a["durations"])
        for (d1, s1), (d2, s2) in zip(named, named[1:]):
            if s1 != s2 and d2 - d1 <= MATCH:
                problems.append("%s %s: %ss (%s) and %ss (%s) are too close to tell apart"
                                % (boss["boss"], boss["difficulty"], seconds(d1), s1, seconds(d2), s2))
        if abilities:
            data.setdefault(boss["encounterID"], {})[boss["difficultyID"]] = (boss, abilities)
    if problems:
        sys.exit("\n".join(problems))
    lines = HEADER + ["ns.Reminders.TIMELINE = {"]
    for encounter in sorted(data):
        difficulties = data[encounter]
        first = next(iter(difficulties.values()))[0]
        lines.append("    [%d] = { -- %s" % (encounter, first["boss"]))
        for difficulty in sorted(difficulties):
            boss, abilities = difficulties[difficulty]
            lines.append("        [%d] = { -- %s" % (difficulty, boss["difficulty"]))
            for sid in sorted(abilities, key=lambda s: min(abilities[s]["durations"])):
                ability = abilities[sid]
                durations = ", ".join(seconds(d) for d in sorted(ability["durations"]))
                note = " -- " + ", ".join(sorted(ability["names"])) if ability["names"] else ""
                lines.append("            { spellID = %d, durations = { %s } },%s" % (sid, durations, note))
            lines.append("        },")
        lines.append("    },")
    lines.append("}")
    with open(out_path, "w", encoding="utf-8", newline="\r\n") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote %d bosses to %s" % (len(data), os.path.normpath(out_path)))


def main(argv=None):
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="command", required=True)
    listing = commands.add_parser("names")
    listing.add_argument("bosses")
    listing.add_argument("--names", default=os.path.join("Tools", "probe", "names.json"))
    writing = commands.add_parser("build")
    writing.add_argument("names")
    writing.add_argument("--out", default=DATA_FILE)
    args = parser.parse_args(argv)
    if args.command == "names":
        names(args.bosses, args.names)
    else:
        build(args.names, args.out)


if __name__ == "__main__":
    main()
