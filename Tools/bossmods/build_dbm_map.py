# Writes Reminders/Data/BossModIDs.lua: the DBM spell IDs that BigWigs lists under another ID for the same
# ability, read from both boss mods' installed modules. Run from the repo root after either updates:
#   python Tools/bossmods/build_dbm_map.py "C:/Program Files (x86)/World of Warcraft/_retail_/Interface/AddOns"
# Abilities are paired by name within one encounter: DBM's warning and timer names against BigWigs' option comments.
import argparse
import os
import re

DATA_FILE = os.path.join("Reminders", "Data", "BossModIDs.lua")
HEADER = [
    "-- BossModIDs.lua: DBM keys some abilities by a different spell ID than BigWigs, usually the debuff's.",
    "-- [DBM's ID] = BigWigs' ID, so bindings and reminders made from the BigWigs ability list also match DBM.",
    "-- Written by Tools/bossmods/build_dbm_map.py from the installed modules; edit KEEP and SKIP there, not this file.",
    "local ns = _G.NaowhSmartReminders",
    "",
]
# Pairs the name match misses, checked in live fights.
KEEP = {
    1241836: (1241692, "Vorasius: Shadowclaw Slam"),
    1288484: (1288538, "The Twin Fangs: Stone Breaker"),
    1253024: (1250803, "Fallen-King Salhadaar: Shattering Twilight"),
    1287227: (1307279, "The Coiled Altar: Blighted Sever"),
    1284103: (1292036, "Nek'zali the Soulcoiler: Possession Barrage"),
}
# Same name, different mechanic: DBM's Lothraxion 1255335 is not BigWigs' 1253950.
SKIP = {1255335}

ENCOUNTER = re.compile(r"SetEncounterID\(([^)]*)\)")
BOSS = re.compile(r"NewBoss\(\"([^\"]+)\"")
ID = re.compile(r"(?<![\w.])(\d{5,8})(?![\w.])")
DBM_LINE = re.compile(r"\s*local\s+(\w+)\s*=\s*mod:New\w*\((.*)")
DBM_PREFIX = re.compile(r"^(specWarn|warn|timer|yell|countdown)")
DBM_SUFFIX = re.compile(r"(CD|Cast|Fades|Repeat|Over|Ends|Count|Stack|Swap|Taunt|Move\w*|Dodge|Near|You|Other|Soon"
                        r"|Active|Defensive|Interrupt|Kick|Soak|Gtfo|Target|Targets|Run|Spell|Adds?|Pre|Charge)+$")
BW_OPTION = re.compile(r"(?<![\w.])(\d{5,8})\b[^-\n]*--\s*([^\n]+)")
STAGE = re.compile(r"^stage\d*$")


def norm(name):
    return re.sub(r"[^a-z]", "", re.sub(r"([a-z])([A-Z])", r"\1 \2", name).lower())


def modules(addons, prefixes):
    for folder in sorted(os.listdir(addons)):
        if folder.startswith(prefixes):
            for root, _, files in os.walk(os.path.join(addons, folder)):
                for name in sorted(files):
                    if name.endswith(".lua") and "Locale" not in root:
                        path = os.path.join(root, name)
                        with open(path, encoding="utf-8", errors="replace") as f:
                            text = f.read()
                        found = ENCOUNTER.search(text)
                        if found:
                            yield [int(e) for e in re.findall(r"\d+", found.group(1))], name[:-4], text


def bigwigs(addons):
    out = {}
    for encounters, name, text in modules(addons, ("BigWigs_", "LittleWigs")):
        options = re.search(r"function mod:GetOptions\(\)(.*?)\nend", text, re.S)
        if not options:
            continue
        keys = {}
        for line in options.group(1).splitlines():
            for key, comment in BW_OPTION.findall(line):
                keys[int(key)] = comment.strip()
            for key in ID.findall(line):
                keys.setdefault(int(key), None)
        boss = BOSS.search(text)
        for encounter in encounters:
            entry = out.setdefault(encounter, {"boss": boss.group(1) if boss else name, "keys": {}})
            entry["keys"].update(keys)
    return out


def dbm(addons):
    out = {}
    for encounters, _, text in modules(addons, ("DBM-",)):
        ids = {}
        for line in text.splitlines():
            found = DBM_LINE.match(line)
            if found:
                base = DBM_SUFFIX.sub("", DBM_PREFIX.sub("", found.group(1)))
                for spell in ID.findall(found.group(2)):
                    ids.setdefault(int(spell), base)
        for encounter in encounters:
            out.setdefault(encounter, {}).update(ids)
    return out


def pairs(bw, db):
    found, clashes = {}, set()
    for encounter in sorted(set(bw) & set(db)):
        keys, ids = bw[encounter]["keys"], db[encounter]
        for spell, base in ids.items():
            if spell in keys or spell in KEEP or spell in SKIP or not norm(base):
                continue
            matches = [k for k, name in keys.items() if name and k not in ids and norm(name) == norm(base)
                       and not STAGE.match(norm(name))]
            if len(matches) != 1:
                continue
            label = "%s: %s" % (bw[encounter]["boss"], keys[matches[0]])
            if spell in found and found[spell][0] != matches[0]:
                clashes.add(spell)
            found[spell] = (matches[0], label)
    for spell in clashes:
        del found[spell]
    found.update(KEEP)
    return found


def write(found, path):
    lines = HEADER + ["ns.Reminders.DBM_TO_BIGWIGS = {"]
    for spell, (key, label) in sorted(found.items(), key=lambda x: (x[1][1], x[0])):
        lines.append("    [%d] = %d, -- %s" % (spell, key, label))
    lines.append("}")
    with open(path, "w", encoding="utf-8", newline="\r\n") as f:
        f.write("\n".join(lines) + "\n")


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("addons")
    parser.add_argument("--out", default=DATA_FILE)
    args = parser.parse_args(argv)
    found = pairs(bigwigs(args.addons), dbm(args.addons))
    write(found, args.out)
    print("wrote %d DBM IDs to %s" % (len(found), os.path.normpath(args.out)))
    return found


if __name__ == "__main__":
    main()
