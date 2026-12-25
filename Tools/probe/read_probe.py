# Reads one or more NaowhSmartRemindersProbe.lua saved-variables files and writes, per boss and
# difficulty, the pulls, the Adventure Guide abilities and the timeline bars lined up across pulls, and per
# instance, what each kind of trash mob cast and when.
# Run from the repo root:
#   python Tools/probe/read_probe.py path/to/NaowhSmartRemindersProbe.lua [more files...] --out probe-out
# Later files may repeat earlier pulls (the probe keeps its last 400); each pull is kept once.
import argparse
import json
import os
import re
from collections import defaultdict

SECRET = "secret"
CLUSTER_GAP = 2.0
STATE_NAMES = {0: "Active", 1: "Paused", 2: "Finished", 3: "Canceled"}
FINISHED, CANCELED = 2, 3
DIFFICULTY_NAMES = {1: "Normal", 2: "Heroic", 8: "Mythic+", 14: "Normal", 15: "Heroic", 16: "Mythic",
                    17: "LFR", 23: "Mythic"}
OTHER_KINDS = ("cast start", "cast", "channel", "interrupted", "warning", "boss emote", "boss whisper", "yell",
               "emote", "say", "death", "note", "restriction", "aura added", "aura removed", "targetable", "target",
               "zone", "health")
CAST_KINDS = ("cast start", "cast", "channel")
STARTED_KINDS = ("cast start", "channel")
QUIET_KINDS = ("health",)
READ_FIELDS = {
    "add": ("spellID", "name", "icon", "severity", "icons", "approx", "remaining"),
    "warning": ("spellID", "text", "severity", "duration"),
    "cast start": ("spellID", "length", "notInterruptible", "aimed"), "cast": ("spellID",),
    "channel": ("spellID", "length", "notInterruptible", "aimed"), "interrupted": ("spellID",),
    "mob": ("npcID", "name", "level", "classification", "creatureType", "healthMax", "powerType", "powerMax",
            "combat"),
    "mob combat": ("combat",), "mob gone": ("dead",),
    "boss emote": ("text",), "yell": ("text",),
    "aura added": ("spellID", "name", "stacks", "duration", "source"),
    "target": ("target", "role"), "health": ("health", "power"),
    "own cast": ("spellID",), "cooldown after cast": ("active", "gcd", "start", "duration", "charges", "chargeActive"), "cooldown": ("active", "gcd", "start", "duration", "charges", "chargeActive"),
    "trinket": ("start", "duration", "enable"), "chat lockdown": ("locked",), "big defensive": ("spellID", "big"),
}

TOKEN = re.compile(r"""
    (?P<space>\s+|--[^\n]*)
  | (?P<string>"(?:\\.|[^"\\])*")
  | (?P<number>-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?|-?inf|-?nan)
  | (?P<name>[A-Za-z_][A-Za-z0-9_]*)
  | (?P<punct>[{}\[\]=,;])
""", re.VERBOSE)
ESCAPES = {"n": "\n", "t": "\t", "r": "\r", "\\": "\\", '"': '"', "'": "'", "\n": "\n"}


def unescape(body):
    out, i = [], 0
    while i < len(body):
        c = body[i]
        if c != "\\":
            out.append(c)
            i += 1
            continue
        nxt = body[i + 1]
        if nxt.isdigit():
            digits = re.match(r"\d{1,3}", body[i + 1:]).group(0)
            out.append(chr(int(digits)))
            i += 1 + len(digits)
        else:
            out.append(ESCAPES.get(nxt, nxt))
            i += 2
    return "".join(out)


def tokens(text):
    pos = 0
    while pos < len(text):
        m = TOKEN.match(text, pos)
        if not m:
            raise ValueError("unreadable saved-variables text at offset %d: %r" % (pos, text[pos:pos + 40]))
        pos = m.end()
        kind = m.lastgroup
        if kind == "space":
            continue
        value = m.group(kind)
        if kind == "string":
            value = unescape(value[1:-1])
        elif kind == "number":
            value = float(value)
            if value.is_integer() and abs(value) < 2 ** 53:
                value = int(value)
        yield kind, value


