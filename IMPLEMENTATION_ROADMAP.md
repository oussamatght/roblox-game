# IMPLEMENTATION ROADMAP (survival horror campaign)

| Phase | Scope | Status |
|---|---|---|
| H0 | Backup branch `backup/original-18-worlds`, tag `baseline-2026-12-25`, work branch | done |
| H1 | Blender pipeline, Greywood police station | done |
| H2 | Chapter 1 "The Last Call" from start to end | done |
| H3 | Five save slots, three difficulties | done |
| H4 | Main menu | done |
| H5 | Join a friend's story | done in one server; between two live servers not testable before publishing |
| H6 | Third person, gun held by the body, graphics presets, softer and fairer infected | done |
| H7 | These documents | done |
| H8 | Chapter 2 "The Night Ward" | done |
| H9 | Chapter 3 "The Transmitter" | done |
| H10 | Chapter 4 "The 3:17 Train" (tunnels under Greywood) | next |
| H11 | One chapter per remaining world, finale | open |

## Exact next steps
1. The owner plays chapters 1 to 3 (docs/PLAYTEST.md, section H) and says what feels wrong.
2. The owner approves publishing. Before that: "Allow Mesh / Image APIs" must be on (docs/MANUAL_STEPS.md), or the levels
   appear as plain boxes.
3. After publishing: check real saves, joining across servers, a phone, a gamepad and four to six players.
4. Chapter 4: `tools/blender/levels/<name>.py`, `Config/Chapters/<Name>.luau`, texts in three languages, `next` in
   Transmitter.luau. Jonas is either with the group (plug pulled) or still in the studio (truth told). How to make a level: tools/blender/README.md.

## How a chapter is made
1. Layout, props, lights and marks in `tools/blender/levels/<name>.py`; new furniture in a `kit_<name>.py`.
2. Build, pack, copy the files (tools/blender/README.md).
3. One module in `Config/Chapters` with goals, things to use, papers, loot, infected, doors, boss, escape, films, look.
4. Texts `ch.<Name>.*` in `Localization/More/en|ar|fr.luau`.
5. The tests of Chapter80, Hospital83 and Transmitter84 check every chapter in the list by themselves. Then play it.
