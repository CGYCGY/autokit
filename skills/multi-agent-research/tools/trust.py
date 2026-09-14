#!/usr/bin/env python3
"""trust.py KIND DIR : mark DIR as trusted in the CLI's own config before it is launched there.
Every CLI shows a folder-trust dialog the first time it starts in a directory (Claude Code defaults it to
"No, exit"), and a workspace is always a new directory; pre-trusting beats answering dialogs by pane text."""
import json, os, sys
kind, d = sys.argv[1], os.path.realpath(sys.argv[2])
home = os.path.expanduser("~")
if kind == "claude":
    p = f"{home}/.claude.json"; c = json.load(open(p)) if os.path.exists(p) else {}
    proj = c.setdefault("projects", {}).setdefault(d, {})
    if not proj.get("hasTrustDialogAccepted"):
        proj["hasTrustDialogAccepted"] = True; json.dump(c, open(p, "w"), indent=2); print("trusted")
elif kind == "codex":
    p = f"{home}/.codex/config.toml"; s = open(p).read() if os.path.exists(p) else ""
    if f'[projects."{d}"]' not in s:
        open(p, "a").write(f'\n[projects."{d}"]\ntrust_level = "trusted"\n'); print("trusted")
elif kind == "agy":
    p = f"{home}/.gemini/antigravity-cli/settings.json"; c = json.load(open(p)) if os.path.exists(p) else {}
    tw = c.setdefault("trustedWorkspaces", [])
    if d not in tw:
        tw.append(d); json.dump(c, open(p, "w"), indent=2); print("trusted")
