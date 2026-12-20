# Reviewed bundle guard

Optional Codex Stop hook for a local workflow where a user reviews selected files before they are sent or submitted. Detects added, missing or changed files in sealed bundles. If an approval record is present, verifies that it refers to the exact existing seal. This guard only reads; it never creates approval, submits an application, calls an external service or sends a file.

## Configure

Requires Python 3.11+. To enable the hook, merge `hooks.example.json` into your Codex hook configuration. The example assumes this folder lives at `hooks/Workflow__review`. Verify the command path and pass `REVIEW_GUARD_DIR` to Codex. Each immediate child of that directory is one bundle. An unset variable bypasses the hook.

Your local review workflow must write:

- `seal.json`: `{"schema":1,"files":{"draft.txt":"<SHA-256 of exact reviewed bytes>"}}`; include every ordinary file except the three metadata files.
- Optional `approval.json`: `{"schema":1,"seal_sha256":"<SHA-256 of exact seal.json bytes>"}`; record only after genuine review.
- Optional `sent.json`: a workflow-owned marker to leave already-submitted bundles alone.

Only sealed, unsent directories are verified. An intact seal is an integrity check, not authorization to send; a local adversary able to rewrite the original seal and approval can also rewrite the hashes. The package does not design or replace your approval process. Symlinked bundle roots are not processed; symlinks within reviewed bundles fail the check.

Run `python test_review_guard.py` for synthetic CLI fixtures.
