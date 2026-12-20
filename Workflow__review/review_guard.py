"""Verify locally reviewed bundles for a Codex Stop hook. No network or writes."""
from __future__ import annotations
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import sys

NAMES = {"seal.json", "approval.json", "sent.json"}

def valid_hex(digest):
    return isinstance(digest, str) and bool(re.fullmatch(r"[0-9a-f]{64}", digest))

def blocked(reason):
    return {"decision":"block", "reason":reason}

def regular_file(path):
    return path.is_file() and not linked(path)

def linked(path):
    is_junction = getattr(path, "is_junction", lambda: False)
    return path.is_symlink() or is_junction()

def walk(bundle):
    files = set()
    for location, dirs, names in os.walk(bundle, followlinks=False):
        parent = Path(location)
        if any(linked(parent / d) for d in dirs):
            raise ValueError("Linked directories are not allowed in reviewed bundles.")
        for name in names:
            path = parent / name
            if not regular_file(path):
                raise ValueError("Linked or unsupported file encountered.")
            rel = path.relative_to(bundle).as_posix()
            if rel not in NAMES:
                files.add(rel)
    return files

def verify(bundle):
    seal = bundle / "seal.json"
    if not regular_file(seal):
        raise ValueError("Seal must be a regular file.")
    raw = seal.read_bytes()
    data = json.loads(raw)
    pairs = data.get("files")
    if data.get("schema") != 1 or not isinstance(pairs, dict) or not pairs:
        raise ValueError("Malformed version-1 file seal.")
    for name, digest in pairs.items():
        p = PurePosixPath(name)
        if not name or p.is_absolute() or str(p) != name or ".." in p.parts or any(c in name for c in "\\:") or name in NAMES or not valid_hex(digest):
            raise ValueError("Invalid path or checksum in seal.")
    if walk(bundle) != set(pairs):
        raise ValueError("Bundle files added or removed since review.")
    for name, digest in pairs.items():
        path = bundle.joinpath(*PurePosixPath(name).parts)
        with path.open("rb") as handle:
            if hashlib.file_digest(handle, "sha256").hexdigest() != digest:
                raise ValueError("Bundle file changed since review.")
    approval = bundle / "approval.json"
    if approval.exists() or linked(approval):
        if not regular_file(approval):
            raise ValueError("Approval must be a regular file.")
        ap = json.loads(approval.read_bytes())
        if ap.get("schema") != 1 or ap.get("seal_sha256") != hashlib.sha256(raw).hexdigest():
            raise ValueError("Recorded approval points to a different seal.")

def check(root):
    if not root.is_dir() or linked(root):
        return blocked("Configured review directory cannot be verified.")
    failures = 0
    for bundle in sorted(root.iterdir()):
        if linked(bundle) or not bundle.is_dir():
            continue
        if (bundle / "sent.json").exists() and not linked(bundle / "sent.json"):
            continue
        seal = bundle / "seal.json"
        if not seal.exists() and not linked(seal):
            continue
        try:
            verify(bundle)
        except (OSError, ValueError, KeyError, TypeError, AttributeError):
            failures += 1
    if failures:
        return blocked(f"{failures} reviewed bundle(s) changed or could not be checked. Do not submit them. Request fresh review without recording approval yourself.")
    return {}

def main():
    try:
        event = json.load(sys.stdin)
        configured = os.environ.get("REVIEW_GUARD_DIR","").strip()
        if not configured or event.get("stop_hook_active"):
            return {}
        return check(Path(configured).absolute())
    except (OSError, ValueError, AttributeError):
        return blocked("Reviewed bundle verification failed; do not submit until checked.")

if __name__ == "__main__":
    print(json.dumps(main()))
