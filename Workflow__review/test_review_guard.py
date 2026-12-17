"""Run using python test_review_guard.py; checks the command entry point."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

script = Path(__file__).with_name("review_guard.py")
with TemporaryDirectory() as path:
    root = Path(path)
    bundle = root / "example"
    bundle.mkdir()
    file = bundle / "draft.txt"
    file.write_bytes(b"Reviewed")
    seal = bundle / "seal.json"
    seal.write_text(json.dumps({"schema":1,"files":{"draft.txt":hashlib.sha256(file.read_bytes()).hexdigest()}}))
    approval = bundle / "approval.json"
    approval.write_text(json.dumps({"schema":1,"seal_sha256":hashlib.sha256(seal.read_bytes()).hexdigest()}))
    env = {**os.environ, "REVIEW_GUARD_DIR":str(root)}
    def check(active=False):
        run = subprocess.run([sys.executable, str(script)],env=env,input=json.dumps({"stop_hook_active":active}),text=True,check=True,capture_output=True)
        return json.loads(run.stdout)
    assert check() == {}, "valid bundle rejected"
    approval.write_text(json.dumps({"schema":1,"seal_sha256":"1"*64}))
    assert check()["decision"] == "block", "stale approval accepted"
    approval.write_text(json.dumps({"schema":1,"seal_sha256":hashlib.sha256(seal.read_bytes()).hexdigest()}))
    file.write_bytes(b"Modified")
    assert check()["decision"] == "block", "changed file accepted"
    assert check(True) == {}, "loop guard broken"
    file.write_bytes(b"Reviewed")
    (bundle / "extra.txt").write_text("Extra")
    assert check()["decision"] == "block", "new file accepted"
    (bundle / "extra.txt").unlink()
    seal.write_text(json.dumps({"schema":1,"files":{"../draft.txt":"1"*64}}))
    assert check()["decision"] == "block", "path traversal accepted"
print("PASS: valid/modified/additional files, stale approval, path traversal rejection, stop recursion.")
