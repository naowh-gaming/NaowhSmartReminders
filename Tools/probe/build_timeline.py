# Turns the reader's bosses.json into a list of bar lengths to name, and the named list into the addon's
# Reminders/Data/Timeline.lua and Casts.lua. Run from the repo root:
#   python Tools/probe/build_timeline.py names probe-out/bosses.json --names Tools/probe/names.json
#   (fill in spellID, and a name for reference, on each bar that needs a defensive; leave the rest null;
#   "listed": false on a bar recognises it without firing it until the player switches it on;
#   "requeue": false ignores the bar the game adds for the ability's next cast in the frame one lands)
#   python Tools/probe/build_timeline.py build Tools/probe/names.json
# Running names again after new recordings adds the new lengths and keeps what is already named.
# Until recordings exist, seed lists the lengths BigWigs' modules recognise each ability by:
#   python Tools/probe/build_timeline.py seed "C:/Program Files (x86)/World of Warcraft/_retail_/Interface/AddOns"
# A seeded ability fires by default only when it is in Reminders/Data/TankHits.lua; the rest wait to be switched on.
import argparse
import json
import math
import os
import re
import sys

MATCH = 0.05
# The engine's own limit for a bar added as another lands, see Recast in Reminders/Engine/Timeline.lua.
RECAST = 0.1
FIRST_HITS = 40
# Entries read before FIRST_HITS was raised stop at their fifth cast.
OLD_FIRST_HITS = 5
# Bars this close together are one cast, timed twice or in two pulls.
SAME_CAST = 1.5
DATA_FILE = os.path.join("Reminders", "Data", "Timeline.lua")
CASTS_FILE = "Casts.lua"
TANK_HITS_FILE = os.path.join("Reminders", "Data", "TankHits.lua")
HEADER = [
    "-- Timeline.lua: the boss abilities each encounter's timeline bars are recognised by, from our own PTR"
    " recordings",
    "-- and BigWigs' timeline modules.",
    "-- [encounterID] = { [difficultyID] = { { spellID = n, durations = { seconds, ... } }, ... } };"
    " difficulty 0 covers the rest.",
    "-- round = n matches a length rounded to n decimals.",
    "-- listed = false only recognises the bar; the ability fires when switched on.",
    "-- requeue = false ignores the bar added for the ability's next cast in the frame one lands.",
    "-- Written by Tools/probe/build_timeline.py from Tools/probe/names.json; edit that, not this file.",
    "local ns = _G.NaowhSmartReminders",
    "",
]
CASTS_HEADER = [
    "-- Casts.lua: when each ability was cast in our own recordings, in seconds from the pull.",
    "-- [encounterID] = { length = seconds the recording covers, [spellID] = { seconds, ... } }",
    "-- Written by Tools/probe/build_timeline.py from Tools/probe/names.json; edit that, not this file.",
    "local ns = _G.NaowhSmartReminders",
    "",
]


DIFFICULTY_NAMES = {0: "Any", 1: "Normal", 2: "Heroic", 8: "Mythic+", 14: "Normal", 15: "Heroic", 16: "Mythic",
                    17: "LFR", 23: "Mythic"}
RAID, DUNGEON = frozenset((14, 15, 16, 17)), frozenset((1, 2, 23, 8))
EVERY = RAID | DUNGEON
# BigWigs' own difficulty checks, from BigWigs_Core's BossPrototype.lua.
CHECKS = {"Easy": {14, 17}, "Mythic": {8, 16, 23}, "Heroic": {2, 15}, "Normal": {1, 14}, "LFR": {17},
          "MythicPlus": {8}, "Story": set()}
NEUTRAL = ("ShouldShowBars", "Retail")
CHECK = re.compile(r"^(not\s+)?self:(\w+)\(\)$")
FUNCTION = re.compile(r"^([ \t]*)function mod:(\w+)\(.*?\)\n(.*?)^\1end\b", re.S | re.M)
ROUNDED = re.compile(r"([\w.]+)\s*=\s*self:RoundNumber\((.*duration.*),\s*(\d)\s*\)\s*$")
BRANCH = re.compile(r"^([ \t]*)(if|elseif)\s+(.*?)\s+then\s*(--.*)?$")
CHOICE = re.compile(r"==\s*\(\s*((?:self:\w+\(\)\s+and\s+[\d.]+\s+or\s+)+)([\d.]+)\s*\)")
KEYS = (r"\bkey\s*=\s*(\d{4,8})\b", r"self:\w*Bar\((\d{4,8})\b", r"GetRename\((\d{4,8})\)",
        r"self:\w*Message\((\d{4,8})\b")


