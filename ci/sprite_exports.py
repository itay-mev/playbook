#!/usr/bin/env python3
"""Export and verify the runtime Aseprite sources under assets/sprites."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SPRITES = ROOT / "assets" / "sprites"
MANIFEST = SPRITES / "exports.json"
EXPORT_COMMAND = "python ci/sprite_exports.py export"


def repo_path(path):
    return path.relative_to(ROOT).as_posix()


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def export_sprites(sources, aseprite_bin):
    # Stage beside the manifest so replacements can stay on the same filesystem.
    # Keep existing exports in place if Aseprite fails on any source.
    with tempfile.TemporaryDirectory(prefix=".sprite-export-", dir=SPRITES) as directory:
        staging = Path(directory)
        entries = {}
        exports = []
        for index, source in enumerate(sources):
            png = source.with_suffix(".png")
            output = staging / str(index) / png.name
            output.parent.mkdir()
            source_hash = sha256(source)
            try:
                subprocess.run(
                    [aseprite_bin, "--batch", str(source), "--save-as", str(output)],
                    check=True,
                )
            except FileNotFoundError as error:
                raise ValueError("Aseprite executable not found. Set ASEPRITE_BIN to its full path.") from error
            except subprocess.CalledProcessError as error:
                raise ValueError(f"{repo_path(source)}: Aseprite exited with status {error.returncode}.") from error

            if list(output.parent.iterdir()) != [output] or not output.is_file():
                raise ValueError(f"{repo_path(source)}: expected one exported PNG with the same basename.")
            with output.open("rb") as image:
                if image.read(8) != b"\x89PNG\r\n\x1a\n":
                    raise ValueError(f"{repo_path(source)}: Aseprite did not produce a valid PNG header.")
            if sha256(source) != source_hash:
                raise ValueError(f"{repo_path(source)} changed during export. Run the export again.")

            entries[repo_path(source)] = {
                "source_sha256": source_hash,
                "png_sha256": sha256(output),
            }
            exports.append((output, png))

        manifest = staging / MANIFEST.name
        manifest.write_bytes((json.dumps(entries, indent=2, sort_keys=True) + "\n").encode("utf-8"))
        for output, png in exports:
            output.replace(png)
        manifest.replace(MANIFEST)

    print(f"Exported {len(sources)} sprite(s) and wrote {repo_path(MANIFEST)}.")


def check_freshness(sources):
    try:
        entries = json.loads(MANIFEST.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return [f"{repo_path(MANIFEST)} is missing. Run {EXPORT_COMMAND}."]
    except json.JSONDecodeError as error:
        return [f"{repo_path(MANIFEST)} is invalid JSON: {error}. Run {EXPORT_COMMAND}."]
    if not isinstance(entries, dict):
        return [f"{repo_path(MANIFEST)} must be a JSON object. Run {EXPORT_COMMAND}."]

    errors = []
    for source in sources:
        name = repo_path(source)
        png = source.with_suffix(".png")
        expected = entries.pop(name, None)
        if not png.is_file():
            errors.append(f"{repo_path(png)} is missing (source: {name}).")
            continue

        actual = {"source_sha256": sha256(source), "png_sha256": sha256(png)}
        if expected is None:
            errors.append(f"{name} has no export manifest entry.")
        elif expected != actual:
            errors.append(f"{repo_path(png)} is stale: the source or PNG differs from the export manifest.")

    for name in sorted(entries):
        errors.append(f"{repo_path(MANIFEST)} has an obsolete entry for {name}.")
    if errors:
        errors.append(f"Run {EXPORT_COMMAND} and commit the updated source, PNG and manifest.")
    return errors


def read_godot_settings(path):
    settings = {}
    section = ""
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line.startswith("[") and line.endswith("]"):
            section = line[1:-1]
        elif line and not line.startswith(";") and "=" in line:
            key, value = line.split("=", 1)
            settings[section, key.strip()] = value.strip()
    return settings


def check_imports(pngs):
    errors = []
    project = read_godot_settings(ROOT / "project.godot")
    if project.get(("rendering", "textures/canvas_textures/default_texture_filter")) != "0":
        errors.append("project.godot: set Rendering > Textures > Canvas Textures > Default Texture Filter to Nearest.")

    for png in pngs:
        metadata = png.with_suffix(".png.import")
        if not metadata.is_file():
            errors.append(f"{repo_path(metadata)} is missing. Import the PNG in Godot and commit its metadata.")
            continue

        settings = read_godot_settings(metadata)
        if settings.get(("remap", "importer")) != '"texture"':
            errors.append(f"{repo_path(metadata)}: use the Godot texture importer.")
        if settings.get(("deps", "source_file")) != f'"res://{repo_path(png)}"':
            errors.append(f"{repo_path(metadata)}: reimport the PNG to correct its source_file.")
        if settings.get(("params", "mipmaps/generate")) != "false":
            errors.append(f"{repo_path(metadata)}: turn off Mipmaps > Generate and reimport.")
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("export", "check"))
    args = parser.parse_args()
    sources = sorted(SPRITES.rglob("*.aseprite"), key=repo_path)

    try:
        if args.command == "export":
            export_sprites(sources, os.environ.get("ASEPRITE_BIN", "aseprite"))
            return 0

        pngs = sorted(SPRITES.rglob("*.png"), key=repo_path)
        errors = check_freshness(sources) + check_imports(pngs)
    except (OSError, ValueError) as error:
        errors = [str(error)]

    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print(f"Sprite checks passed: {len(sources)} export pair(s), {len(pngs)} PNG import(s) and nearest canvas filtering.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
