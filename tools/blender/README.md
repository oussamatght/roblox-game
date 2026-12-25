# Blender levels

Blender 4.5 LTS builds the levels from Python, headless. Nothing is modelled by hand, so every level can be rebuilt.

| File | Job |
|---|---|
| `meshlib.py` | small mesh builder: boxes with soft edges, tubes, panels with holes, vertex colours |
| `kit_station.py`, `kit_hospital.py`, `kit_matron.py`, `kit_transmitter.py`, `kit_cantor.py` | furniture, doors, lamps, vehicles, figures. Origin on the floor (or on the wall), 1 unit = 1 stud |
| `levels/<name>.py` | ROOMS, DOORS, WINDOWS, RAMPS, props, LIGHTS, MARKS of one level |
| `build_level.py` | rooms + props, bakes soft shadows into the vertex colours, writes glb, fbx, blend, raw.pkl |
| `pack_level.py` | raw.pkl -> `src/ServerStorage/Levels/<Name>/*.luau` |
| `render_level.py` | pictures for a quick look |

## Build one level (from the project folder)
```
blender -b --factory-startup -P tools/blender/build_level.py -- Hospital <out>     # one to two minutes, --fast for a draft
python tools/blender/pack_level.py <out>/raw.pkl                                   # needs: pip install zstandard
stylua src/ServerStorage/Levels
```
Then copy `<Name>.glb`, `<Name>_kit.fbx` and `<Name>.blend` to `assets_src/levels`. If only LIGHTS or MARKS changed, the
second step is enough. Before a commit: `python tools/blender/clean_paths.py assets_src/levels/*` takes local folder names out.

## Rules
- Blender (x, y, z) becomes Roblox (x, z, -y).
- Doors narrower than 6 studs stand on whole numbers along their wall. In between, pathfinding sees the door as closed.
- Collision comes from simple boxes (`solid`), never from the meshes.
- Roblox material names are the Blender material names. Roblox's Fabric is a dark tartan: use SmoothPlastic for linen.

- Rooms under the open sky are listed in `OPEN`: they get no floor, walls or ceiling of their own.

## How it gets into Roblox
`ServerStorage/ModelFactory/LevelMesh` turns the packed data into real MeshParts when the server starts (EditableMesh), so nothing
has to be uploaded. The published game needs "Allow Mesh / Image APIs" for that. The fbx and glb files are ready for a normal
upload, if the owner prefers it.
