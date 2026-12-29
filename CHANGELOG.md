# Changelog

All notable changes to MoveAnything+ (MoveAnythingPlus).

## [Unreleased]

### Fixed
- **Error on login when pfQuest is enabled without pfUI** (`MA_Skin.lua: attempt to call field 'SkinCloseButton' (a nil value)`). pfQuest provides a partial `pfUI.api` marked `emulated`, which passed the old check. The skin is now skipped for emulated APIs and for any API missing a function it needs, before any frame is changed.
## [2.1.3] - 2026-12-27

### Fixed
- **The target frame could lose its border, name and level** when a layout had a saved position for its artwork (`TargetFrameTextureFrame`), for example from picking it by accident. When the layout was applied, the artwork could end up with a size of 0, and everything in it disappeared. The same could happen to any frame that is stretched over another one. Such frames now always get a real size.

### Changed
- `/move parts` also lists parts that were **moved**, not only hidden ones, and `/move parts reset [frame]` puts them back. The frame list and the one-time login message cover moved parts too.

## [2.1.2] - 2026-12-27

### Changed
- **Blizzard frames are picked whole.** The border, texts and bars of many stock frames are separate child frames (for example `TargetFrameTextureFrame`, which covers the whole target frame), so the frame finder could hide or move just the artwork. These parts now count as the frame they belong to, so moving, scaling, fading and hiding apply to all of it. This covers the player, target, target of target, pet and party frames and the other stock frames in the list.
- Buffs, debuffs, buttons, cast bars and everything in the frame list are still picked separately. **Hold Alt** in the frame finder (or with the *Move frame under cursor* key) to pick a single part.

### Added
- `/move parts` lists hidden parts of Blizzard frames, and `/move parts show [frame]` brings them back. The frame list marks their owner with *part hidden*.
- If your layout already hides such a part, a chat message says so once after login. Nothing is changed, in case you hid it on purpose.
- Hiding or moving a part by name still works, and now tells you which frame it belongs to.

### Fixed
- The invisible Info Panel, Tooltip and Framerate placeholders came before the real frames in the frame finder. They are now at the end of the stack, like full-screen frames.

## [2.1.1] - 2026-12-16

### Changed
- The anchor point grid shows arrows instead of the letters TL, T, TR... Eight arrows point to the corners and edges, with a ring for the center. The current point is green, the others gold.
- The icons come from one texture atlas, `Textures/PointArrows.tga`, built by `tools/make_point_arrows.py`.

## [2.1.0] - 2026-12-16

### Changed
- The buttons you clicked through values with are now dropdowns: grid size, anchor point, relative point, frame strata and mirror axis. The mouse wheel over a dropdown still steps through the values without opening it.
- **Anchor point** and **Relative point** open a 3x3 grid laid out like the points on a frame (TL T TR / L C R / BL B BR), with the current point highlighted.
- Frame strata has an *Original* entry, replacing Shift-click.
- The menu closes when you click outside it, press Esc, or close the window it belongs to. It's styled by the pfUI skin too.

## [2.0.6] - 2026-11-30

### Fixed
- **Frames jumped when their mover was turned off** if they were anchored by any point other than BOTTOMLEFT (for example `DistanceDisplayFrame`, centered with a TOP anchor). The offsets were worked out with `UIParent:GetWidth()` / `GetHeight()`, which on 1.12 report the scale-1 size (1365 x 768 on a 1920 x 1080 screen), so the position saved for TOP, CENTER, RIGHT, ... anchors was wrong. They are now measured from the frames' actual edges. Re-center or re-place frames that moved because of this.
- A frame hidden while its window was closed (its parent hidden) never came back when it was unhidden.

### Added
- `tests/TestHarness_MoveAnything.lua`: 26 in-game tests for the TestHarness addon (not part of the package).

## [2.0.5] - 2026-11-27