class Parser:
    def __init__(self, text):
        self.toks = list(tokens(text))
        self.i = 0

    def peek(self):
        return self.toks[self.i] if self.i < len(self.toks) else (None, None)

    def take(self, value=None):
        tok = self.peek()
        if value is not None and tok[1] != value:
            raise ValueError("expected %r, found %r" % (value, tok[1]))
        self.i += 1
        return tok

    def value(self):
        kind, v = self.take()
        if kind == "punct" and v == "{":
            return self.table()
        if kind == "name":
            return {"true": True, "false": False, "nil": None}[v]
        return v

    def table(self):
        out, n = {}, 0
        while self.peek()[1] != "}":
            if self.peek()[1] == "[":
                self.take("[")
                key = self.value()
                self.take("]")
                self.take("=")
                out[key] = self.value()
            else:
                n += 1
                out[n] = self.value()
            if self.peek()[1] in (",", ";"):
                self.take()
        self.take("}")
        return out

    def assignments(self):
        out = {}
        while self.peek()[0] is not None:
            _, name = self.take()
            self.take("=")
            out[name] = self.value()
        return out


def as_list(t):
    if not isinstance(t, dict):
        return []
    return [t[i] for i in range(1, len(t) + 1) if i in t]


def load(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        saved = Parser(f.read()).assignments()
    db = saved.get("NaowhSmartRemindersProbeDB")
    if not isinstance(db, dict):
        raise ValueError("%s has no NaowhSmartRemindersProbeDB" % path)
    return db


def merge(dbs):
    pulls, seen, runs, notes = [], set(), {}, []
    trash_pulls, seen_trash = [], set()
    loose, seen_loose = [], set()
    journal = catalogue = None
    enums = {}
    for db in dbs:
        for pull in as_list(db.get("pulls")):
            key = (pull.get("epoch"), pull.get("encounterID"), pull.get("date"))
            if key not in seen:
                seen.add(key)
                pulls.append(pull)
        for pull in as_list(db.get("trash")):
            key = (pull.get("epoch"), pull.get("date"), pull.get("instance"))
            if key not in seen_trash:
                seen_trash.add(key)
                trash_pulls.append(pull)
        for run in as_list(db.get("runs")):
            runs[(run.get("epoch"), run.get("mapID"))] = run
        notes.extend(as_list(db.get("notes")))
        for row in as_list(db.get("loose")):
            key = tuple(sorted((k, str(v)) for k, v in row.items() if not isinstance(v, dict)))
            if key not in seen_loose:
                seen_loose.add(key)
                loose.append(row)
        if isinstance(db.get("journal"), dict) and (journal is None or db["journal"].get("at", "") > journal.get("at", "")):
            journal = db["journal"]
        if isinstance(db.get("catalogue"), dict) and (catalogue is None or db["catalogue"].get("at", "") > catalogue.get("at", "")):
            catalogue = db["catalogue"]
        enums.update(db.get("enums") or {})
    pulls.sort(key=lambda p: p.get("epoch") or 0)
    trash_pulls.sort(key=lambda p: p.get("epoch") or 0)
    return {"pulls": pulls, "trashPulls": trash_pulls, "loose": loose, "runs": list(runs.values()), "notes": notes, "journal": journal,
            "catalogue": catalogue, "enums": enums}


def readable(v):
    return v is not None and v != SECRET


def bars(pull):
    found, order = {}, []
    for row in as_list(pull.get("rows")):
        k, bar_id = row.get("k"), row.get("id")
        if k in ("add", "present") and readable(bar_id):
            if bar_id not in found:
                order.append(bar_id)
                found[bar_id] = {"id": bar_id, "added": row.get("t"), "atPull": k == "present",
                                 "duration": row.get("duration"), "queue": row.get("queue"),
                                 "spellID": row.get("spellID"), "name": row.get("name"),
                                 "severity": row.get("severity"), "approx": row.get("approx"), "states": []}
        elif bar_id in found:
            bar = found[bar_id]
            if k == "state":
                bar["states"].append((row.get("t"), row.get("state")))
            elif k == "removed":
                bar["removed"] = row.get("t")
            elif k == "highlight":
                bar.setdefault("highlights", []).append(row.get("t"))
    out = []
    for bar_id in order:
        bar = found[bar_id]
        ended = [(t, s) for t, s in bar["states"] if s in (FINISHED, CANCELED)]
        if ended:
            bar["end"], state = ended[0]
            bar["outcome"] = STATE_NAMES[state]
        else:
            bar["outcome"] = "open"
        if bar["outcome"] == "Finished":
            bar["hit"] = bar["end"]
        elif bar["outcome"] == "open" and not bar["atPull"] and isinstance(bar["duration"], (int, float)):
            bar["hit"] = round(bar["added"] + bar["duration"], 3)
        elif bar["outcome"] == "Canceled" and isinstance(bar["duration"], (int, float)):
            # A queued cast holds its bar at zero, then cancels it.
            held = bar["end"] - bar["added"] - bar["duration"]
            if 0 <= round(held, 1) <= (bar["queue"] or 0):
                bar["hit"] = round(bar["added"] + bar["duration"], 3)
        bar["paused"] = any(s == 1 for _, s in bar["states"])
        out.append(bar)
    return out


def others(pull):
    return [row for row in as_list(pull.get("rows")) if row.get("k") in OTHER_KINDS]


def cluster(groups):
    hits = sorted(((bar["hit"], index, bar) for index, pull_bars in enumerate(groups)
                   for bar in pull_bars if isinstance(bar.get("hit"), (int, float))), key=lambda hit: hit[:2])
    clusters, current = [], []
    for hit, index, bar in hits:
        if current and hit - current[-1][0] > CLUSTER_GAP:
            clusters.append(current)
            current = []
        current.append((hit, index, bar))
    if current:
        clusters.append(current)
    out = []
    for members in clusters:
        times = [m[0] for m in members]
        durations = sorted({m[2]["duration"] for m in members if isinstance(m[2]["duration"], (int, float))})
        out.append({"at": round(sum(times) / len(times), 1), "from": min(times), "to": max(times),
                    "pulls": len({m[1] for m in members}), "bars": len(members), "durations": durations,
                    "paused": any(m[2]["paused"] for m in members)})
    return out


def journal_bosses(journal):
    by_encounter = {}
    for inst in as_list((journal or {}).get("instances")):
        for boss in as_list(inst.get("bosses")):
            abilities = [{"title": s.get("title"), "spellID": s.get("spellID") or None, "depth": s.get("depth"),
                          "difficulties": as_list(s.get("difficulties"))}
                         for s in as_list(boss.get("sections"))]
            by_encounter[boss.get("encounterID")] = {"name": boss.get("name"), "instance": inst.get("name"),
                                                     "isRaid": inst.get("isRaid"), "abilities": abilities}
    return by_encounter


def mob_kind(row):
    for field in ("npcID", "name"):
        if readable(row.get(field)):
            return row[field]
    traits = [row.get(f) for f in ("level", "classification", "powerType")]
    if all(readable(v) and v is not None for v in traits):
        return "level %s %s, power %s" % tuple(traits)
    return "unknown"


# With the spell ID secret, the time from start to stop is all that tells one spell from another.
def spell_key(row):
    spell_id = row.get("spellID")
    if readable(spell_id):
        return spell_id
    if row.get("interrupted"):
        return "secret, interrupted"
    took = row.get("took")
    if took is None:
        return "secret, not timed"
    return "secret, %.1fs %s" % (round(took * 2) / 2, "channel" if row.get("k") == "channel" else "cast")


def trash_pulls(pulls):
    by_instance = defaultdict(lambda: {"pulls": 0, "mobs": defaultdict(lambda: {
        "name": None, "seen": 0, "spells": defaultdict(lambda: {"name": None, "casts": 0, "interrupted": 0,
                                                                "lengths": set(), "first": [], "gaps": [],
                                                                "notInterruptible": set(), "aimed": set()})})})
    for pull in pulls:
        inst = by_instance[pull.get("instance") or "unknown"]
        inst["pulls"] += 1
        rows = as_list(pull.get("rows"))
        kinds, engaged, casts = {}, {}, defaultdict(list)
        for row in rows:
            k, mob = row.get("k"), row.get("mob")
            if k == "mob":
                kinds[mob] = mob_kind(row)
                entry = inst["mobs"][kinds[mob]]
                entry["seen"] += 1
                if readable(row.get("name")):
                    entry["name"] = row["name"]
                if row.get("combat") is True:
                    engaged[mob] = row.get("t")
            elif k == "mob combat":
                engaged.setdefault(mob, row.get("t"))
            elif k in CAST_KINDS or k == "interrupted":
                # The same cast also arrives from its nameplate.
                if mob is None and row.get("unit") in ("target", "focus"):
                    continue
                casts[mob if mob is not None else mob_kind(row)].append(row)
        for mob, mob_rows in casts.items():
            entry = inst["mobs"][kinds.get(mob, mob)]
            # Cast-time spells also send a success; count those by their start, and instants by their success.
            started = {r.get("spellID") for r in mob_rows if r.get("k") in STARTED_KINDS}
            last = {}
            for row in mob_rows:
                spell_id, k = row.get("spellID"), row.get("k")
                if readable(spell_id):
                    if k == "interrupted":
                        entry["spells"][spell_id]["interrupted"] += 1
                        if readable(row.get("name")):
                            entry["spells"][spell_id]["name"] = row["name"]
                        continue
                    if (k == "cast") == (spell_id in started):
                        continue
                elif k not in STARTED_KINDS:
                    continue
                spell_id = spell_key(row)
                spell = entry["spells"][spell_id]
                if readable(row.get("name")):
                    spell["name"] = row["name"]
                if row.get("interrupted") and not readable(row.get("spellID")):
                    spell["interrupted"] += 1
                spell["casts"] += 1
                length = row.get("length")
                if not readable(length) and row.get("took") is not None and not row.get("interrupted"):
                    length = row["took"]
                if length is not None:
                    spell["lengths"].add(length)
                for field in ("notInterruptible", "aimed"):
                    if row.get(field) is not None:
                        spell[field].add(row[field])
                t = row.get("t")
                if spell_id in last:
                    spell["gaps"].append(round(t - last[spell_id], 1))
                elif engaged.get(mob) is not None:
                    spell["first"].append(round(t - engaged[mob], 1))
                last[spell_id] = t
    out = []
    for name, inst in sorted(by_instance.items()):
        mobs = []
        for kind, entry in sorted(inst["mobs"].items(), key=lambda x: str(x[0])):
            spells = [{"spellID": sid, "name": sp["name"], "casts": sp["casts"], "interrupted": sp["interrupted"],
                       "lengths": sorted(sp["lengths"], key=str), "first": sorted(sp["first"]),
                       "gaps": sorted(sp["gaps"]), "notInterruptible": sorted(sp["notInterruptible"], key=str),
                       "aimed": sorted(sp["aimed"], key=str)}
                      for sid, sp in sorted(entry["spells"].items(), key=lambda x: -x[1]["casts"])]
            mobs.append({"mob": kind, "name": entry["name"], "seen": entry["seen"], "spells": spells})
        out.append({"instance": name, "pulls": inst["pulls"], "mobs": mobs})
    return out


def readability(pulls, loose):
    counts = defaultdict(lambda: [0, 0])
    for rows in [as_list(p.get("rows")) for p in pulls] + [loose]:
        for row in rows:
            fields = READ_FIELDS.get(row.get("k"), ())
            if row.get("secretTable"):
                counts[(row.get("k"), "(whole row)")][1] += 1
            for field in fields:
                v = row.get(field)
                if v is None:
                    continue
                counts[(row.get("k"), field)][0 if v != SECRET else 1] += 1
    return {"%s.%s" % key: {"readable": c[0], "secret": c[1]} for key, c in sorted(counts.items())}


def aura_checks(records):
    scans = {"rows": 0, "withAuras": 0, "secret": 0, "locked": 0, "secretID": 0, "big": 0, "bigSecret": 0,
             "errors": []}
    big_ids, after_cast, events = defaultdict(int), defaultdict(lambda: [0, 0]), defaultdict(int)
    for record in records:
        for field, n in (record.get("auraEvents") or {}).items():
            events[field] += n
        for row in as_list(record.get("rows")):
            k = row.get("k")
            if k not in ("aura scan", "aura scan after cast"):
                continue
            scans["rows"] += 1
            for field in ("secret", "locked", "secretID", "big", "bigSecret"):
                if row.get(field):
                    scans[field] += 1
            if row.get("tables"):
                scans["withAuras"] += 1
            if row.get("err") and row["err"] not in scans["errors"]:
                scans["errors"].append(row["err"])
            for sid in (row.get("bigIDs") or "").split(","):
                if sid:
                    big_ids[sid] += 1
            if k == "aura scan after cast":
                after_cast[row.get("spellID")][0 if row.get("big") else 1] += 1
    scans["bigIDs"] = dict(sorted(big_ids.items()))
    scans["afterCast"] = [{"spellID": sid, "big": n[0], "none": n[1]} for sid, n in sorted(after_cast.items(), key=str)]
    return {"scans": scans, "events": dict(sorted(events.items()))}


def engine(pulls, trash_pulls=()):
    rows = [row for p in pulls for row in as_list(p.get("rows"))]
    found = defaultdict(lambda: [0, 0])
    for row in rows:
        if row.get("k") == "own aura":
            found[row.get("spellID")][0 if row.get("found") else 1] += 1
    big = defaultdict(int)
    for row in rows:
        if row.get("k") == "big defensive":
            big[(row.get("spellID"), row.get("name"))] += 1
    return {"ownAura": [{"spellID": sid, "found": n[0], "missing": n[1]} for sid, n in sorted(found.items(), key=str)],
            "bigDefensives": [{"spellID": sid, "name": name, "count": n} for (sid, name), n in
                              sorted(big.items(), key=lambda x: -x[1])],
            "chatLocked": sum(1 for p in pulls if p.get("chatLockdown") is True),
            "pulls": len(pulls), "auras": aura_checks(list(pulls) + list(trash_pulls))}


def trash(loose):
    by_instance = defaultdict(lambda: {"casts": defaultdict(int), "debuffs": defaultdict(int)})
    for row in loose:
        inst = by_instance[row.get("instance") or "unknown"]
        k = row.get("k")
        if k in CAST_KINDS:
            inst["casts"][(row.get("npcID"), row.get("spellID"), row.get("name"))] += 1
        elif k == "aura added" and row.get("unit") == "player":
            inst["debuffs"][(row.get("spellID"), row.get("name"))] += 1
    out = []
    for name, inst in sorted(by_instance.items()):
        casts = sorted(inst["casts"].items(), key=lambda x: -x[1])
        debuffs = sorted(inst["debuffs"].items(), key=lambda x: -x[1])
        out.append({"instance": name,
                    "casts": [{"npcID": n, "spellID": sid, "name": nm, "count": c} for (n, sid, nm), c in casts],
                    "debuffs": [{"spellID": sid, "name": nm, "count": c} for (sid, nm), c in debuffs]})
    return out


def build(data):
    guide = journal_bosses(data["journal"])
    groups = defaultdict(list)
    for pull in data["pulls"]:
        groups[(pull.get("encounterID"), pull.get("difficultyID"))].append(pull)
    bosses = []
    for (encounter, difficulty), pulls in groups.items():
        per_pull = [bars(p) for p in pulls]
        info = guide.get(encounter, {})
        bosses.append({
            "encounterID": encounter, "difficultyID": difficulty,
            "difficulty": pulls[0].get("difficulty") or DIFFICULTY_NAMES.get(difficulty, str(difficulty)),
            "name": info.get("name") or pulls[0].get("name"), "instance": info.get("instance") or pulls[0].get("instance"),
            "abilities": info.get("abilities", []),
            "schedule": cluster(per_pull),
            "pulls": [{"date": p.get("date"), "build": p.get("build"), "result": p.get("result") or "unfinished",
                       "length": p.get("length"), "key": p.get("key"), "player": p.get("player"),
                       "timeline": p.get("timeline"), "zone": p.get("zone"), "truncated": bool(p.get("truncated")),
                       "bars": b, "events": others(p)} for p, b in zip(pulls, per_pull)],
        })
    bosses.sort(key=lambda b: (str(b["instance"]), str(b["name"]), str(b["difficultyID"])))
    return {"bosses": bosses, "trash": trash(data["loose"]), "trashPulls": trash_pulls(data["trashPulls"]),
            "readability": readability(data["pulls"] + data["trashPulls"], data["loose"]),
            "engine": engine(data["pulls"], data["trashPulls"]),
            "runs": data["runs"],
            "notes": data["notes"],
            "journal": data["journal"] and {"build": data["journal"].get("build"), "at": data["journal"].get("at")},
            "catalogue": catalogue_summary(data["catalogue"])}


def catalogue_summary(catalogue):
    events = as_list((catalogue or {}).get("events"))
    named = [e for e in events if readable(e.get("spellID"))]
    return catalogue and {"build": catalogue.get("build"), "events": len(events), "withSpell": len(named),
                          "list": [{"id": e.get("id"), "spellID": e.get("spellID"), "name": e.get("name")}
                                   for e in named]}


def fmt(v):
    if isinstance(v, (int, float)) and not isinstance(v, bool):
        return "%.1f" % v
    return "" if v is None else str(v)


def event_line(row):
    k = row.get("k")
    what = row.get("name") or row.get("text") or row.get("spellID") or ""
    if k == "restriction":
        what = "%s -> %s" % (row.get("restriction"), row.get("state"))
    elif k == "target":
        what = "%s (%s)" % (fmt(row.get("target")) or "nobody", fmt(row.get("role")))
    elif k == "targetable":
        what = "%s, attackable %s" % ("present" if row.get("exists") else "gone", fmt(row.get("attackable")))
    elif k == "zone":
        what = "%s, %s" % (fmt(row.get("zone")), fmt(row.get("sub")))
    elif k in ("aura added", "aura removed"):
        what = "%s on %s" % (what, row.get("unit"))
    return "%s %s" % (k, what)


def markdown(result):
    out = ["# Smart Reminders probe data", ""]
    j, c = result["journal"], result["catalogue"]
    out.append("Adventure Guide read: %s. Encounter events: %s." % (
        j and j["build"] or "no", c and "%d (%d with a spell)" % (c["events"], c["withSpell"]) or "no"))
    out += ["", "## What the game let the probe read", "", "| Field | Readable | Secret |", "|---|---|---|"]
    for field, n in result["readability"].items():
        out.append("| %s | %d | %d |" % (field, n["readable"], n["secret"]))
    e = result["engine"]
    out += ["", "## Engine checks", "", "Addon chat locked at the pull in %d of %d pulls." % (e["chatLocked"], e["pulls"])]
    if e["ownAura"]:
        out += ["", "| Your cast | Its aura found | Not found |", "|---|---|---|"]
        for a in e["ownAura"]:
            out.append("| %s | %d | %d |" % (a["spellID"], a["found"], a["missing"]))
    if e["bigDefensives"]:
        out += ["", "| Big defensive on you | Seen |", "|---|---|"]
        for b in e["bigDefensives"]:
            out.append("| %s (%s) | %d |" % (fmt(b["name"]), b["spellID"], b["count"]))
    a = e["auras"]
    if a["events"]:
        out += ["", "Aura events: %s." % ", ".join("%s %d" % kv for kv in a["events"].items())]
    sc = a["scans"]
    if sc["rows"]:
        out += ["", "Your buffs read by index (the read the engine's already-up check uses), %d reads: %d saw buffs, "
                "%d had a secret slot, %d a locked buff, %d a secret spell ID, %d a big defensive, %d a secret "
                "big-defensive answer." % (sc["rows"], sc["withAuras"], sc["secret"], sc["locked"], sc["secretID"],
                                           sc["big"], sc["bigSecret"])]
        if sc["errors"]:
            out.append("Errors: %s." % "; ".join(sc["errors"]))
        if sc["bigIDs"]:
            out.append("Big defensives seen: %s." % ", ".join("%s x%d" % kv for kv in sc["bigIDs"].items()))
        if sc["afterCast"]:
            out += ["", "| Your cast | Big defensive up after it | None |", "|---|---|---|"]
            for c in sc["afterCast"]:
                out.append("| %s | %d | %d |" % (c["spellID"], c["big"], c["none"]))
    for boss in result["bosses"]:
        pulls = boss["pulls"]
        out += ["", "## %s: %s (%s), encounter %s" % (boss["instance"], boss["name"], boss["difficulty"],
                                                       boss["encounterID"]), ""]
        kills = sum(1 for p in pulls if p["result"] == "kill")
        out.append("%d pulls, %d kills, longest %ss." % (len(pulls), kills,
                                                         fmt(max((p["length"] or 0) for p in pulls))))
        if boss["abilities"]:
            names = ["%s (%s)" % (a["title"], a["spellID"]) if a["spellID"] else str(a["title"])
                     for a in boss["abilities"]]
            out += ["", "Adventure Guide: " + "; ".join(names)]
        out += ["", "### Bar schedule across pulls", "",
                "| Lands at | Spread | Pulls | Bar lengths | Paused |", "|---|---|---|---|---|"]
        for c in boss["schedule"]:
            out.append("| %ss | %s-%ss | %d/%d | %s | %s |" % (
                fmt(c["at"]), fmt(c["from"]), fmt(c["to"]), c["pulls"], len(pulls),
                ", ".join(fmt(d) for d in c["durations"]), "yes" if c["paused"] else ""))
        for n, pull in enumerate(pulls, 1):
            key = pull["key"] and " +%s" % pull["key"].get("level") or ""
            out += ["", "### Pull %d: %s, %s after %ss%s%s" % (
                n, pull["date"], pull["result"], fmt(pull["length"]), key,
                " (truncated)" if pull["truncated"] else ""), "", "| Time | What |", "|---|---|"]
            lines = []
            for bar in pull["bars"]:
                label = bar["name"] if readable(bar["name"]) else "bar %s" % bar["id"]
                lands = "lands %ss" % fmt(bar["hit"]) if "hit" in bar else "never lands"
                lines.append((bar["added"] or 0, "bar added: %s, %ss, %s (%s)" % (
                    label, fmt(bar["duration"]), lands, bar["outcome"])))
            for row in pull["events"]:
                if row.get("k") not in QUIET_KINDS:
                    lines.append((row.get("t") or 0, event_line(row)))
            for t, text in sorted(lines, key=lambda x: x[0]):
                out.append("| %s | %s |" % (fmt(t), text.replace("|", "/").replace("\n", " ")))
    for inst in result["trashPulls"]:
        out += ["", "## Trash pulls: %s" % inst["instance"], "",
                "%d pulls. First is seconds from the mob entering combat to its first cast; gaps are between "
                "one mob's casts of the same spell." % inst["pulls"], "",
                "| Mob | Seen | Cast | Casts | Interrupted | Cast time | First | Gaps | Unkickable | Aimed |",
                "|---|---|---|---|---|---|---|---|---|---|"]
        for mob in inst["mobs"]:
            label = "%s (%s)" % (mob["name"], mob["mob"]) if mob["name"] and mob["name"] != mob["mob"] else str(mob["mob"])
            for sp in mob["spells"]:
                out.append("| %s | %d | %s (%s) | %d | %d | %s | %s | %s | %s | %s |" % (
                    label, mob["seen"], fmt(sp["name"]), sp["spellID"], sp["casts"], sp["interrupted"],
                    ", ".join(fmt(v) for v in sp["lengths"]), ", ".join(fmt(v) for v in sp["first"]),
                    ", ".join(fmt(v) for v in sp["gaps"]), ", ".join(fmt(v) for v in sp["notInterruptible"]),
                    ", ".join(fmt(v) for v in sp["aimed"])))
    for inst in result["trash"]:
        out += ["", "## Trash: %s" % inst["instance"], "", "| Mob (npc) | Cast | Seen |", "|---|---|---|"]
        for c in inst["casts"]:
            out.append("| %s | %s (%s) | %d |" % (c["npcID"], fmt(c["name"]), c["spellID"], c["count"]))
        if inst["debuffs"]:
            out += ["", "| Your debuff | Seen |", "|---|---|"]
            for d in inst["debuffs"]:
                out.append("| %s (%s) | %d |" % (fmt(d["name"]), d["spellID"], d["count"]))
    return "\n".join(out) + "\n"


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("files", nargs="+")
    parser.add_argument("--out", default="probe-out")
    args = parser.parse_args(argv)
    result = build(merge([load(path) for path in args.files]))
    os.makedirs(args.out, exist_ok=True)
    with open(os.path.join(args.out, "bosses.json"), "w", encoding="utf-8") as f:
        json.dump(result, f, indent=1, default=str)
    with open(os.path.join(args.out, "summary.md"), "w", encoding="utf-8") as f:
        f.write(markdown(result))
    print("read %d pulls of %d bosses and %d trash pulls into %s" % (
        sum(len(b["pulls"]) for b in result["bosses"]), len(result["bosses"]),
        sum(i["pulls"] for i in result["trashPulls"]), os.path.normpath(args.out)))
    return result


if __name__ == "__main__":
    main()
