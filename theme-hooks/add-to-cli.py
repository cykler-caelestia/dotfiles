#!/usr/bin/env python3
"""Make the CLI run theme-hooks.sh after each scheme change.

The hook goes in theme.postHook of ~/.config/caelestia/cli.json. That file is the user's own, so it
is only ever added to: a hook that is already there keeps running, with this one after it, and
running this again changes nothing.
"""

import json
import os
import sys
from pathlib import Path

config = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
cli_json = config / "caelestia" / "cli.json"
hook = 'bash "${XDG_CONFIG_HOME:-$HOME/.config}/caelestia/theme-hooks.sh"'

try:
    data = json.loads(cli_json.read_text()) if cli_json.exists() else {}
except json.JSONDecodeError as e:
    sys.exit(f"theme-hooks: {cli_json} is not valid JSON ({e}), so the hook was not added")

theme = data.setdefault("theme", {})
current = theme.get("postHook", "").strip()
if "theme-hooks.sh" in current:
    sys.exit(0)

theme["postHook"] = f"{current}; {hook}" if current else hook
cli_json.parent.mkdir(parents=True, exist_ok=True)
cli_json.write_text(json.dumps(data, indent=4) + "\n")
print(f"theme-hooks: added to {cli_json}")
