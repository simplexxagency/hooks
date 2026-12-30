import copy
import hashlib
import io
import json
import pathlib
import tempfile
import unittest
from contextlib import redirect_stdout
from unittest.mock import patch
from material_transfer_guard import validate, hook

class GateTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = pathlib.Path(self.tmp.name)
        def evidence(name, content):
            (self.root / name).write_bytes(content)
            return {"path": name, "sha256": hashlib.sha256(content).hexdigest()}
        self.evidence = evidence
        source = evidence("crab.blend", b"synthetic blender input")
        original = evidence("base.png", b"synthetic source map")
        imported = evidence("imported.png", b"synthetic source map")
        screenshot1 = evidence("source.png", b"\x89PNG\r\n\x1a\nsynthetic source frame")
        screenshot2 = evidence("game.png", b"\x89PNG\r\n\x1a\nsynthetic game frame")
        log = evidence("runtime.log", b"PIE started at target map; mesh component inspected.")
        self.report = {"schema":1, "runtime":{"actual_game_map":True, "map":"/Game/Maps/Station",
            "placement":"Hydroponics test start", "log":log}, "assets":[{
            "destination_asset":"/Game/Crab/SK_Crab", "mesh_kind":"skeletal", "source_blend":source,
            "source_frame":screenshot1, "game_frame":screenshot2,
            "visual_review":{"status":"match","comparable_lighting":True,"colors":True,
                "surface_detail":True,"roughness_metallic":True,"normal_response":True,
                "no_default":True,"observations":"Copper paint and scratches match source."},
            "source_slots":[{"name":"Copper","procedural":False,
                "constant_linear_rgba":[0.2,0.1,0.05,1],
                "maps":[{"channel":"base_color","exported":original,"color_space":"sRGB"}]}],
            "runtime_slots":[{"name":"Copper","material_path":"/Game/Crab/M_Copper",
                "binding_observed_on_component":True,"shader_ready":True,"fallback":False,
                "used_with_skeletal_mesh":True,"constant_linear_rgba":[0.2,0.1,0.05,1],
                "maps":[{"channel":"base_color","imported":imported,"color_space":"sRGB",
                    "texture_asset":"/Game/Crab/T_Copper","bound_on_runtime_material":True}]}]}]}
    def check_failure(self, text):
        self.assertTrue(any(text.lower() in x.lower() for x in validate(self.report,self.root)))
    def test_good_fixture(self):
        self.assertEqual(validate(self.report,self.root),[])
    def test_usage_flag(self):
        self.report["assets"][0]["runtime_slots"][0]["used_with_skeletal_mesh"]=False
        self.check_failure("Used with Skeletal Mesh")
    def test_actual_fallback_log(self):
        self.report["runtime"]["log"]=self.evidence("runtime.log", b"Material /Game/Crab/M_Copper missing usage flag SkeletalMesh! Default Material will be used in game")
        self.check_failure("fallback/compile warning")
    def test_default_binding(self):
        self.report["assets"][0]["runtime_slots"][0]["material_path"]="/Game/DefaultMaterial"
        self.check_failure("default runtime material")
    def test_renamed_slot(self):
        self.report["assets"][0]["runtime_slots"][0]["name"]="Copper2"
        self.check_failure("slot names/order")
    def test_color_difference(self):
        self.report["assets"][0]["runtime_slots"][0]["constant_linear_rgba"][0]=0.7
        self.check_failure("constant color differs")
    def test_missing_map(self):
        self.report["assets"][0]["runtime_slots"][0]["maps"]=[]
        self.check_failure("map channels differ")
    def test_wrong_bytes(self):
        self.report["assets"][0]["runtime_slots"][0]["maps"][0]["imported"]=self.evidence("imported.png",b"gray placeholder")
        self.check_failure("exported/imported bytes differ")
    def test_missing_comparison(self):
        self.report["assets"][0]["visual_review"]["status"]="approximate"
        self.check_failure("visual comparison")
    def test_wrong_map(self):
        self.report["runtime"]["actual_game_map"]=False
        self.check_failure("Actual game map")
    def test_procedural_without_bake(self):
        self.report["assets"][0]["source_slots"][0]["procedural"]=True
        self.check_failure("bake evidence")
    def test_static_permutation(self):
        self.report["assets"][0]["mesh_kind"]="static"
        self.check_failure("static mesh permutation")
    def test_missing_texture_binding(self):
        self.report["assets"][0]["runtime_slots"][0]["maps"][0]["bound_on_runtime_material"]=False
        self.check_failure("texture binding")
    def test_tampered_capture(self):
        (self.root/"game.png").write_bytes(b"fake")
        self.check_failure("SHA256 mismatch")
    def test_hooks_scoped(self):
        for client,event in (("codex","UserPromptSubmit"),("claude","UserPromptSubmit"),("cursor","beforeSubmitPrompt")):
            for prompt,expected in (("Import Blender model",True),("Translate this email",False)):
                with patch("sys.stdin",io.StringIO(json.dumps({"hook_event_name":event,"prompt":prompt}))), redirect_stdout(io.StringIO()) as out:
                    hook(client)
                    self.assertEqual("BLENDER MATERIAL TRANSFER GATE" in out.getvalue(),expected)
if __name__=="__main__":
    unittest.main()
