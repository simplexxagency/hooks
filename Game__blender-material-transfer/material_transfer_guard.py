#!/usr/bin/env python3
"""Validate evidence for Blender -> Unreal material transfer; lifecycle guidance."""
import argparse
import hashlib
import json
import pathlib
import re
import sys

GUIDANCE = (
    "BLENDER MATERIAL TRANSFER GATE: Whenever importing, reimporting or migrating any "
    "Blender asset into a game, including static/skeletal meshes, preserve original "
    "colors, textures, material slots, UVs, shader maps and appearance. Inventory "
    "each source slot and source PBR inputs; reconcile destination slots and maps "
    "one-by-one. Bake unsupported procedural networks without changing the source. "
    "For Unreal verify material usage/permutation for actual mesh type, and inspect actual "
    "runtime mesh-component bindings, not just asset names or editor thumbnails. "
    "Run a single check in the real game map at the intended spawn/placement; inspect "
    "the runtime log for default-material fallback, missing usage, compile errors; "
    "compare source viewport and real game screenshots under comparable lighting "
    "(color, surface detail, metallic/roughness and normal response). Do not approve "
    "gray/default, missing, recolored, simplified or approximate materials. Record "
    "the observed evidence and run material_transfer_guard.py --evidence REPORT.json; "
    "PASS alone does not replace honest visual QA. If runtime or source cannot be "
    "inspected, report an explicit blocker, not completion. Applies only to asset transfers."
)
TRIGGER = re.compile(r"blender|\.blend\b|fbx|gltf|glb|unreal|spacetaxi|import|reimport|"
                     r"імпорт|импорт|перенос|перенес|експорт|экспорт|текстур|матеріал|материал", re.I)
FALLBACK = re.compile(r"default material|defaultmaterial|worldgridmaterial|missing usage|"
                      r"failed to compile|shader.*(?:fail|error)|not (?:marked|used).*skeletal|"
                      r"missing.*texture|fallback material", re.I)
CHANNELS = {"base_color", "roughness", "metallic", "normal", "opacity", "emissive", "ao"}

