# Blender-to-Unreal material transfer gate

Register this scoped guidance alongside existing hooks. It applies to every transfer/reimport from Blender into a game, not unrelated tasks. Geometry alone, matching material names, aggregate palette comparisons or editor thumbnails cannot establish a pass. In particular UE may display default gray at runtime when a material is missing **Used with Skeletal Mesh** even though the import and palette checks succeeded.

## Required workflow

1. Inspect the original .blend and inventory every named mesh slot, texture/map input, UVs, constant linear color and procedural source shader. For unsupported procedural shader graphs, bake actual source graph channels at sufficient quality; preserve the original .blend.
2. Export with material slots and UVs intact. Import/bind the real textures and colors for each slot. Record the identical portable source file and the imported source file, SHA256s and color spaces; pack channels only where each channel is preserved and can be audited. Do not silently substitute approximate textures or flat colors.
3. Inspect material usage and shader compilation for the **actual** mesh type; for skeletal mesh enable required usage on the material itself, not just its instance. Static meshes require a usable static mesh shader permutation. Inspect each actual runtime component's ordered slots and texture bindings.
4. In the real gameplay map at the intended spawn or placement, take an actual runtime frame and collect the log of that test session. Compare to an independently captured Blender viewport frame under comparable lighting: no gray/default surfaces, missing maps, changed color, loss of roughness, metallic or normal details, or simplified look. Aim for original fidelity; no approximate pass. Do not run repeated tests without authorization.
5. Produce an evidence report (schema 1, field descriptions below) and run:
   
       python material_transfer_guard.py --evidence transfer-report.json

   FAIL blocks a claim of completion. PASS checks evidence consistency, file identities and log warnings; it does not independently inspect the engine, infer visual equivalence, or certify a screenshot's authenticity. Review must actually occur. If any capture/inspection is impossible, report the blocker.

## Evidence report fields

Paths may be relative to the report. File references are objects with `path` and lowercase SHA256 `sha256`. For Blender packed textures, `exported` is the original unpacked map (or a baked output); `imported` is the map file sourced by UE before platform compression. Paths to source and imported data may be identical when UE imports the same file. This is not a substitute for inspecting native UE texture bindings. Record each channel separately, including source-packed channels when used. Do not invent observations. The validator deliberately rejects default-material/missing-usage/compile warnings anywhere in the scoped test-session log; provide the full relevant session rather than cherry-picked log excerpts.

- `schema: 1`; `runtime: {actual_game_map: true, map: "/Game/...", placement: "...", log: FileRef}`.
- `assets`: nonempty list. Each: `destination_asset` (unique UE path), `mesh_kind` (static/skeletal), `source_blend`, `source_frame`, `game_frame` (FileRef; independent PNG/JPEG/WebP captures), `visual_review` (`status: "match"`, flags `comparable_lighting`, `colors`, `surface_detail`, `roughness_metallic`, `normal_response`, `no_default` true and meaningful `observations`), `source_slots`, `runtime_slots`.
- Source slots have exact ordered `name`, `procedural` boolean, optional `constant_linear_rgba` in [0,1], `maps` list, and `bake_method` for procedural materials. For a textured slot, every used PBR channel must be inventoried. Channels supported: base_color, roughness, metallic, normal, opacity, emissive, ao. Source maps: `channel`, `exported` FileRef, `color_space` sRGB/linear.
- Runtime slots use same ordered `name`, `material_path`, `binding_observed_on_component: true`, `shader_ready: true`, `fallback: false`, `used_with_skeletal_mesh: true` for skeletal or `static_mesh_permutation_ready: true` for static, corresponding `constant_linear_rgba` when source uses a constant, and `maps`. Each runtime map has `channel`, `imported` FileRef, `color_space`, `texture_asset` UE path, `bound_on_runtime_material: true`.
- Do not put reports (private source paths, screenshots, logs or assets) in this public hook repository.

## Install and use

Copy the script to a local trusted hooks directory; Python 3.9+ required. Append entries to existing settings, without overwriting other hooks. Substitute the installed absolute path, not a developer's machine path. For Codex global/project `.codex/hooks.json` and Claude Code `.claude/settings.json`:

    {"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"python /path/material_transfer_guard.py --client codex"}]}],"UserPromptSubmit":[{"hooks":[{"type":"command","command":"python /path/material_transfer_guard.py --client codex"}]}]}}

For Claude substitute `--client claude`. For Cursor `.cursor/hooks.json` use:

    {"version":1,"hooks":{"sessionStart":[{"command":"python /path/material_transfer_guard.py --client cursor"}],"beforeSubmitPrompt":[{"command":"python /path/material_transfer_guard.py --client cursor"}]}}

Quote paths with spaces. Hooks inject conditional workflow guidance, never block unrelated turns or silently mutate game files. Explicit CLI evidence gate returns nonzero on failure; it is not a global stop-hook that could loop on unrelated tasks. Reload/restart existing agent sessions and trust/approve hooks in each host if required.

Official integration references: [Codex hooks](https://developers.openai.com/codex/hooks/), [Cursor hooks](https://cursor.com/docs/agent/hooks), [Claude Code hooks](https://code.claude.com/docs/en/hooks), [Unreal material properties](https://dev.epicgames.com/documentation/en-us/unreal-engine/unreal-engine-material-properties).

Run offline regression tests: `python -m unittest -v test_material_transfer_guard.py`. Fixtures are synthetic and prove validator behavior, not a real game import.