def number(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def find(bars, duration):
    for bar in bars:
        if abs(bar["duration"] - duration) <= MATCH:
            return bar


def opening_lengths(bars):
    """The length each bar's ability opened its rotation with: a bar added alone as another lands is its recast."""
    openings = []
    for index, bar in enumerate(bars):
        added = bar.get("added")
        landed = set()
        if number(added) and sum(other.get("added") == added for other in bars) == 1:
            landed = {openings[i] for i, other in enumerate(bars[:index])
                      if min(abs(other["added"] + other["duration"] - added),
                             abs(other.get("hit", math.inf) - added)) < RECAST}
        openings.append(landed.pop() if len(landed) == 1 else bar["duration"])
    return openings


def lengths(boss):
    bars = []
    for index, pull in enumerate(boss["pulls"]):
        # A bar already up at the pull that never ends is left over from the pull before.
        shown = [b for b in pull["bars"] if number(b.get("duration"))
                 and not (b.get("atPull") and b.get("outcome") == "open")]
        for bar, opening in zip(shown, opening_lengths(shown)):
            entry = find(bars, bar["duration"])
            if not entry:
                entry = {"duration": bar["duration"], "seen": 0, "pulls": set(), "firstHits": []}
                bars.append(entry)
            entry["seen"] += 1
            entry["pulls"].add(index)
            hits = find(bars, opening)["firstHits"]
            if number(bar.get("hit")) and bar["hit"] <= pull.get("length", math.inf) and len(hits) < FIRST_HITS:
                hits.append(bar["hit"])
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
            for field in ("listed", "requeue"):
                if named and field in named:
                    bar[field] = named[field]
        bars += [b for b in old["bars"] if not find(bars, b["duration"])]
        kept[key] = {"encounterID": boss["encounterID"], "difficultyID": boss["difficultyID"],
                     "boss": boss["name"], "difficulty": boss["difficulty"],
                     "guide": [{"title": a["title"], "spellID": a["spellID"]} for a in boss["abilities"]],
                     "bars": sorted(bars, key=lambda b: b["duration"])}
        recorded_for = [p["length"] for p in boss["pulls"] if number(p.get("length"))]
        if recorded_for:
            kept[key]["length"] = max(recorded_for)
    out = sorted(kept.values(), key=lambda b: (str(b["boss"]), b["difficultyID"]))
    with open(names_path, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"bosses": out}, f, indent=1, ensure_ascii=False)
        f.write("\n")
    unnamed = sum(1 for b in out for bar in b["bars"] if bar["spellID"] is None)
    print("%d bosses, %d bar lengths still unnamed, in %s" % (len(out), unnamed, os.path.normpath(names_path)))


def check_set(cond):
    """The difficulties a condition made only of BigWigs difficulty checks allows; None if it is anything else."""
    allowed = set(EVERY)
    for part in re.split(r"\s+and\s+", cond.strip()):
        found = CHECK.match(part.strip())
        if not found or (found.group(2) not in CHECKS and found.group(2) not in NEUTRAL):
            return None
        held = CHECKS.get(found.group(2), EVERY)
        allowed &= (EVERY - held) if found.group(1) else held
    return allowed


def branch_lengths(cond, names):
    """Each length a timeline branch compares the rounded bar length to, with the difficulties it holds on;
    None when the condition is more than length comparisons and difficulty checks."""
    choices = []

    def choose(found):
        choices.append(found)
        return "== __choice%d" % (len(choices) - 1)

    cond = CHOICE.sub(choose, cond.strip())
    if "(" in cond.replace("()", ""):
        return None
    compare = re.compile(r"^(?:%s)\s*==\s*(__choice\d+|[\d.]+)$" % "|".join(map(re.escape, names)))
    out = []
    for either in re.split(r"\s+or\s+", cond):
        lengths, allowed, compared = [], set(EVERY), 0
        for part in re.split(r"\s+and\s+", either):
            found = compare.match(part.strip())
            compared += 1 if found else 0
            if found and found.group(1).startswith("__choice"):
                choice, left = choices[int(found.group(1)[8:])], set(EVERY)
                for check, length in re.findall(r"self:(\w+)\(\)\s+and\s+([\d.]+)\s+or", choice.group(1)):
                    if check not in CHECKS:
                        return None
                    lengths.append((float(length), left & CHECKS[check]))
                    left -= CHECKS[check]
                lengths.append((float(choice.group(2)), left))
            elif found:
                lengths.append((float(found.group(1)), set(EVERY)))
            else:
                held = check_set(part)
                if held is None:
                    return None
                allowed &= held
        if compared != 1:
            return None
        out += [(length, held & allowed) for length, held in lengths]
    return out


