"""Write Reminders/Data/Dialogue.lua: the spoken NPC lines Mute NPC Dialogue mutes.

A sound file counts as NPC dialogue when a SoundKit with a DialogType plays it. Left out:
player-character voices (sound/character/...) and any file a non-dialogue kit also plays.

File IDs are written as inclusive first/last ranges. A gap of up to MAX_GAP IDs between two
dialogue files is bridged only when the listfile names every ID in it as something other than
a sound file, so muting them changes nothing. An unnamed ID could be a sound the game plays
without a SoundKit, so it ends the range.

Usage:
  python build_dialogue_mutes.py <build> <csv_dir>
<csv_dir> holds SoundKit.csv and SoundKitEntry.csv for that build and the community listfile:
  curl -o SoundKit.csv "https://wago.tools/db2/SoundKit/csv?build=<build>"
  curl -o SoundKitEntry.csv "https://wago.tools/db2/SoundKitEntry/csv?build=<build>"
  curl -Lo community-listfile.csv https://github.com/wowdev/wow-listfile/releases/latest/download/community-listfile.csv
Writes Reminders/Data/Dialogue.lua.
"""

import csv
import sys
from pathlib import Path

SOUND_EXTENSIONS = (".ogg", ".mp3", ".wav")
MAX_GAP = 64
OUT = Path(__file__).resolve().parent.parent / "Reminders" / "Data" / "Dialogue.lua"


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    build, folder = sys.argv[1], Path(sys.argv[2])
    kits, entries, listfile = (folder / name for name in
                               ("SoundKit.csv", "SoundKitEntry.csv", "community-listfile.csv"))

    with open(kits, newline="", encoding="utf-8") as f:
        dialogue_kits = {row["ID"] for row in csv.DictReader(f) if row["DialogType"] != "0"}

    dialogue, other = set(), set()
    with open(entries, newline="", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            file_id = int(row["FileDataID"])
            (dialogue if row["SoundKitID"] in dialogue_kits else other).add(file_id)

    paths = {}
    with open(listfile, encoding="utf-8", errors="replace") as f:
        for line in f:
            file_id, _, path = line.rstrip("\n").partition(";")
            paths[int(file_id)] = path.lower()

    player_voices = {i for i in dialogue if paths.get(i, "").startswith("sound/character/")}
    muted = dialogue - other - player_voices
    audible = other | player_voices
    audible |= {i for i, p in paths.items() if p.endswith(SOUND_EXTENSIONS) and i not in muted}

    ranges = []
    for file_id in sorted(muted):
        if ranges:
            last = ranges[-1][1]
            gap = range(last + 1, file_id)
            if len(gap) <= MAX_GAP and all(i in paths and i not in audible for i in gap):
                ranges[-1][1] = file_id
                continue
        ranges.append([file_id, file_id])

    lines = [
        "-- Dialogue.lua: the NPC speech files Mute NPC Dialogue mutes, %d files as first, last file ID pairs."
        % len(muted),
        "-- Written by Tools/build_dialogue_mutes.py from build %s; rerun it after a patch instead of editing this file." % build,
        "local ns = _G.NaowhSmartReminders",
        "",
        "ns.Reminders.DIALOGUE_FILES = {",
    ]
    for i in range(0, len(ranges), 6):
        lines.append("    " + " ".join("%d, %d," % (a, b) for a, b in ranges[i:i + 6]))
    lines.append("}")
    OUT.write_text("\n".join(lines) + "\n", encoding="ascii", newline="\r\n")

    span = sum(b - a + 1 for a, b in ranges)
    print("%d files, %d ranges, %d IDs covered -> %s" % (len(muted), len(ranges), span, OUT.name))


if __name__ == "__main__":
    main()
