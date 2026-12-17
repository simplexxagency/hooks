"""Read-only structural seam measuring in Blender. Run as documented in README.md."""
from pathlib import Path
import json
import math
import sys
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

EPS = 1e-6

def tree_for(obj, deps):
    ev = obj.evaluated_get(deps)
    mesh = ev.to_mesh()
    try:
        mesh.calc_loop_triangles()
        return BVHTree.FromPolygons([ev.matrix_world @ v.co for v in mesh.vertices],
                                   [tuple(t.vertices) for t in mesh.loop_triangles], all_triangles=True)
    finally:
        ev.to_mesh_clear()

def intervals(tree, origin, direction, distance):
    hits, travelled = [], 0.0
    for _ in range(64):
        _, _, idx, d = tree.ray_cast(origin + direction * travelled, direction, distance - travelled)
        if idx is None:
            break
        if not hits or travelled + d - hits[-1] > EPS:
            hits.append(travelled + d)
        travelled += d + EPS
        if travelled >= distance:
            break
    if len(hits) % 2:
        raise ValueError("Ray starts/ends inside material or intersects a non-closed/coplanar face")
    return zip(hits[::2], hits[1::2])

def finite_vector(v):
    if not isinstance(v, list) or len(v) != 3 or not all(isinstance(x, (int,float)) and math.isfinite(x) for x in v):
        raise ValueError("Probe coordinates/direction require exactly three finite numbers")
    return Vector(v)

def check_probe(probe, a, b, tol, max_overlap):
    origin = finite_vector(probe["origin_m"])
    axis = finite_vector(probe["direction"])
    span = float(probe["span_m"])
    if axis.length < EPS or not math.isfinite(span) or not 0.01 <= span <= 10:
        raise ValueError("Invalid probe direction or span_m (expected 0.01..10)")
    axis.normalize()
    aa, bb = list(intervals(a, origin, axis, span)), list(intervals(b, origin, axis, span))
    if not aa or not bb:
        return {"status":"FAIL","reason":"Probe does not cross both named solid members"}
    # Pick the pair nearest the intended contact along this local cross-section.
    pairs = [(max(A[0], B[0]) - min(A[1], B[1]), (A[0], A[1]), (B[0], B[1])) for A in aa for B in bb]
    signed, A, B = min(pairs, key=lambda x: abs(x[0]))
    return {"status": "PASS" if -max_overlap-EPS <= signed <= tol+EPS else "FAIL",
            "gap_mm": round(max(signed, 0)*1000, 4), "overlap_mm": round(max(-signed, 0)*1000, 4),
            "a_interval_m": A, "b_interval_m": B}

def run(data):
    if data.get("schema") != 1 or not isinstance(data.get("joints"), list) or not data["joints"]:
        raise ValueError("Provide version-1 manifest with named structural joints")
    source = Path(bpy.data.filepath).resolve()
    if not bpy.data.filepath:
        raise ValueError("Open the exact saved Blender model before checking")
    if abs(bpy.context.scene.unit_settings.scale_length - 1.0) > EPS:
        raise ValueError("This checker expects 1 Blender unit = 1 metre")
    deps = bpy.context.evaluated_depsgraph_get()
    cache, result, seen = {}, [], set()
    def get(name):
        if name not in cache:
            obj = bpy.context.scene.objects.get(name)
            if not obj or obj.type != "MESH":
                raise ValueError(f"Missing named mesh in active scene: {name}")
            cache[name] = tree_for(obj, deps)
        return cache[name]
    for j in data["joints"]:
        key = str(j["id"]).strip()
        if not key or key in seen or j["a"] == j["b"]:
            raise ValueError("Joint IDs must be unique and members must be distinct")
        seen.add(key)
        tol, ov = float(j.get("gap_tolerance_mm", 0.5)), float(j.get("max_overlap_mm", 2))
        if not 0 <= tol <= 3 or not 0 <= ov <= 50:
            raise ValueError(f"{key}: invalid tolerance/overlap limits")
        probes = j["probes"]
        if len(probes) < 3 or len({tuple(p["origin_m"]) for p in probes}) != len(probes):
            raise ValueError(f"{key}: provide at least 3 distinct cross-section probes")
        a, b = get(j["a"]), get(j["b"])
        checked = []
        for p in probes:
            try:
                checked.append(check_probe(p,a,b,tol/1000,ov/1000))
            except ValueError as exc:
                checked.append({"status":"FAIL","reason":str(exc)})
        result.append({"id":key, "a": j["a"], "b": j["b"], "probes":checked,
                       "status":"PASS" if all(p["status"] == "PASS" for p in checked) else "FAIL"})
    return {"schema":1, "asset":str(source), "asset_mtime_ns":source.stat().st_mtime_ns,
            "status":"PASS" if all(j["status"] == "PASS" for j in result) else "FAIL", "joints":result}

if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    if len(args) != 2:
        raise SystemExit("Usage: blender -b MODEL --python-exit-code 2 --python blender_joint_probe.py -- manifest.json evidence.json")
    data = json.loads(Path(args[0]).read_text(encoding="utf-8-sig"))
    out = run(data)
    Path(args[1]).write_text(json.dumps(out,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
    print("STRUCTURAL SEAM QA:", out["status"], len(out["joints"]), "joints", flush=True)
    if out["status"] != "PASS":
        raise SystemExit(1)