def chain_set(lines, i):
    """The difficulties the if/elseif/else chain around lines[i] lets it run on; None if the chain is not only
    difficulty checks."""
    depth = len(lines[i]) - len(lines[i].lstrip())
    for j in range(i - 1, -1, -1):
        line = lines[j]
        indent = len(line) - len(line.lstrip())
        if not line.strip() or indent >= depth:
            continue
        if not re.match(r"^(if|elseif|else)\b", line.strip()):
            return set(EVERY)
        earlier = set()
        for k in range(j - 1, -1, -1):
            above = lines[k]
            if len(above) - len(above.lstrip()) != indent or not above.strip():
                continue
            head = re.match(r"^(if|elseif)\s+(.*?)\s+then", above.strip())
            if not head:
                break
            held = check_set(head.group(2))
            if held is None:
                return None
            earlier |= held
            if head.group(1) == "if":
                break
        head = re.match(r"^(?:if|elseif)\s+(.*?)\s+then", line.strip())
        held = check_set(head.group(1)) if head else set(EVERY)
        return None if held is None else held - earlier
    return set(EVERY)


def timeline_handlers(text):
    """The module's ENCOUNTER_TIMELINE_EVENT_ADDED handlers, with the difficulties each is registered on."""
    lines = text.splitlines()
    out = []
    for i, line in enumerate(lines):
        found = re.search(r'RegisterEvent\("ENCOUNTER_TIMELINE_EVENT_ADDED"(?:,\s*"(\w+)")?\)', line)
        if found:
            allowed = chain_set(lines, i)
            if allowed:
                out.append((found.group(1) or "ENCOUNTER_TIMELINE_EVENT_ADDED", allowed))
    return out


def module_seeds(text):
    """(length, decimals, ability key, difficulties) for each bar length the module names one ability by."""
    functions = {m.group(2): m.group(3) for m in FUNCTION.finditer(text)}
    seeds, skipped = [], 0
    for handler, registered in timeline_handlers(text):
        body = functions.get(handler)
        if not body:
            continue
        rounded = {}
        for line in body.splitlines():
            found = ROUNDED.search(line.strip())
            if found:
                rounded[found.group(1).split(".")[-1]] = int(found.group(3))
        if not rounded:
            continue
        decimals = min(rounded.values())
        lines = body.splitlines()
        for i, line in enumerate(lines):
            branch = BRANCH.match(line)
            if not branch or not re.search(r"\b(?:%s)\s*==" % "|".join(map(re.escape, rounded)), branch.group(3)):
                continue
            lengths = branch_lengths(branch.group(3), rounded)
            if lengths is None:
                skipped += 1
                continue
            if not lengths:
                continue
            calls = set()
            for inner in lines[i + 1:]:
                if re.match(r"^%s(elseif|else|end)\b" % re.escape(branch.group(1)), inner):
                    break
                calls |= {c for c in re.findall(r"self:(\w+)\(", inner) if c in functions}
            key = None
            if len(calls) == 1:
                method = functions[calls.pop()]
                key = next((int(m.group(1)) for m in (re.search(p, method) for p in KEYS) if m), None)
            if key is None:
                skipped += len(lengths)
                continue
            for length, allowed in lengths:
                if allowed & registered:
                    seeds.append((length, decimals, key, frozenset(allowed & registered)))
    return seeds, skipped


def option_names(text):
    options = re.search(r"function mod:GetOptions\(\)(.*?)\nend", text, re.S)
    found = re.findall(r"(?<![\w.])(\d{4,8})\b[^-\n]*--\s*([^\n]+)", options.group(1)) if options else []
    return {int(k): name.strip() for k, name in found}


