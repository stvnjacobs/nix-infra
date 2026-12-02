#!/usr/bin/env python3
"""Stack the JPG and RAW files of each shot in Immich.

File names do not identify a shot. USB Copy names files by when the camera
wrote them, so the JPG and RAW of one shot can get different names, and
files from different shots can share one. Instead, each supported camera has
a rule that names the EXIF tags identifying one shot. The script reads them
from the original files with exiftool, and every file of the same shot goes
in one stack, with a JPG on top.

Files from cameras without a rule are left alone and counted. Only assets
that are not already in a stack are considered, so running this again
stacks only new shots.

It prints what it would do unless --apply is given.

Create an API key in Immich under Account Settings, API Keys, with the
asset.read and stack.create permissions, and pass it in IMMICH_API_KEY.
"""

import argparse
import json
import os
import posixpath
import subprocess
import sys
import urllib.error
import urllib.request
from collections import Counter, defaultdict

JPG = {".jpg", ".jpeg"}
RAW = {
    ".arw", ".cr2", ".cr3", ".dng", ".nef", ".orf", ".pef", ".raf", ".rw2", ".srw",
}

# Keyed by the Make and Model tags, with Make upper-cased.
RULES = {
    # ImageCount goes up with every shutter press.
    ("FUJIFILM", "X100V"): ["ImageCount"],
    # The shot number restarts when the camera is switched on, so it is only
    # unique together with the capture time.
    ("SONY", "DSC-RX100M2"): ["DateTimeOriginal", "ShotNumberSincePowerUp"],
}
TAGS = sorted({"Make", "Model"} | {tag for tags in RULES.values() for tag in tags})


def api(base, key, path, body):
    request = urllib.request.Request(
        base.rstrip("/") + "/api" + path,
        data=json.dumps(body).encode(),
        headers={"x-api-key": key, "content-type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(request) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        sys.exit(f"POST {path} failed with {error.code}: {error.read().decode()}")


def unstacked_images(base, key, library_id):
    query = {"size": 1000, "withStacked": False, "filter": {"type": {"eq": "IMAGE"}}}
    if library_id:
        query["filter"]["libraryId"] = {"eq": library_id}
    # Read every page before creating any stacks. Stacking removes assets from
    # these results, which would shift the offsets that the cursor encodes.
    while True:
        page = api(base, key, "/search/metadata", query)["assets"]
        yield from page["items"]
        if not page.get("nextCursor"):
            return
        query["cursor"] = page["nextCursor"]


def read_exif(paths):
    exif = {}
    for start in range(0, len(paths), 500):
        batch = paths[start : start + 500]
        result = subprocess.run(
            ["exiftool", "-json", "-fast", "-q", "-q", *(f"-{t}" for t in TAGS), *batch],
            capture_output=True,
            text=True,
        )
        if result.stdout.strip():
            for entry in json.loads(result.stdout):
                exif[entry["SourceFile"]] = entry
        print(f"read EXIF of {start + len(batch)}/{len(paths)} files", file=sys.stderr)
    return exif


def shot_id(tags):
    camera = (str(tags.get("Make", "")).upper(), str(tags.get("Model", "")))
    rule = RULES.get(camera)
    if rule is None:
        return None, f"no rule for {' '.join(camera).strip() or 'unknown camera'}"
    values = [tags.get(tag) for tag in rule]
    missing = [tag for tag, value in zip(rule, values) if value is None]
    if missing:
        return None, f"no {', '.join(missing)}"
    return (*camera, *values), None


def is_jpg(asset):
    return posixpath.splitext(asset["originalPath"])[1].lower() in JPG


def names(assets):
    return ", ".join(posixpath.basename(a["originalPath"]) for a in assets)


def stacks(assets):
    candidates = [
        a for a in assets
        if posixpath.splitext(a["originalPath"])[1].lower() in JPG | RAW
    ]
    exif = read_exif([a["originalPath"] for a in candidates])

    shots = defaultdict(list)
    skipped = Counter()
    for asset in candidates:
        tags = exif.get(asset["originalPath"])
        shot, reason = shot_id(tags) if tags else (None, "no EXIF")
        if shot is None:
            skipped[reason] += 1
            continue
        # Keeping shots within one day folder guards against a counter that
        # wraps around and repeats years later.
        shots[(posixpath.dirname(asset["originalPath"]), *shot)].append(asset)

    for shot, files in sorted(shots.items(), key=lambda item: str(item[0])):
        if len(files) < 2:
            continue
        files = sorted(files, key=lambda a: (not is_jpg(a), a["originalPath"]))
        if not is_jpg(files[0]):
            print(f"skipping {names(files)}: no JPG to put on top", file=sys.stderr)
            skipped["no JPG to put on top"] += 1
            continue
        yield shot, files

    for reason, count in sorted(skipped.items()):
        print(f"skipped: {reason}: {count}", file=sys.stderr)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--url", default="http://localhost:2283")
    parser.add_argument("--library", help="only stack assets in this library ID")
    parser.add_argument("--apply", action="store_true", help="create the stacks")
    args = parser.parse_args()

    key = os.environ.get("IMMICH_API_KEY")
    if not key:
        sys.exit("set IMMICH_API_KEY")

    found = list(stacks(unstacked_images(args.url, key, args.library)))
    for count, (shot, assets) in enumerate(found, 1):
        if args.apply:
            api(args.url, key, "/stacks", {"assetIds": [a["id"] for a in assets]})
            print(f"[{count}/{len(found)}] stacked {names(assets)}")
        else:
            print(f"would stack {names(assets)}  ({shot[0]})")

    sizes = Counter(len(assets) for _, assets in found)
    summary = ", ".join(f"{n} with {size} files" for size, n in sorted(sizes.items()))
    verb = "stacked" if args.apply else "found"
    print(f"{verb} {len(found)} stacks: {summary}", file=sys.stderr)


if __name__ == "__main__":
    main()
