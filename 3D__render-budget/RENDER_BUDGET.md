# 3D__render-budget

## Default Blender deliverable
Produce the requested editable 3D model (and requested rig/animation) in its canonical BLEND file, with a usable viewport, materials, and lighting. Save and reopen/check it. The owner reviews the result in Blender.

- Do not generate presentation/gallery images, turntables, contact sheets, image sequences, videos, or promotional media unless the owner explicitly requests that output.
- No video or frame-sequence rendering for QA. For animation, inspect poses, keyframes, deformation, intersections, loop continuity, and viewport playback instead.
- Use a minimal diagnostic still only if it answers a named visual QA question that cannot be answered adequately from viewport or geometry checks. Render only the necessary view(s), use a small resolution/sample budget first, inspect the result, and stop when the check is resolved. Re-render only for a specific unresolved defect. Do not routinely create hero/front/side/rear sets, duplicative screenshots, or unsolicited deliverables.
- A request for a 3D animation means keyframed animation inside the BLEND, not a video export. Existing gallery/publishing instructions do not authorize unrequested media; explicit owner requests for media take precedence within requested scope.
- Before initiating a render, call the render guard in Check mode with the artifact type, QA reason if appropriate, and explicit authorization only if actually given. On DENY, do not render it. Never alter a live render from a previous approved task without the owner's instruction.

The native SessionStart/UserPromptSubmit hook injects this policy. The explicit Check mode is a preflight gate for agents and scripts, not an operating-system restriction or automatic interception of arbitrary Blender calls.
