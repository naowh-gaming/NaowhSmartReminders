"""Test build for testers. From the repo root:

    python Tools/test_zip.py [--out DIR]

Zips the committed HEAD as NaowhSmartReminders/ (the files git archive ships, so no Tools) with
the Libs fetched into this checkout, and stamps the TOC "## Version" and ns.CODE_BUILD as
<version>-ptr-test-<commit>. The addon saves that build in its settings at login, so a settings
file sent in by a tester shows which build wrote it. The zip goes to the Desktop unless --out is
given; prints its path. Refuses a checkout with uncommitted changes to tracked files.
"""
import argparse
import io
import subprocess
import sys
import tarfile
import zipfile
from pathlib import Path

from release import CORE, TOC, VERSION, ReleaseError, git, replace_line

ADDON = "NaowhSmartReminders"


def build(root, out):
    root = Path(root)
    if git(root, "status", "--porcelain", "--untracked-files=no").stdout.strip():
        raise ReleaseError("commit your changes first: the zip is built from HEAD")
    commit = git(root, "rev-parse", "--short=7", "HEAD").stdout.strip()
    archive = subprocess.run(["git", "archive", "--format=tar", f"--prefix={ADDON}/", "HEAD"],
                             cwd=root, capture_output=True, check=True).stdout

    files = {}
    with tarfile.open(fileobj=io.BytesIO(archive)) as tar:
        for member in tar:
            if member.isfile() and not member.name.split("/")[1].startswith("."):
                files[member.name] = tar.extractfile(member).read()

    toc_name, core_name = f"{ADDON}/{TOC}", f"{ADDON}/{CORE}"
    toc = files[toc_name].decode("utf-8")
    current = next((line.split(":", 1)[1].strip() for line in toc.splitlines()
                    if line.startswith("## Version:")), "")
    match = VERSION.match(current)
    if not match:
        raise ReleaseError(f"{TOC} has no version to build on: '{current}'")
    version = f"{'.'.join(match.groups()[:3])}-ptr-test-{commit}"
    files[toc_name] = replace_line(toc, r"^(## Version:[ \t]*)[^\r\n]*", rf"\g<1>{version}",
                                   f"{TOC} has no '## Version' line").encode("utf-8")
    files[core_name] = replace_line(files[core_name].decode("utf-8"), r'^(ns\.CODE_BUILD = ")[^"\r\n]*(")',
                                    rf"\g<1>{version}\g<2>", f"{CORE} has no ns.CODE_BUILD line").encode("utf-8")

    libs = root / "Libs"
    for path in sorted(libs.rglob("*")):
        relative = path.relative_to(root).as_posix()
        if path.is_file() and not any(part.startswith(".git") for part in path.relative_to(libs).parts):
            files.setdefault(f"{ADDON}/{relative}", path.read_bytes())
    if not any(name.startswith(f"{ADDON}/Libs/") and not name.endswith("embeds.xml") for name in files):
        raise ReleaseError("Libs/ holds only embeds.xml: fetch the libraries into this checkout first")

    zip_path = Path(out) / f"{ADDON}-{version}.zip"
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
        for name in sorted(files):
            z.writestr(name, files[name])
    return zip_path


def main(argv=None):
    parser = argparse.ArgumentParser(description="Zip HEAD as a stamped test build.")
    parser.add_argument("--out", default=str(Path.home() / "Desktop"))
    args = parser.parse_args(argv)
    try:
        print(build(".", args.out))
    except ReleaseError as error:
        print(f"test_zip: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