### Fixed
- Moving a frame that another addon stretches with two or more anchors (for example `SetAllPoints( UIParent )`) made it shrink to its stored size. `DGossipKeyFrame` went from full screen to 1365 x 768. Such frames now keep the size they are drawn at, and Reset puts back both their anchors and their stored size.
- Sizes are now measured from a frame's edges, not `GetWidth()` / `GetHeight()`. Those return the stored size even when anchors stretch the frame, so the finder, movers, snapping and the full-screen check saw the wrong size for stretched frames.

## [2.0.4] - 2026-11-27

### Fixed
- Full-screen frames such as `DGossipKeyFrame` could still be first in the frame finder's stack. Frames sized by UIParent report the same stale scale-1 size UIParent does (1365 x 768 on a 1920 x 1080 screen), so they didn't count as full-screen. The check now accepts either size.

## [2.0.3] - 2026-11-27

### Fixed
- **The grid was off-center** when the UI scale isn't 1 (always with pfUI). On 1.12, `UIParent:GetWidth()` / `GetHeight()` can keep reporting the screen size at UI scale 1 (e.g. 1366 x 768 instead of 1920 x 1080), so the center lines landed at about 71% of the way to the real center. The screen size is now worked out from UIParent's effective scale instead.
- The same wrong size also affected snapping to the screen edges and center, mirrored pairs and *Flip*, *Center*, *Auto anchor*, and where the frame finder's info panel is kept on screen. All of these now use the corrected size.

## [2.0.2] - 2026-11-27

### Fixed
- The frame finder listed pfUI's portrait model (`pfPortraitModelplayer`) wherever the cursor was. 3D model frames often report a size far larger than what they draw (about 1600 x 1600 for pfUI portraits). They are now clipped to their parent's area.
- Frames covering the whole screen (invisible canvases and overlays from other addons) are moved to the end of the frame stack, so they're never the first pick.
- A frame chosen with the mouse wheel stayed selected wherever it was still under the cursor. Moving onto something else now starts again from the topmost frame.

## [2.0.1] - 2026-11-27

### Fixed
- **Find frame froze the game** (Alt+F4 needed). The frame finder no longer uses `EnumerateFrames`, which can loop forever on some 1.12 clients. It now walks the visible frame tree from the top-level frames, with a hard limit and no frame visited twice.
- Frame names in the options list were almost unreadable: each row's background was drawn on top of its own text. The text is now on a layer above it.
- With pfUI, list rows lost the pfUI font every time the list refreshed.
- MoveAnything+'s own windows were picked up by its own tools: hovering the *Options Window* row outlined the whole options window, and the inspector's *Mouse over* showed list rows such as `MAMove1`. Both now skip MoveAnything+'s own frames.
- The inspector is a little taller, so the two-line *Mouse over* info no longer touches the bottom edge.

## [2.0.0] - 2026-11-26

A major upgrade. Existing layouts, the `MoveAnything` folder name, saved variables and slash commands are all kept.

### Added
- **Frame finder** (`/move pick`, *Find frame* button, key binding):
  - outlines the frame under the cursor and shows its details,
  - mouse wheel cycles the whole frame stack under the cursor; Shift-wheel walks to the parent,
  - click to move, Ctrl-click to hide, Shift-click to add to the list.
  - Other tools use it as a picker too (anchor target, new parent, mirror partner).
- **Search** in the options window. It filters as you type; press Enter to search every global frame in the game.
- `/move find <text>` and `/move locate <frame>`. Hovering a list row outlines that frame on screen; clicking it flashes the frame.
- **Grid overlay** centered on the screen, with symmetry axes and thirds:
  - configurable size (`/move grid <size>` or the size button),
  - can show automatically while moving.
- **Live snapping** while dragging, to the grid, the screen edges and center lines, and other moved frames. Alignment guides show the snap; hold Alt to disable it.
- **To grid** button and grid-step nudging (middle-click a nudge arrow).
- **Symmetry**:
  - mirrored frame pairs (H / V / HV) that move together live,
  - *Flip H / Flip V*,
  - `/move mirror`, `/move unmirror`, `/move flip`.
