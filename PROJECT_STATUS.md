# PROJECT STATUS

State on 2026-12-25, branch `horror-transformation`. Start here, then IMPLEMENTATION_ROADMAP.md (what is next) and
TEST_REPORT.md (what was checked and how).

## In one paragraph
The open world with its 18 worlds is unchanged and complete. On top of it stands a new story campaign in the style of
classic survival horror. **Three chapters are finished and playable from the menu to the ending**: "The Last Call"
(Greywood police station), "The Night Ward" (St. Halden Hospital) and "The Transmitter" (a radio station on a mountain). Their levels were modelled in Blender and run in
Roblox as real meshes. The other worlds are not story chapters yet. The live game on Roblox is still the version of
2026-12-24: **nothing of this branch is published**.

## Works
| Area | What | Where in the code |
|---|---|---|
| Blender levels | Police station: 15 rooms on two floors, 71 kit pieces, 344 placed. Hospital: 15 rooms on two floors, 94 kit pieces, 340 placed. Transmitter: 18 rooms with a yard, a bunker and a 108 stud mast, 87 kit pieces, 386 placed. Baked soft shadows and grime | `tools/blender`, `assets_src/levels`, `ServerStorage/Levels` |
| Chapters | Goals, documents, code locks, keys, power, boss, choice, timed escape, two endings each, the next chapter follows by itself | `Config/Chapters`, `ChapterService`, `ChapterController` |
| Bosses | The Warden (shield, live floor panels), the Matron (fed by three pumps that must be closed), the Cantor (sings through one of three horns; silence the right one) | `Config/Chapters` |
| Films | Opening, boss, person and two endings per chapter, subtitles, hold to skip | `CutsceneController`, `Config/Chapters` |
| Main menu | Cinematic background, New Game, Continue, Load Game, Join a Friend, Settings, Extras | `MainMenuController`, `Screens` |
| Five save slots | See "How saving works" | `SaveService`, `DataService.switch`, `Logic/SaveSlots` |
| Join a friend's story | See "How friends join" | `StoryLinkService`, `ChapterService` |
| Difficulty | Assisted, Normal, Hardcore, chosen per save | `Config/SaveSlots` |
| Camera | First person, and third person over the shoulder (key U, or Settings) | `CameraController`, `Config/ThirdPerson` |
| Dodge | Crouch while running, key L or a phone button: a 10 stud step, blows of the infected miss for 0.4 s, then 1.4 s wait | `Config/Dodge`, `StanceService`, `StanceController` |
| Graphics | Low, Medium, High, Ultra | `GraphicsController`, `Config/Graphics` |
| Test tools | TEST button (F8) with chapter buttons, admin command `chapter` | `TestPanel`, `AdminService` |

## How saving works
- Five independent saves per player. Slot 1 is the progress everybody already had.
- New Game always asks for a slot. A used slot needs a second confirmation; nothing is replaced silently.
- Deleting needs two confirmations. Each card shows chapter, playing time and difficulty.
- Only the server writes. A save that is open in one server is locked for others, as before.
- In a chapter progress is kept with each story step; the tape recorder in the safe room saves, heals and becomes the place
  where you come back after dying.

## How friends join
- Menu > Join a Friend shows friends who are in a story. In the same server you join at once, otherwise you are sent there.
- The story belongs to the host. Only the host's save moves on and only the host decides at the end.
- A friend's own five saves are never touched. Friends get their own reward, and rooms, doors and papers are shared.
- If the host leaves, the story ends for everybody and its last step is kept in the host's save.

## Not done
- The story covers worlds 1 and 5. The other 16 worlds have no story chapter. Chapter 4 "The 3:17 Train" is announced at the end
  of chapter 3, but not built.
- The user's text speaks of 40 worlds; the project has 18. None was removed.
- Music is licensed library music that Roblox offers in games, not composed for us. Spoken lines of the chapters are subtitles
  with Roblox's own speech where available.
- A trailer was not made. There is no separate vault move; low things are jumped.
- See docs/KNOWN_ISSUES.md (H0-H9) for faults and docs/MANUAL_STEPS.md for what only the owner can do.
