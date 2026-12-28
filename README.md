# MoveAnything+ (MoveAnythingPlus)

Move, scale, hide, re-anchor, reparent and mirror **any** frame in World of Warcraft **1.12** (vanilla / Turtle WoW and other 1.12 servers).

MoveAnything+ is a major upgrade of the classic *MoveAnything!* (Skrag, mod by Jason, vJ-11000.2). Your existing layout carries over: the addon folder, saved variables and slash commands are unchanged.

![Interface](https://img.shields.io/badge/interface-11200-blue) ![Version](https://img.shields.io/badge/version-2.1.3-brightgreen)

---

## Features

### Frame finder
- **`/move pick`** (or the *Find frame* button / key binding) puts the UI into pick mode. Every named frame under the cursor is outlined, and a panel next to the cursor shows its name, type, parent, strata, size and position.
- **Mouse wheel** cycles through the whole *frame stack* under the cursor, top-most first, so you can reach frames hidden behind others.
- **Shift + wheel** walks up to the frame's parent, and back down again.
- **Blizzard frames are picked whole**, with their border, texts and bars. Hold **Alt** to pick a single part instead.
- **Click** to start moving it. **Ctrl-click** hides it. **Shift-click** only adds it to the list. **Right-click / Esc** cancels.
- **Search box** in the options window. It filters the list as you type. Press **Enter** to search *every* frame in the game, including other addons' frames that aren't in the list yet.
- Hovering a list row **outlines that frame on screen**. Clicking the row flashes it so you can find it. Frames that aren't loaded yet are greyed out.
- **`/move find <text>`** lists matching global frames in chat, and **`/move locate <frame>`** flashes one.

### Grid and snapping
- A **screen-centered grid** (`/move grid [size]`). Red center lines mark the symmetry axes, and blue lines mark the screen thirds. It can show up automatically whenever a mover is open.
- **Live snapping while dragging** to:
  - the grid,
  - the screen edges and center lines,
  - the edges and centers of other frames you've moved.
- Gold **alignment guides** show what a frame snapped to. Hold **Alt** while dragging to place it freely.
- **To grid** aligns the selected frame to the nearest grid lines. Middle-clicking a nudge arrow moves it one grid step.

### Symmetry
- **Mirrored pairs**: link two frames (e.g. Player and Target) so one always sits at the mirrored position of the other, left/right (**H**), top/bottom (**V**) or through the screen center (**HV**). Moving either one moves both, live.
- **Flip H / Flip V** jumps a frame to its mirrored spot on the other side of the screen.
- **Center**, **center horizontally** and **center vertically** buttons.

### Anchor switching
- Choose **which point of the frame** is pinned (any of the 9 points), and **which point of the target** it's pinned to. The frame stays exactly where it is; only the anchor changes. Frames that change size (buffs, quest tracker, bags) then grow in the direction you want.
- **Anchor to another frame** (*Rel. to → Pick*) so a frame follows it around, for example a cast bar that sticks to your unit frame.
- **Auto anchor** pins a frame to the nearest screen corner, edge or center.

### Reparenting
- Give a frame a **new parent** with the frame finder, or right-click *Pick* to parent it to `UIParent`. This rescues frames whose original parent you've hidden, and makes frames inherit another frame's visibility, scale and alpha.
- The original parent is restored on **Reset**, or with the **x** button.

### More quality-of-life
- **Inspector panel**:
  - exact X/Y offsets, scale and alpha (type a value and press Enter),
  - anchor points (picked from a 3x3 grid of arrows laid out like the points on a frame), anchor target, parent and frame strata (dropdowns; the mouse wheel steps through the choices),
  - nudge arrows (1 / 10 / 50 / 250 px),
  - symmetry tools, undo, done and reset.
  - It also shows what's under the mouse.
- **Mouse wheel on a mover**:
  - wheel: nudge up/down; Alt-wheel: nudge left/right,
  - Ctrl-wheel: scale (Ctrl-Alt for fine steps),
  - Shift-wheel: alpha.
- **Per-frame alpha and strata**, saved and restored like position and scale.
- **Undo** (`/move undo`, up to 50 steps) for drags, nudges, anchor/parent/scale/alpha/strata changes and mirroring.
- **Unlock all / Lock all**: open movers for every frame you've moved and rearrange the whole layout at once. Up to 40 movers at the same time, up from 20.
- Movers show **live coordinates and scale**. Tooltips explain every control and can be turned off.
- **Modified only** filter, and a count of modified frames.
- **Reset puts frames back exactly** where they were, using their original anchors, parent, alpha and strata.
- The options window closes with **Esc** and scrolls with the mouse wheel.
- Settings for load-on-demand frames are re-applied when their addon loads. Layouts are applied once more shortly after login, in case another addon arranges its frames late.
- Optional **character-specific layouts** (`/movelist`, `/movecopy`, `/movedelete`).

### pfUI skin
If [pfUI](https://github.com/shagu/pfUI) is installed, MoveAnything+ registers a **"MoveAnything" skin** with pfUI. The options window, inspector, movers, frame finder, buttons, checkboxes, edit boxes and scrollbar are all styled with pfUI's own skinning API, so they follow your pfUI border, color and font settings. Movers and highlights use your class color. You can turn the skin off in pfUI's skin settings like any other pfUI skin.

---

## Installation

1. Download `MoveAnythingPlus-vX.Y.Z.zip` from the [Releases](https://github.com/medarrow/MoveAnythingPlus/releases) page.
2. Extract it into `World of Warcraft/Interface/AddOns/`. You should end up with `Interface/AddOns/MoveAnything/MoveAnything.toc`.
3. If you used the old MoveAnything!, replace that `MoveAnything` folder. Your layout is kept.

> The folder **must** be called `MoveAnything` (not `MoveAnythingPlus` or `MoveAnythingPlus-main`). If you download the source zip from GitHub, rename the folder.

---

## Usage

Open the options with **`/move`** (also `/ma`), with the **MoveAnything+** button in the game menu (Esc), or with a key binding.

| In the list | |
|---|---|
| **Move** checkbox | start/stop moving the frame (a blue mover appears over it) |
| **Hide** checkbox | hide the frame (other addons can't show it again) |
| **Reset** | put it back exactly as it was |
| click a row | flash the frame on screen (or select its mover) |
| right-click a row | toggle moving |
| shift-click a row | put the frame name into chat |

| On a mover | |
|---|---|
| drag | move (snaps; hold **Alt** to place freely) |
| edge handles | resize = scale |
| wheel / Alt-wheel | nudge vertically / horizontally |
| Ctrl-wheel / Shift-wheel | scale / alpha |
| middle-click | select it in the inspector |
| right-click | done |
| shift-right-click | toggle the overlay (to see what's under it) |

### Slash commands

```
/move                         toggle the options window
/move <FrameName>             start/stop moving a frame
/move pick                    frame finder
/move find <text>             list frames whose name contains <text>
/move locate <frame>          flash a frame on screen
/move unlock | lock           movers for all moved frames / stop all
/move grid [size]             toggle grid / set grid size
/move snap [grid|edges|frames]  toggle a snapping mode
/move undo                    undo the last change
/move anchor <frame> <point> [relPoint] [relTo]
/move autoanchor <frame>
/move parent <frame> <newParent|reset>
/move scale <frame> <0.1-5>   /move alpha <frame> <0-1>
/move strata <frame> <STRATA|reset>
/move mirror <frameA> <frameB> [h|v|hv]   /move unmirror <frame>
/move flip <frame> [h|v|hv]
/move hide|show|reset <frame>
/move parts                   list hidden or moved parts (border, bars...) of Blizzard frames
/move parts reset [frame]     put them back (show: only unhide)
/move coords | tooltips       toggle mover coordinates / help tooltips
/move help                    list all commands
/unmove <frame>   /movelist   /movecopy <profile>   /movedelete <profile>
```

Use `cur` as the frame name to target the frame you're currently moving, for example `/move anchor cur TOPRIGHT`.

### Key bindings
In *Key Bindings → MoveAnything+* you can bind:
- Frame finder
- Toggle options window
- Toggle grid
- Undo
- Stop moving all frames
- Move frame under cursor
- Refresh positions

---

## For addon authors

The old hooks still work:
- `frame.OnMoveAnythingHook`
- `frame.OnBeginMove`
- `frame.OnMoveAnythingPostAttach`
- `frame.OnMoveAnythingPreReset` / `frame.OnMoveAnythingPostReset`
- `frame.attachedChildren`

The old global functions (`MoveAnything_Move`, `MoveAnything_StopMoving`, `MoveAnything_ResetFrameOptions`, `MoveAnything_HideFrame`, ...) also still exist.

To ship frames in the predefined list, add them to `MAPredefinedFrames.lua`.

## Building a release package

```powershell
./package.ps1
```

This creates `dist/MoveAnythingPlus-v<version>.zip`, containing a `MoveAnything/` folder ready to extract into `Interface/AddOns`. The version is read from `MoveAnything.toc`.

## In-game tests

`tests/TestHarness_MoveAnything.lua` is a suite for the TestHarness addon (26 tests: every anchor point, scaled parents, anchoring to other frames, reparenting, scaling, mirroring, undo, reset, hiding, stretched frames, snapping). Copy it into `!TestHarness/Tests/` and list it in `!TestHarness.toc`. It only uses frames it creates. It's off by default: set `MATEST_ENABLED = true` (or `MATEST_ONLY = "part of a test name"`) in game, then `/th run MoveAnything`.

## Textures

`Textures/PointArrows.tga` holds the nine anchor point icons as one 256 x 256 atlas (a 4 x 4 grid of 64 px cells, first nine used). It is generated by `python tools/make_point_arrows.py` (plain Python, no dependencies), so edit the shapes there and rebuild.

## Credits

- **Skrag**: original MoveAnything!
- **Jason**: vJ maintenance versions; Scorpia and Xanuri: 1.10 fixes; Nargiddley and Loz (Discord): scaling fixes and the original frame finder idea.
- **medarrow**: MoveAnythingPlus.

The old readmes are in [`docs/legacy`](docs/legacy). See [CHANGELOG.md](CHANGELOG.md) for what changed.