def validate(report, directory):
    errors = []
    def check(ok, message):
        if not ok:
            errors.append(message)
    def real_file(entry, label, image=False):
        if not isinstance(entry, dict):
            errors.append(label + ": missing file evidence")
            return None
        p = directory / str(entry.get("path", ""))
        try:
            if not p.is_file() or p.stat().st_size == 0:
                raise OSError("empty or missing file")
            h = hashlib.sha256()
            with p.open("rb") as f:
                sig = f.read(16)
                h.update(sig)
                for block in iter(lambda: f.read(1024 * 1024), b""):
                    h.update(block)
            check(h.hexdigest() == entry.get("sha256", "").lower(), label + ": SHA256 mismatch")
            if image:
                check(sig.startswith(b"\x89PNG\r\n\x1a\n") or sig.startswith(b"\xff\xd8\xff") or
                      (sig.startswith(b"RIFF") and sig[8:12] == b"WEBP"),
                      label + ": not a PNG/JPEG/WebP screenshot")
            return p
        except (OSError, ValueError, AttributeError) as exc:
            errors.append(label + ": " + str(exc))
            return None

    check(report.get("schema") == 1, "Unsupported schema")
    assets = report.get("assets", [])
    check(isinstance(assets, list) and bool(assets), "No assets inventoried")
    runtime = report.get("runtime", {})
    check(runtime.get("actual_game_map") is True, "Actual game map not checked")
    check(isinstance(runtime.get("map"), str) and runtime["map"].startswith("/Game/"), "Missing actual map path")
    check(bool(str(runtime.get("placement", "")).strip()), "Missing runtime placement")
    log = real_file(runtime.get("log"), "Runtime session log")
    if log:
        try:
            logtext = log.read_text(encoding="utf-8-sig", errors="replace")
            check(bool(logtext.strip()), "Empty runtime log")
            for line in logtext.splitlines():
                if FALLBACK.search(line):
                    errors.append("Runtime log fallback/compile warning: " + line.strip()[:300])
        except OSError as exc:
            errors.append("Cannot read runtime log: " + str(exc))
    if not isinstance(assets, list):
        return errors
    meshes = set()
    for asset in assets:
        mesh = asset.get("destination_asset", "")
        label = str(mesh or "Unnamed asset")
        check(isinstance(mesh, str) and mesh.startswith("/Game/") and mesh not in meshes,
              label + ": missing or duplicate destination path")
        meshes.add(mesh)
        kind = asset.get("mesh_kind")
        check(kind in ("static", "skeletal"), label + ": unsupported mesh kind")
        source_file = real_file(asset.get("source_blend"), label + " source Blender")
        if source_file:
            check(source_file.suffix.lower() == ".blend", label + ": source must be .blend")
        src = real_file(asset.get("source_frame"), label + " source viewport", True)
        dst = real_file(asset.get("game_frame"), label + " actual game frame", True)
        if src and dst:
            check(src.resolve() != dst.resolve() and
                  asset["source_frame"]["sha256"].lower() != asset["game_frame"]["sha256"].lower(),
                  label + ": source and game frames must be independently captured")
        review = asset.get("visual_review", {})
        check(review.get("status") == "match" and review.get("comparable_lighting") is True and
              all(review.get(k) is True for k in ("colors", "surface_detail", "roughness_metallic",
                                                 "normal_response", "no_default")) and
              len(str(review.get("observations", "")).strip()) >= 15,
              label + ": missing or failed direct visual comparison")
        slots = asset.get("source_slots", [])
        actual = asset.get("runtime_slots", [])
        check(isinstance(slots, list) and bool(slots) and isinstance(actual, list),
              label + ": missing source/runtime slots")
        if not isinstance(slots, list) or not isinstance(actual, list):
            continue
        names = [s.get("name") for s in slots]
        target = [s.get("name") for s in actual]
        check(all(isinstance(n, str) and n for n in names) and len(set(names)) == len(names),
              label + ": source slot names invalid or duplicate")
        check(names == target, label + ": runtime slot names/order do not exactly match source")
        for s, d in zip(slots, actual):
            name = label + ":" + str(s.get("name"))
            mat = d.get("material_path", "")
            check(isinstance(mat, str) and mat.startswith("/Game/") and not FALLBACK.search(mat),
                  name + ": missing/default runtime material")
            check(d.get("binding_observed_on_component") is True and d.get("shader_ready") is True and
                  d.get("fallback") is False, name + ": runtime binding / shader / fallback not verified")
            if kind == "skeletal":
                check(d.get("used_with_skeletal_mesh") is True,
                      name + ": Used with Skeletal Mesh is not enabled")
            else:
                check(d.get("static_mesh_permutation_ready") is True,
                      name + ": static mesh permutation not verified")
            scol, dcol = s.get("constant_linear_rgba"), d.get("constant_linear_rgba")
            if scol is not None or dcol is not None:
                valid = (isinstance(scol, list) and isinstance(dcol, list) and
                         len(scol) == len(dcol) == 4 and
                         all(type(x) in (int, float) and 0 <= x <= 1 for x in scol + dcol))
                check(valid and all(abs(a-b) <= 1e-6 for a,b in zip(scol,dcol)),
                      name + ": source constant color differs")
            maps = s.get("maps", [])
            bound = d.get("maps", [])
            check(isinstance(maps, list) and isinstance(bound, list), name + ": missing map inventory")
            if not isinstance(maps, list) or not isinstance(bound, list):
                continue
            sch = [m.get("channel") for m in maps]
            dch = [m.get("channel") for m in bound]
            check(set(sch) <= CHANNELS and len(sch) == len(set(sch)) and sorted(sch) == sorted(dch),
                  name + ": runtime map channels differ or are invalid")
            procedural = s.get("procedural")
            check(isinstance(procedural, bool), name + ": shader type was not inventoried")
            if procedural:
                check("base_color" in sch and len(str(s.get("bake_method", "")).strip()) >= 10,
                      name + ": procedural shader needs original-network bake evidence")
            else:
                check("base_color" in sch or scol is not None, name + ": no source color evidence")
            for m in maps:
                ch = m.get("channel")
                b = next((x for x in bound if x.get("channel") == ch), {})
                a_path = real_file(m.get("exported"), name + " " + str(ch) + " source/bake")
                b_path = real_file(b.get("imported"), name + " " + str(ch) + " imported source")
                check(bool(b.get("texture_asset", "").startswith("/Game/")) and
                      b.get("bound_on_runtime_material") is True,
                      name + " " + str(ch) + ": actual texture binding not observed")
                if a_path and b_path:
                    check(m["exported"]["sha256"].lower() == b["imported"]["sha256"].lower(),
                          name + " " + str(ch) + ": exported/imported bytes differ")
                check(m.get("color_space") in ("sRGB", "linear") and
                      m.get("color_space") == b.get("color_space"),
                      name + " " + str(ch) + ": color space differs")
    return errors

def hook(client):
    try:
        data = json.load(sys.stdin)
    except (ValueError, OSError):
        print("{}")
        return
    event = data.get("hook_event_name", data.get("event", ""))
    prompt = str(data.get("prompt", ""))
    if client == "cursor":
        if event in ("sessionStart", "beforeSubmitPrompt") and (event == "sessionStart" or TRIGGER.search(prompt)):
            print(json.dumps({"continue": True, "additional_context": GUIDANCE}))
        else:
            print("{}")
    elif event in ("SessionStart", "UserPromptSubmit") and (event == "SessionStart" or TRIGGER.search(prompt)):
        print(json.dumps({"hookSpecificOutput": {"hookEventName": event, "additionalContext": GUIDANCE}}))
    else:
        print("{}")

def main():
    p = argparse.ArgumentParser()
    group = p.add_mutually_exclusive_group(required=True)
    group.add_argument("--client", choices=("codex", "cursor", "claude"))
    group.add_argument("--evidence", type=pathlib.Path)
    args = p.parse_args()
    if args.client:
        hook(args.client)
        return 0
    try:
        report = json.loads(args.evidence.read_text(encoding="utf-8-sig"))
        failures = validate(report, args.evidence.resolve().parent)
    except (OSError, ValueError, TypeError, AttributeError, KeyError) as exc:
        failures = ["Invalid evidence: " + str(exc)]
    if failures:
        print("FAIL: " + "\nFAIL: ".join(failures), file=sys.stderr)
        return 1
    print("PASS: evidence gate; visual review and engine observations recorded, not independently inferred")
    return 0

if __name__ == "__main__":
    sys.exit(main())
