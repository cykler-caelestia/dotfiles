#!/usr/bin/env python3
"""Make the CLI run theme-hooks.sh after each scheme change.

The hook goes in theme.postHook of ~/.config/caelestia/config.json. That file is the user's own, so
it is only ever added to: a hook that is already there keeps running, with this one after it, and
running this again changes nothing.
"""

import json
import os
import sys
from pathlib import Path

config = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
config_json = config / "caelestia" / "config.json"
hook = 'bash "${XDG_CONFIG_HOME:-$HOME/.config}/caelestia/theme-hooks.sh"'

try:
    data = json.loads(config_json.read_text()) if config_json.exists() else {}
except json.JSONDecodeError as e:
    sys.exit(f"theme-hooks: {config_json} is not valid JSON ({e}), so the hook was not added")
if not isinstance(data, dict) or not isinstance(data.get("theme", {}), dict):
    sys.exit(f"theme-hooks: {config_json} is not laid out as expected, so the hook was not added")

theme = data.setdefault("theme", {})
current = str(theme.get("postHook", "")).strip()
if "theme-hooks.sh" in current:
    sys.exit(0)

theme["postHook"] = f"{current}; {hook}" if current else hook
config_json.parent.mkdir(parents=True, exist_ok=True)
tmp = config_json.with_name(config_json.name + ".tmp")
tmp.write_text(json.dumps(data, indent=4) + "\n")
os.replace(tmp, config_json)
print(f"theme-hooks: added to {config_json}")