def seed(addons, names_path):
    kept = {}
    if os.path.exists(names_path):
        with open(names_path, encoding="utf-8") as f:
            for boss in json.load(f)["bosses"]:
                boss["bars"] = [b for b in boss["bars"] if b.get("source") != "seed"]
                kept[(boss["encounterID"], boss["difficultyID"])] = boss
    seeded = skipped = 0
    for folder in sorted(os.listdir(addons)):
        if not folder.startswith(("BigWigs_", "LittleWigs")) or folder in ("BigWigs_Core", "BigWigs_Options",
                                                                          "BigWigs_Plugins"):
            continue
        kind = DUNGEON if folder.startswith("LittleWigs") else RAID
        for root, _, files in os.walk(os.path.join(addons, folder)):
            for name in sorted(files):
                if not name.endswith(".lua"):
                    continue
                with open(os.path.join(root, name), encoding="utf-8", errors="replace") as f:
                    text = f.read()
                encounter = re.search(r"SetEncounterID\(([^)]*)\)", text)
                if not encounter or "ENCOUNTER_TIMELINE_EVENT_ADDED" not in text:
                    continue
                boss_name = re.search(r'NewBoss\("([^"]+)"', text)
                seeds, missed = module_seeds(text)
                skipped += missed
                labels = option_names(text)
                for encounter_id in (int(e) for e in re.findall(r"\d+", encounter.group(1))):
                    for length, decimals, key, allowed in seeds:
                        allowed = allowed & kind
                        if not allowed:
                            continue
                        for difficulty in ([0] if allowed == kind else sorted(allowed)):
                            boss = kept.setdefault((encounter_id, difficulty), {
                                "encounterID": encounter_id, "difficultyID": difficulty,
                                "boss": boss_name.group(1) if boss_name else name[:-4],
                                "difficulty": DIFFICULTY_NAMES[difficulty], "guide": [], "bars": []})
                            if any(b.get("source") == "seed" and b["duration"] == length and b["spellID"] == key
                                   for b in boss["bars"]):
                                continue
                            boss["bars"].append({"duration": length, "round": decimals, "spellID": key,
                                                 "name": labels.get(key, ""), "source": "seed"})
                            seeded += 1
    out = sorted(kept.values(), key=lambda b: (str(b["boss"]), b["encounterID"], b["difficultyID"]))
    for boss in out:
        boss["bars"].sort(key=lambda b: b["duration"])
    with open(names_path, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"bosses": out}, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print("seeded %d bar lengths, %d left out as unclear, in %s" % (seeded, skipped, os.path.normpath(names_path)))


def reach(bar):
    """The bar lengths a named length matches."""
    if bar.get("round") is None:
        return bar["duration"] - MATCH, bar["duration"] + MATCH
    half = 0.5 * 10 ** -bar["round"]
    return bar["duration"] - half, bar["duration"] + half


def clash(a, b):
    return a["spellID"] != b["spellID"] and reach(a)[0] < reach(b)[1] and reach(b)[0] < reach(a)[1]


def seconds(v):
    return ("%.3f" % v).rstrip("0").rstrip(".")


def recorded_casts(recorded, named, length=None):
    """When each ability was cast, up to length: how long the recording ran, else the last cast every bar length was
    still being counted at."""
    hits, last, whole = {}, 0, length is not None
    for bar in recorded:
        times = bar.get("firstHits")
        if not times:
            continue
        sid = bar["spellID"]
        if sid is None:
            found = {b["spellID"] for b in named if reach(b)[0] <= bar["duration"] <= reach(b)[1]}
            if len(found) != 1:
                continue
            sid = found.pop()
        hits.setdefault(sid, []).extend(times)
        last = max(last, times[-1])
        if not whole and len(times) >= OLD_FIRST_HITS and bar["seen"] > len(times):
            length = min(length or times[-1], times[-1])
    length = length or last
    casts = {}
    for sid, times in hits.items():
        kept = []
        for t in sorted(times):
            if t <= length and (not kept or t - kept[-1] > SAME_CAST):
                kept.append(t)
        if kept:
            casts[sid] = kept
    return length, casts


def write(path, lines):
    with open(path, "w", encoding="utf-8", newline="\r\n") as f:
        f.write("\n".join(lines) + "\n")


def write_casts(path, casts):
    lines = CASTS_HEADER + ["ns.Reminders.CASTS = {"]
    for encounter in sorted(casts):
        name, length, spells = casts[encounter]
        lines.append("    [%d] = { length = %d, -- %s" % (encounter, math.ceil(length), name))
        for sid in sorted(spells, key=lambda k: (spells[k][0], k)):
            lines.append("        [%d] = { %s }," % (sid, ", ".join(seconds(round(t, 1)) for t in spells[sid])))
        lines.append("    },")
    write(path, lines + ["}"])


