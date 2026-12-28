import json, pathlib, urllib.request, struct
root = pathlib.Path("assets/third_party/luizmelo")
base = "https://raw.githubusercontent.com/LiquidGalaxyLAB/lg-rpg/36890b753fe454eccb7d0b2e1c66faa8bc7ed665/lg_rpg_server/public/assets/"
names = ("bat","flying_eye","goblin","mimic","mushroom","rat","skeleton","slime")
def fetch(path):
    with urllib.request.urlopen(base+path, timeout=30) as response:
        return response.read()
data = json.loads(fetch("enemies/enemies.json"))
data["enemies"] = {k:v for k,v in data["enemies"].items() if k in names}
root.mkdir(parents=True, exist_ok=True)
for name, spec in data["enemies"].items():
    for clip in list(spec["animations"].values()) + list(spec.get("projectiles",{}).values()):
        path = clip["path"]
        target = root / path
        if not target.exists():
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(fetch(path))
        raw = target.read_bytes()
        assert raw[:8] == b"\\x89PNG\\r\\n\\x1a\\n".decode("unicode_escape").encode("latin1"), path
        width,height = struct.unpack(">II", raw[16:24])
        frame = clip.get("frame",spec["frame"])
        assert width >= frame["width"] and height >= frame["height"], path
(root/"manifest.json").write_text(json.dumps(data,indent=2)+"\n")
print("Imported",len(names),"CC0 monster families")