- **Anchor switching**: choose the frame point and target point (9 each) without the frame moving. **Anchor to another frame** so it follows that frame. **Auto anchor** to the nearest screen corner, edge or center.
- **Reparenting**: pick a new parent or use `UIParent`. The original parent is restored on reset.
- **Per-frame alpha and frame strata**, saved and restored.
- **Inspector panel** (replaces the old nudger):
  - exact X/Y, scale and alpha input,
  - anchor, relative-to, parent and strata controls,
  - nudge and center buttons, symmetry tools,
  - undo / done / reset, and mouse-over info.
- **Undo**, up to 50 steps (`/move undo`, button, key binding).
- **Unlock all / Lock all** (`/move unlock`, `/move lock`).
- Mouse wheel on movers: nudge (Alt = sideways), Ctrl = scale, Shift = alpha.
- Live coordinates and scale on movers. Tooltips on every control, which can be turned off.
- **Modified only** list filter and a modified-frame counter. Status tags in the list (moved / hidden / mirror / parent / n/a).
- **pfUI skin**. It registers as the pfUI skin "MoveAnything" and uses pfUI's own API for every MoveAnything+ widget. Class-colored movers.
- New key bindings: Frame finder, Toggle options, Toggle grid, Undo, Stop moving all.
- New slash aliases `/ma` and `/moveanything`. New commands: `anchor`, `autoanchor`, `parent`, `scale`, `alpha`, `strata`, `hide`, `show`, `reset`, `coords`, `tooltips`, `refresh` and `help`.
- More predefined frames: chat link tooltip, chat edit box, crafting, quest and gossip dialogs, trainer, open mail, dressing room, game menu, GM help, and the inspector itself.
- `package.ps1` builds a release zip.

### Changed
- Positions are now stored as real anchors (point, relative point, relative frame and offsets) instead of always bottom-left. Old saved positions are read as before.
- Dragging is handled by MoveAnything+ itself rather than `StartMoving`, which is what allows live snapping and mirroring.
- Movers are created on demand, with up to 40 at once (was a fixed 20).
- The options window and inspector are built in Lua. The window is larger (14 rows), closes with Esc and scrolls with the mouse wheel.
- **Reset** restores a frame's original anchors, parent, alpha and strata exactly, instead of only an approximate bottom-left position.
- Positions are applied again 1.5 s after login, for addons that lay out late. This replaces the old OnUpdate scale trick.
- Chat output is prefixed with *MoveAnything+*. The generic globals `Print` and `table.find` are only defined when no other addon has defined them.

### Fixed
- Hidden frames could permanently lose their `Show` function when positions were refreshed again (which happens on every `ADDON_LOADED`), so they couldn't be shown until a reload.
- **Reset All** replaced the profile table, so changes made afterwards were never saved.
- Copying settings between profiles shared the same tables instead of copying them.
- Experience bar width/height was saved into the wrong field and never re-applied after a reload.
- Scale and position math was wrong for frames whose parent has its own scale.
- Leaked globals `x` and `y`.
- The resize handle helper used `this` instead of its argument.
- The ATSW and Aux predefined entries had the frame name and label swapped, so they couldn't be moved.
- `/unmove` with a bad name threw a Lua error.

### Removed
- Debug globals `TestPos`, `TestInfo`, `ListFrameOptions`, `ListCustomFrames`, `MADebOpt`, `MADeb` and `FuckMe`.
- The 20 static `MoveAnything1-20` frames and the `MoveAnythingUpdater` frame.
- The old readmes moved to `docs/legacy/`.

## [vJ-11000.2] - legacy
- The last MoveAnything! release by Jason, based on MoveAnything! 1.12 by Skrag. See `docs/legacy/` for its history.