def build(names_path, out_path, tank_hits_path=TANK_HITS_FILE):
    with open(names_path, encoding="utf-8") as f:
        bosses = json.load(f)["bosses"]
    with open(tank_hits_path, encoding="utf-8") as f:
        tank_hits = {int(k) for k in re.findall(r"^\s*\[(\d+)\]\s*=", f.read(), re.M)}
    data, merged, problems = {}, {}, []
    named = {}
    for boss in bosses:
        bars = []
        for bar in boss["bars"]:
            if bar["spellID"] is None:
                continue
            if not isinstance(bar["spellID"], int) or isinstance(bar["spellID"], bool):
                problems.append("%s %s: %ss has spellID %r, which is not a number"
                                % (boss["boss"], boss["difficulty"], seconds(bar["duration"]), bar["spellID"]))
                continue
            bars.append(bar)
        if bars:
            named[(boss["encounterID"], boss["difficultyID"])] = (boss, bars)
    # Difficulty 0 holds for every difficulty, so its lengths join each named difficulty unless one there clashes.
    # A seeded length that clashes with another ability's is dropped; the boss mod told those apart some other way.
    for (encounter, difficulty), (boss, bars) in named.items():
        shared = named.get((encounter, 0)) if difficulty != 0 else None
        if shared:
            bars = bars + [b for b in shared[1] if not any(clash(o, b) for o in bars)]
        bars = [b for b in bars if b.get("source") != "seed" or not any(clash(o, b) for o in bars)]
        spans = sorted((reach(b), b["spellID"], b["duration"]) for b in bars)
        for (r1, s1, d1), (r2, s2, d2) in zip(spans, spans[1:]):
            if s1 != s2 and r2[0] < r1[1]:
                problems.append("%s %s: %ss (%s) and %ss (%s) are too close to tell apart"
                                % (boss["boss"], boss["difficulty"], seconds(d1), s1, seconds(d2), s2))
        abilities = {}
        for bar in bars:
            unlisted = bar.get("listed") is False or (bar.get("source") == "seed" and bar["spellID"] not in tank_hits)
            key = (bar["spellID"], bar.get("round"), unlisted, bar.get("requeue") is False)
            ability = abilities.setdefault(key, {"names": set(), "durations": []})
            if bar["duration"] not in ability["durations"]:
                ability["durations"].append(bar["duration"])
            if bar["name"]:
                ability["names"].add(bar["name"])
        data.setdefault(encounter, {})[difficulty] = (boss, abilities)
        merged[(encounter, difficulty)] = bars
    if problems:
        sys.exit("\n".join(problems))
    casts = {}
    for boss in bosses:
        encounter = boss["encounterID"]
        known = merged.get((encounter, boss["difficultyID"])) or merged.get((encounter, 0), [])
        length, spells = recorded_casts(boss["bars"], known, boss.get("length"))
        if spells:
            casts[encounter] = (boss["boss"], length, spells)
    lines = HEADER + ["ns.Reminders.TIMELINE = {"]
    for encounter in sorted(data):
        difficulties = data[encounter]
        first = next(iter(difficulties.values()))[0]
        lines.append("    [%d] = { -- %s" % (encounter, first["boss"]))
        for difficulty in sorted(difficulties):
            boss, abilities = difficulties[difficulty]
            lines.append("        [%d] = { -- %s" % (difficulty, boss["difficulty"]))
            for key in sorted(abilities, key=lambda k: (min(abilities[k]["durations"]), k[0])):
                sid, decimals, unlisted, no_requeue = key
                ability = abilities[key]
                durations = ", ".join(seconds(d) for d in sorted(ability["durations"]))
                extra = ("" if decimals is None else ", round = %d" % decimals) + (", listed = false" if unlisted else "")
                extra += ", requeue = false" if no_requeue else ""
                note = " -- " + ", ".join(sorted(ability["names"])) if ability["names"] else ""
                lines.append("            { spellID = %d, durations = { %s }%s },%s" % (sid, durations, extra, note))
            lines.append("        },")
        lines.append("    },")
    lines.append("}")
    write(out_path, lines)
    write_casts(os.path.join(os.path.dirname(out_path), CASTS_FILE), casts)
    print("wrote %d bosses to %s, %d with cast times" % (len(data), os.path.normpath(out_path), len(casts)))


def main(argv=None):
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="command", required=True)
    listing = commands.add_parser("names")
    listing.add_argument("bosses")
    listing.add_argument("--names", default=os.path.join("Tools", "probe", "names.json"))
    seeding = commands.add_parser("seed")
    seeding.add_argument("addons")
    seeding.add_argument("--names", default=os.path.join("Tools", "probe", "names.json"))
    writing = commands.add_parser("build")
    writing.add_argument("names")
    writing.add_argument("--out", default=DATA_FILE)
    writing.add_argument("--tank-hits", default=TANK_HITS_FILE)
    args = parser.parse_args(argv)
    if args.command == "names":
        names(args.bosses, args.names)
    elif args.command == "seed":
        seed(args.addons, args.names)
    else:
        build(args.names, args.out, args.tank_hits)


if __name__ == "__main__":
    main()
