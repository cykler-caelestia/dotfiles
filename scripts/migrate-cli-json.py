#!/usr/bin/env python3
"""Carry the old cli's settings over from cli.json to config.json.

The cli used to read ~/.config/caelestia/cli.json. The one built on caelestia-lib reads
~/.config/caelestia/config.json instead, and the Hyprland config's special workspaces follow it
there, so whatever an account set up in cli.json (the theme hook, its toggles, record and the
rest) is copied across once.

config.json is the user's own by now, so it is only ever added to: a key it already has keeps its
value, however cli.json sets it. Two things are not copied as they are. The theme's enableX
switches are theme.targets.x in config.json, so they move there, and dots is left out, since the
lib keeps the dotfiles' source in dots.json and reads cli.json itself for that while it moves an
old install over. cli.json stays where it is, and a marker in the state directory stops the copy
from happening twice, so something deleted from config.json afterwards stays deleted.
"""

import json
import os
import sys
from pathlib import Path

config = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "caelestia"
state = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "caelestia"
cli_json = config / "cli.json"
config_json = config / "config.json"
marker = state / "cli-json-migrated"

if marker.exists() or not cli_json.exists():
    sys.exit(0)


def load(path: Path) -> dict:
    try:
        data = json.loads(path.read_text()) if path.exists() else {}
    except (OSError, json.JSONDecodeError) as e:
        sys.exit(f"cli.json: {path} could not be read ({e}), so nothing was copied to {config_json}")
    if not isinstance(data, dict):
        sys.exit(f"cli.json: {path} is not a JSON object, so nothing was copied to {config_json}")
    return data


def translate(old: dict) -> dict:
    """cli.json's settings under config.json's names."""
    new = {}
    for key, value in old.items():
        if key == "dots":
            continue
        if key == "theme" and isinstance(value, dict):
            theme = {}
            targets = {}
            for name, setting in value.items():
                if name.startswith("enable") and len(name) > len("enable") and isinstance(setting, bool):
                    target = name[len("enable"):]
                    # the terminal was the one switch whose name the lib spells out
                    target = "terminal" if target == "Term" else target[0].lower() + target[1:]
                    targets[target] = setting
                else:
                    theme[name] = setting
            if targets:
                theme["targets"] = targets
            new[key] = theme
        else:
            new[key] = value
    return new


def fill(into: dict, values: dict) -> bool:
    """Add what into lacks, going down into objects both have; True when anything was added."""
    changed = False
    for key, value in values.items():
        if key not in into:
            into[key] = value
            changed = True
        elif isinstance(into[key], dict) and isinstance(value, dict):
            changed |= fill(into[key], value)
    return changed


old = load(cli_json)
current = load(config_json)
if fill(current, translate(old)):
    config_json.parent.mkdir(parents=True, exist_ok=True)
    tmp = config_json.with_name(config_json.name + ".tmp")
    tmp.write_text(json.dumps(current, indent=4) + "\n")
    os.replace(tmp, config_json)
    print(f"cli.json: copied its settings to {config_json}")

state.mkdir(parents=True, exist_ok=True)
marker.touch()
