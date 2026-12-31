"""Attach verified official template symbols to AGP's SYMBOL_TABLE output."""
import argparse
import hashlib
import re
import shutil
import subprocess
from pathlib import Path
from zipfile import ZipFile

# godotengine/godot-builds 4.7.2-stable, template_release.android (not editor).
DIGEST = "4bc879f6ef3967dadd55d60382fe36cd79c700877280e5b410527a5ddcb72e49"
LIBRARY = "libgodot_android.so"


def extract(archive, entry, path):
    with archive.open(entry) as source, path.open("wb") as dest:
        shutil.copyfileobj(source, dest, 1024 * 1024)


def build_id(reader, path):
    notes = subprocess.check_output([reader, "-n", path], text=True)
    match = re.search(r"Build ID: ([0-9a-f]+)", notes)
    if not match:
        raise ValueError(f"Missing Build ID in {path}")
    return match[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("symbols", "aar", "ndk", "out"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    reader = next(args.ndk.glob("toolchains/llvm/prebuilt/*/bin/llvm-readelf*"))
    digest = hashlib.sha256()
    with args.symbols.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    if digest.hexdigest() != DIGEST:
        raise ValueError("Wrong Godot release archive or checksum")
    with ZipFile(args.symbols) as symbols, ZipFile(args.aar) as aar:
        for abi in ("arm64-v8a", "armeabi-v7a"):
            folder = args.out / abi
            folder.mkdir(parents=True, exist_ok=True)
            binary = folder / LIBRARY
            debug = folder / (LIBRARY + ".dbg")
            target = folder / (LIBRARY + ".sym")
            try:
                extract(aar, f"jni/{abi}/{LIBRARY}", binary)
                entry, = [p for p in symbols.namelist() if abi in p and LIBRARY in p]
                extract(symbols, entry, debug)
                subprocess.run([reader.with_name("llvm-objcopy"), "--only-keep-debug", debug, target], check=True)
                subprocess.run([reader.with_name("llvm-objcopy"), "--strip-debug", target], check=True)
                identity = build_id(reader, binary)
                if identity != build_id(reader, target):
                    raise ValueError(f"Template mismatch for {abi}")
                if ".symtab" not in subprocess.check_output([reader, "-S", target], text=True):
                    raise ValueError(f"Missing symbol table for {abi}")
                print(abi, identity, target.stat().st_size)
            finally:
                for path in (binary, debug):
                    if path.exists():
                        path.unlink()


if __name__ == "__main__":
    main()
