"""Compare AAB contents. Entry sizes are not Google Play patch sizes."""

import argparse
import hashlib
from pathlib import Path
from zipfile import BadZipFile, ZipFile


def inventory(path):
    entries = {}
    with ZipFile(path) as bundle:
        if "BundleConfig.pb" not in bundle.namelist():
            raise ValueError(f"{path} is not an Android App Bundle")
        for item in bundle.infolist():
            if item.is_dir():
                continue
            if item.filename in entries:
                raise ValueError(f"Duplicate path in {path}: {item.filename}")
            digest = hashlib.sha256()
            with bundle.open(item) as stream:
                for block in iter(lambda: stream.read(1024 * 1024), b""):
                    digest.update(block)
            entries[item.filename] = (digest.digest(), item.compress_size)
    return entries


def compare(previous, current):
    old, new = inventory(previous), inventory(current)
    changed = removed = 0
    for name in sorted(old.keys() | new.keys()):
        if name not in new:
            removed += old[name][1]
            print(f"Removed {old[name][1]:>12,}  {name}")
        elif name not in old or old[name][0] != new[name][0]:
            action = "Added" if name not in old else "Changed"
            changed += new[name][1]
            print(f"{action:<7} {new[name][1]:>12,}  {name}")
    before, after = previous.stat().st_size, current.stat().st_size
    print(f"AAB bytes: {before:,} -> {after:,} ({after - before:+,})")
    print(f"Compressed entries: {changed:,} B added/changed, {removed:,} B removed")
    print("Includes signatures and all ABIs. Google Play download size is unknown.")
    return changed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("previous", type=Path)
    parser.add_argument("current", type=Path)
    parser.add_argument("--max-changed-bytes", type=int,
                        help="Fail if added and modified compressed entries exceed this budget")
    args = parser.parse_args()
    try:
        changed = compare(args.previous, args.current)
    except (OSError, BadZipFile, ValueError) as error:
        parser.error(str(error))
    if args.max_changed_bytes is not None and changed > args.max_changed_bytes:
        parser.exit(1, "Changed entry budget exceeded.\n")


if __name__ == "__main__":
    main()
