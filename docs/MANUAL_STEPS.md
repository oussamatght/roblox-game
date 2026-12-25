# MANUAL STEPS (things only a human can do)

1. Install the Rojo Studio plugin; run `rojo serve default.project.json`; click Connect in Studio. (Without this Studio keeps a stale place file.)
2. Studio -> Workspace: enable `PlayerScriptsUseInputActionSystem` if migrating to InputActions.
3. Publish the place, enable Studio API Services + DataStore access to test persistence.
4. To use real meshes: upload to Roblox, then put the IDs in `Config/Assets.luau` / weapon+vehicle `meshId` fields.
5. Mark the project folder "Always keep on this device" in OneDrive.

## Upload the original sounds (E15b)
1. Optional: `python tools/sfx/gen_sfx.py` regenerates the 62 WAV files in `assets/audio/<group>/` (same files every time).
2. Studio → **Asset Manager** → **Bulk Import** (or Creator Hub → Development Items → Audio) and upload the WAVs.
   They are original (synthesized by our script), so no licence is needed. Uploading publishes them to your account.
3. Copy each id as `"rbxassetid://<id>"` into `src/ReplicatedStorage/Shared/Config/Audio.luau`: every slot has a
   comment naming its file (e.g. `pistol = "", -- weapons/fire_pistol.wav`). Weapons and zombies are filled by category.
4. Play: the F7 overlay (Studio) shows how many slots are still PLACEHOLDER.

### Voices and the faster way to fill the ids
- `python tools/voice/gen_voices.py` renders the 170 spoken lines per language (en, fr) with the Windows voices and
  packs them into `assets/audio/voice/en_1..3.wav` and `fr_1..3.wav` (about 5.5 minutes each). It also rewrites
  `Config/Voices.luau` (keeping ids already filled in).
- Upload the 61 sound files (not `weapons/melee_hit.wav`, which has no slot) and the 6 voice sheets. Total: 67 audio
  uploads. Roblox limits audio uploads per month, which is why the voices are 6 sheets and not 340 files.
- Put the ids in `assets/audio/ids.json`, e.g. `{ "weapons/fire_pistol.wav": "rbxassetid://123", "voice/en_1.wav":
  "rbxassetid://456" }`, then run `python tools/audio/apply_ids.py`: it fills every slot in Config/Audio and the
  sheet ids in Config/Voices, and lists any file it could not place.
- Claude can do the upload itself through the Studio Assistant (Open Cloud) once the folder
  `C:\Users\LENOVO\OneDrive\Bureau\Zombie\assets\audio` is shared under Assistant Settings → MCP Permissions →
  Local file access, and asset read/write is allowed (that permission page needs the place to be published).

## Upload the two new voice sheets (E16)
- `assets/audio/voice/en_4.wav` and `fr_4.wav` hold the 26 new story lines (world arrivals, boss reveals). Upload just
  these two (Asset Manager → Bulk Import, as before). Sheets 1–3 did not change and must NOT be uploaded again.
- Add their ids to `assets/audio/ids.json` (`"voice/en_4.wav": "rbxassetid://…"`, `"voice/fr_4.wav": …`) and run
  `python tools/audio/apply_ids.py`. Until then those lines play as subtitles only.
- To voice future new lines the same way: `python tools/voice/gen_voices.py --append` (never the plain command once
  sheets are uploaded: it re-packs every sheet and shifts the offsets of the uploaded ones).
## Let the joints work in the published game (E57)
- Creator Dashboard → your experience → Settings → Security: switch on "Allow Mesh / Image APIs" (the account must be
  ID-verified). Without it the game still runs, but arms and legs do not bend.
- Optional: in Studio's Assistant permissions allow "Publish & manage assets" (asset:write). Then the meshes can be
  uploaded with their bones and the setting above is not needed.

## Story chapters (H1-H9)
1. Creator Dashboard > the experience > Settings > Security: **Allow Mesh / Image APIs**. Without it the police station, the
   hospital and the transmitter are plain boxes in the published game.
2. Say yes to publishing. This branch was not published.
3. Optional, for normal uploaded meshes: Studio > Assistant settings > MCP Permissions > Local file access, add `assets_src/levels`.
4. After publishing, try with a friend: Join a Friend from another server, leaving as the host, all five saves.
