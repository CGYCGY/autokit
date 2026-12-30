#!/usr/bin/env python3
"""trust.py KIND DIR : mark DIR as trusted in the CLI's own config before it is launched there.
Every CLI shows a folder-trust dialog the first time it starts in a directory (Claude Code defaults it to
"No, exit"), and a workspace is always a new directory; pre-trusting beats answering dialogs by pane text."""
import fcntl, json, os, sys, tempfile
kind, d = sys.argv[1], os.path.realpath(sys.argv[2])
home = os.path.expanduser("~")


def load(p):
    return json.load(open(p)) if os.path.exists(p) else {}


def save(p, c):
    # The CLIs read these files while sessions start in parallel; a rename never shows them a half-written one.
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(p), prefix=".trust-")
    with os.fdopen(fd, "w") as f:
        json.dump(c, f, indent=2)
    if os.path.exists(p):
        os.chmod(tmp, os.stat(p).st_mode & 0o777)
    os.replace(tmp, p)


# session.sh starts workers in parallel: without the lock two read-modify-writes drop one of the entries.
# It only serialises trust.py against itself; a CLI rewriting its own config at the same moment can still win.
with open(os.path.join(tempfile.gettempdir(), f"mar-trust-{os.getuid()}.lock"), "w") as lock:
    fcntl.flock(lock, fcntl.LOCK_EX)
    if kind == "claude":
        p = f"{home}/.claude.json"; c = load(p)
        proj = c.setdefault("projects", {}).setdefault(d, {})
        if not proj.get("hasTrustDialogAccepted"):
            proj["hasTrustDialogAccepted"] = True; save(p, c); print("trusted")
    elif kind == "codex":
        p = f"{home}/.codex/config.toml"; s = open(p).read() if os.path.exists(p) else ""
        if f'[projects."{d}"]' not in s:
            open(p, "a").write(f'\n[projects."{d}"]\ntrust_level = "trusted"\n'); print("trusted")
    elif kind == "agy":
        p = f"{home}/.gemini/antigravity-cli/settings.json"; c = load(p)
        tw = c.setdefault("trustedWorkspaces", [])
        if d not in tw:
            tw.append(d); save(p, c); print("trusted")
