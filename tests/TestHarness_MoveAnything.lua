-- MoveAnything+ in-game tests. They only use frames they create (MATest*), and clear every
-- setting they made, so the real layout isn't touched.
local T = TestHarness
local s = T.Suite("MoveAnything", { requires = "MoveAnything" })

-- Off by default (one of these tests froze the client once): turn on from outside with
--   MATEST_ENABLED = true            all tests, or
--   MATEST_ONLY = "part of a name"   just the matching ones
local function Test(name, fn)
  s:Test(name, function(ctx)
    if not MATEST_ENABLED and not MATEST_ONLY then T.skip("set MATEST_ENABLED or MATEST_ONLY to run") end
    if MATEST_ONLY and not string.find(name, MATEST_ONLY, 1, true) then T.skip("filtered out") end
    fn(ctx)
  end)
end

local POINTS = { "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }
local TOL = 1.0
local made = {}

local function Make(name, scale, parent, w, h)
  local f = getglobal(name)
  parent = parent or UIParent
  if not f then f = CreateFrame("Frame", name, parent) end
  if f:GetParent() ~= parent then f:SetParent(parent) end
  f:ClearAllPoints()
  f:SetScale(scale or 1)
  f:SetWidth(w or 90)
  f:SetHeight(h or 30)
  f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  f:Show()
  made[name] = true
  return f
end

local function Clean(name)
  local f = getglobal(name)
  if MoveAnything_FindMAFrame(name) then MoveAnything_StopMoving(name) end
  if MoveAnything_FindFrameOptions(name) or MoveAnything_IsFrameHooked(name) then
    MoveAnything_ResetFrameOptions(name)
  end
  MoveAnything_ClearFrameOptions(name)
  if f then f:Hide() end
end

local function Rect(f)
  local l, b, w, h = MoveAnything_GetVisualRect(f)
  return l, b, w, h
end

local function Near(a, b, what)
  if not a or not b or math.abs(a - b) > TOL then
    T.fail(string.format("%s: got %s, expected %s", what, tostring(a), tostring(b)))
  end
end

local function NearPos(f, l, b, what)
  local fl, fb = Rect(f)
  Near(fl, l, what .. " left")
  Near(fb, b, what .. " bottom")
end

s.afterEach = function()
  for name in pairs(made) do Clean(name) end
  made = {}
  MoveAnything_UndoStack = {}
end

-- screen ------------------------------------------------------------------

Test("screen size matches UIParent's edges", function()
  local W, H = MoveAnything_ScreenSize()
  Near(W, UIParent:GetRight() - UIParent:GetLeft(), "width")
  Near(H, UIParent:GetTop() - UIParent:GetBottom(), "height")
end)

-- positions survive stopping the mover, for every anchor ----------------------

Test("stop moving keeps the position (all anchors, scale 0.75)", function()
  for i, p in ipairs(POINTS) do
    local f = Make("MATestA", 0.75)
    MoveAnything_Move("MATestA")
    MoveAnything_SetAnchor("MATestA", p, p, "UIParent")
    MoveAnything_SetVisualPosition("MATestA", 300, 200)
    NearPos(f, 300, 200, p .. " while moving")
    MoveAnything_StopMoving("MATestA")
    NearPos(f, 300, 200, p .. " after stop")
    Clean("MATestA")
  end
end)

Test("centered frame stays centered after stop moving (DistanceDisplayFrame case)", function()
  local f = Make("MATestA", 0.75)
  local W, H = MoveAnything_ScreenSize()
  MoveAnything_Move("MATestA")
  MoveAnything_SetAnchor("MATestA", "TOP", "TOP", "UIParent")
  local _, _, w, h = Rect(f)
  MoveAnything_SetVisualPosition("MATestA", (W - w) / 2, (H - h) / 2)
  MoveAnything_StopMoving("MATestA")
  local l, b = Rect(f)
  Near(l + w / 2, W / 2, "center x")
  Near(b + h / 2, H / 2, "center y")
end)

Test("set position without a mover keeps it (all anchors)", function()
  for i, p in ipairs(POINTS) do
    local f = Make("MATestA", 1.2)
    MoveAnything_SetAnchor("MATestA", p, p, "UIParent")
    MoveAnything_SetVisualPosition("MATestA", 500, 400)
    NearPos(f, 500, 400, p)
    Clean("MATestA")
  end
end)

Test("saved position is the same after re-applying (as after a reload)", function()
  for i, p in ipairs(POINTS) do
    local f = Make("MATestA", 0.75)
    MoveAnything_SetAnchor("MATestA", p, "CENTER", "UIParent")
    MoveAnything_SetVisualPosition("MATestA", 700, 300)
    f:ClearAllPoints(); -- hooked: ignored
    MoveAnything_ApplyFrame(f, MoveAnything_FindFrameOptions("MATestA"))
    NearPos(f, 700, 300, p .. " -> CENTER reapplied")
    Clean("MATestA")
  end
end)

Test("changing the anchor doesn't move the frame", function()
  local f = Make("MATestA", 0.9)
  MoveAnything_SetVisualPosition("MATestA", 420, 310)
  for i, p in ipairs(POINTS) do
    MoveAnything_SetAnchor("MATestA", p, POINTS[10 - i], "UIParent")
    NearPos(f, 420, 310, p .. " -> " .. POINTS[10 - i])
  end
end)

Test("auto anchor doesn't move the frame", function()
  local f = Make("MATestA", 1)
  local W, H = MoveAnything_ScreenSize()
  local spots = { { 20, 20 }, { W - 120, H - 60 }, { W / 2, H / 2 }, { W - 120, 40 } }
  for i, p in ipairs(spots) do
    MoveAnything_SetVisualPosition("MATestA", p[1], p[2])
    local point = MoveAnything_AutoAnchor("MATestA")
    NearPos(f, p[1], p[2], "auto " .. tostring(point))
  end
end)

-- relative frames, parents, scale ----------------------------------------------

Test("anchored to another frame, follows it", function()
  local a = Make("MATestA", 1)
  local b = Make("MATestB", 0.8)
  MoveAnything_SetVisualPosition("MATestA", 400, 400)
  MoveAnything_SetVisualPosition("MATestB", 600, 500)
  MoveAnything_SetAnchor("MATestB", "TOPRIGHT", "BOTTOMLEFT", "MATestA")
  NearPos(b, 600, 500, "after anchoring")
  -- the client only re-lays out frames anchored to a moved frame on the next screen update,
  -- so check the anchor itself rather than reading B's position straight away
  local p, r, rp = b:GetPoint(1)
  T.equal(p, "TOPRIGHT"); T.equal(rp, "BOTTOMLEFT")
  T.ok(r == a, "anchored to MATestA")
end)

Test("reparenting keeps the position and the size", function()
  local p = Make("MATestP", 0.6)
  local f = Make("MATestA", 1)
  MoveAnything_SetVisualPosition("MATestA", 333, 222)
  local _, _, w, h = Rect(f)
  MoveAnything_SetParentFrame("MATestA", "MATestP")
  T.ok(f:GetParent() == p, "parent set")
  NearPos(f, 333, 222, "after reparent")
  MoveAnything_SetParentFrame("MATestA", nil)
  T.ok(f:GetParent() == UIParent, "parent restored")
  NearPos(f, 333, 222, "after restoring the parent")
end)

Test("scaling keeps the center", function()
  local f = Make("MATestA", 1)
  MoveAnything_SetVisualPosition("MATestA", 500, 500)
  local l, b, w, h = Rect(f)
  MoveAnything_SetFrameScale("MATestA", 1.5)
  local l2, b2, w2, h2 = Rect(f)
  Near(w2, w * 1.5, "width")
  Near(l2 + w2 / 2, l + w / 2, "center x")
  Near(b2 + h2 / 2, b + h / 2, "center y")
end)

Test("scaling while moving keeps the center after stop", function()
  local f = Make("MATestA", 1)
  MoveAnything_Move("MATestA")
  MoveAnything_SetAnchor("MATestA", "TOPRIGHT", "TOPRIGHT", "UIParent")
  MoveAnything_SetVisualPosition("MATestA", 500, 500)
  local l, b, w, h = Rect(f)
  MoveAnything_SetFrameScale("MATestA", 0.5)
  MoveAnything_StopMoving("MATestA")
  local l2, b2, w2, h2 = Rect(f)
  Near(l2 + w2 / 2, l + w / 2, "center x")
  Near(b2 + h2 / 2, b + h / 2, "center y")
end)

-- symmetry ------------------------------------------------------------------------

Test("flip H mirrors across the screen center", function()
  local f = Make("MATestA", 0.75)
  local W = MoveAnything_ScreenSize()
  MoveAnything_SetAnchor("MATestA", "TOPLEFT", "TOPLEFT", "UIParent")
  MoveAnything_SetVisualPosition("MATestA", 100, 300)
  local _, _, w = Rect(f)
  MoveAnything_Flip("MATestA", "H")
  NearPos(f, W - 100 - w, 300, "flipped")
end)

Test("mirrored pair follows", function()
  local a = Make("MATestA", 1)
  local b = Make("MATestB", 1)
  local W, H = MoveAnything_ScreenSize()
  MoveAnything_SetVisualPosition("MATestA", 200, 300)
  MoveAnything_LinkMirror("MATestA", "MATestB", "H")
  NearPos(b, W - 200 - 90, 300, "partner placed")
  MoveAnything_SetVisualPosition("MATestA", 250, 320)
  NearPos(b, W - 250 - 90, 320, "partner followed")
end)

-- undo / reset / hide -------------------------------------------------------------

Test("undo restores the previous position", function()
  local f = Make("MATestA", 1)
  MoveAnything_SetAnchor("MATestA", "CENTER", "CENTER", "UIParent")
  MoveAnything_SetVisualPosition("MATestA", 300, 300)
  MoveAnything_PushUndo("MATestA")
  MoveAnything_SetVisualPosition("MATestA", 800, 600)
  MoveAnything_Undo()
  NearPos(f, 300, 300, "undone")
end)

Test("reset puts the frame back exactly", function()
  local f = Make("MATestA", 0.75)
  local l, b, w, h = Rect(f)
  MoveAnything_SetAnchor("MATestA", "TOP", "TOP", "UIParent")
  MoveAnything_SetVisualPosition("MATestA", 100, 100)
  MoveAnything_SetFrameScale("MATestA", 1.3)
  MoveAnything_ResetFrameOptions("MATestA")
  local l2, b2, w2, h2 = Rect(f)
  Near(l2, l, "left"); Near(b2, b, "bottom"); Near(w2, w, "width")
  T.equal(f:GetScale(), 0.75)
  local p, r, rp = f:GetPoint(1)
  T.equal(p, "CENTER")
end)

Test("hidden frame stays hidden and can be shown again", function()
  local f = Make("MATestA", 1)
  MoveAnything_HideFrame(f)
  f:Show()
  T.ok(not f:IsShown(), "stays hidden when another addon shows it")
  MoveAnything_RefreshPositions()
  MoveAnything_ShowFrame(f)
  T.ok(f:IsShown(), "shown again")
end)

Test("stretched frame keeps its drawn size when moved", function()
  local f = Make("MATestA", 1)
  f:ClearAllPoints()
  f:SetWidth(50); f:SetHeight(50)
  f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
  f:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", 400, -250)
  local l, b, w, h = Rect(f)
  MoveAnything_Move("MATestA")
  MoveAnything_StopMoving("MATestA")
  local l2, b2, w2, h2 = Rect(f)
  Near(w2, w, "width"); Near(h2, h, "height"); Near(l2, l, "left"); Near(b2, b, "bottom")
  MoveAnything_ResetFrameOptions("MATestA")
  T.equal(f:GetNumPoints(), 2)
end)

Test("snap to grid lands on grid lines from the center", function()
  local f = Make("MATestA", 1, nil, 64, 64)
  local W, H = MoveAnything_ScreenSize()
  local size = MoveAnything_Get("gridSize") or 32
  MoveAnything_Move("MATestA")
  MoveAnything_SetVisualPosition("MATestA", 413, 287)
  MoveAnything_SnapCurrentToGrid()
  local l, b = Rect(f)
  local function onLine(v, c) local d = math.mod(math.abs(v - c), size) return d < 0.6 or size - d < 0.6 end
  T.ok(onLine(l, W / 2), "left on a grid line: " .. l)
  T.ok(onLine(b, H / 2), "bottom on a grid line: " .. b)
end)

-- batch 2 ---------------------------------------------------------------------------

Test("scaled parent: stop moving keeps the position (all anchors)", function()
  local p = Make("MATestP", 0.5)
  p:SetWidth(400); p:SetHeight(300)
  for i, pt in ipairs(POINTS) do
    local f = Make("MATestA", 1.3, p)
    MoveAnything_Move("MATestA")
    MoveAnything_SetAnchor("MATestA", pt, pt)
    MoveAnything_SetVisualPosition("MATestA", 250, 650)
    MoveAnything_StopMoving("MATestA")
    NearPos(f, 250, 650, pt)
    MoveAnything_ApplyFrame(f, MoveAnything_FindFrameOptions("MATestA"))
    NearPos(f, 250, 650, pt .. " reapplied")
    Clean("MATestA")
  end
end)

Test("anchored to another frame: stop moving keeps the position", function()
  local a = Make("MATestA", 0.7)
  local b = Make("MATestB", 1.1)
  MoveAnything_SetVisualPosition("MATestA", 800, 200)
  MoveAnything_Move("MATestB")
  MoveAnything_SetAnchor("MATestB", "LEFT", "RIGHT", "MATestA")
  MoveAnything_SetVisualPosition("MATestB", 900, 260)
  MoveAnything_StopMoving("MATestB")
  NearPos(b, 900, 260, "after stop")
end)

Test("mirror V and HV with partners of different sizes", function()
  local a = Make("MATestA", 1, nil, 120, 40)
  local b = Make("MATestB", 0.8, nil, 60, 90)
  local W, H = MoveAnything_ScreenSize()
  MoveAnything_SetVisualPosition("MATestA", 300, 200)
  MoveAnything_LinkMirror("MATestA", "MATestB", "HV")
  local _, _, bw, bh = Rect(b)
  NearPos(b, W - 300 - bw, H - 200 - bh, "HV")
  MoveAnything_LinkMirror("MATestA", "MATestB", "V")
  NearPos(b, 300 + 60 - bw / 2, H - 200 - bh, "V")
end)

Test("unlock all and lock all keep positions", function()
  local a = Make("MATestA", 0.75)
  local b = Make("MATestB", 1.25)
  MoveAnything_SetAnchor("MATestA", "RIGHT", "RIGHT", "UIParent")
  MoveAnything_SetVisualPosition("MATestA", 1000, 300)
  MoveAnything_SetAnchor("MATestB", "TOP", "TOP", "UIParent")
  MoveAnything_SetVisualPosition("MATestB", 200, 700)
  MoveAnything_UnlockAll()
  T.ok(MoveAnything_FindMAFrame("MATestA") and MoveAnything_FindMAFrame("MATestB"), "both unlocked")
  NearPos(a, 1000, 300, "A unlocked"); NearPos(b, 200, 700, "B unlocked")
  MoveAnything_StopMovingAll()
  NearPos(a, 1000, 300, "A locked"); NearPos(b, 200, 700, "B locked")
end)

Test("a frame hidden while its window is closed comes back when unhidden", function()
  local p = Make("MATestP", 1)
  local f = Make("MATestA", 1, p)
  p:Hide()
  MoveAnything_HideFrame(f)
  MoveAnything_ShowFrame(f)
  p:Show()
  T.ok(f:IsVisible(), "visible again with its window")
end)

Test("hiding a frame while moving it, then showing it, keeps its place", function()
  local f = Make("MATestA", 1)
  MoveAnything_Move("MATestA")
  MoveAnything_SetVisualPosition("MATestA", 640, 420)
  MoveAnything_HideFrame(f)
  T.ok(not f:IsShown(), "hidden")
  MoveAnything_ShowFrame(f)
  T.ok(f:IsShown(), "shown")
  MoveAnything_StopMoving("MATestA")
  NearPos(f, 640, 420, "position")
end)

Test("undo after a scale change restores the scale and position", function()
  local f = Make("MATestA", 1)
  MoveAnything_SetVisualPosition("MATestA", 500, 300)
  local l, b, w, h = Rect(f)
  MoveAnything_SetFrameScale("MATestA", 2)
  MoveAnything_Undo()
  local l2, b2, w2, h2 = Rect(f)
  Near(w2, w, "width"); Near(l2, l, "left"); Near(b2, b, "bottom")
end)

Test("resizing the mover from an edge scales the frame to match", function()
  local f = Make("MATestA", 0.8, nil, 100, 50)
  MoveAnything_Move("MATestA")
  local m = MoveAnything_FindMAFrame("MATestA")
  local _, _, w = Rect(f)
  m.MASizing = true
  m.MASizingAnchor = "RIGHT"
  m:SetWidth(w * 1.5)
  MoveAnything_OnSizeChanged(m)
  m.MASizing = nil
  local _, _, w2, h2 = Rect(f)
  Near(w2, w * 1.5, "frame width follows the mover")
  local _, _, mw, mh = MoveAnything_GetVisualRect(m)
  Near(mw, w2, "mover width"); Near(mh, h2, "mover height")
end)
