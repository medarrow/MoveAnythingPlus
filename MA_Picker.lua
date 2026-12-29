--[[
	MoveAnythingPlus - frame finder.

	/move pick (or the key binding / "Pick" buttons) shows every named frame under the cursor,
	ordered top-most first. Mouse wheel cycles through that stack, Shift-wheel walks up to the
	parent, left click picks. Pickers can also be started with a callback (used by the inspector
	to choose anchor targets, new parents and mirror partners).

	Parts of Blizzard frames (border, texts, bars) count as the frame they belong to; holding Alt
	lists them separately.
]]

local STRATA_RANK = {
	BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5,
	FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8,
};

local picker = CreateFrame( "Button", "MoveAnythingPicker", UIParent );
picker:SetAllPoints( UIParent );
picker:SetFrameStrata( "TOOLTIP" );
picker:EnableMouse( true );
picker:EnableMouseWheel( true );
picker:EnableKeyboard( true );
picker:RegisterForClicks( "LeftButtonUp", "RightButtonUp", "MiddleButtonUp" );
picker:Hide();
picker.MAInternal = true;
picker.candidates = {};
picker.index = 1;
picker.parentDepth = 0;

-- outline drawn on top of the frame being pointed at
local hl = CreateFrame( "Frame", "MoveAnythingHighlight", UIParent );
hl:SetFrameStrata( "TOOLTIP" );
hl:EnableMouse( false );
hl:Hide();
hl.MAInternal = true;
hl:SetBackdrop( {
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\Buttons\\WHITE8X8",
	tile = true, tileSize = 16, edgeSize = 2,
	insets = { left = 0, right = 0, top = 0, bottom = 0 },
} );
hl:SetBackdropColor( 0.2, 0.7, 1, 0.25 );
hl:SetBackdropBorderColor( 0.3, 0.8, 1, 1 );
hl.label = hl:CreateFontString( nil, "OVERLAY", "GameFontHighlightSmall" );
hl.label:SetPoint( "BOTTOMLEFT", hl, "TOPLEFT", 0, 2 );

-- info panel that follows the cursor
local info = CreateFrame( "Frame", "MoveAnythingPickerInfo", UIParent );
info:SetFrameStrata( "TOOLTIP" );
info:SetFrameLevel( 100 );
info:EnableMouse( false );
info:SetWidth( 300 );
info:SetHeight( 100 );
info:Hide();
info.MAInternal = true;
info:SetBackdrop( {
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 12,
	insets = { left = 3, right = 3, top = 3, bottom = 3 },
} );
info:SetBackdropColor( 0, 0, 0, 0.85 );
info:SetBackdropBorderColor( 0.4, 0.8, 1, 1 );
info.text = info:CreateFontString( nil, "OVERLAY", "GameFontHighlightSmall" );
info.text:SetPoint( "TOPLEFT", info, "TOPLEFT", 8, -8 );
info.text:SetJustifyH( "LEFT" );

MoveAnything_PickerHighlight = hl;
MoveAnything_PickerInfo = info;

------------------------------------------------
-- Highlighting helpers (also used by the options list)
------------------------------------------------

function MoveAnything_HighlightFrame( frame, label, r, g, b )
	if( not frame or not frame.GetLeft or not frame:GetLeft() ) then hl:Hide(); return; end
	hl:ClearAllPoints();
	hl:SetPoint( "TOPLEFT", frame, "TOPLEFT", 0, 0 );
	hl:SetPoint( "BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0 );
	hl:SetBackdropColor( r or 0.2, g or 0.7, b or 1, 0.25 );
	hl:SetBackdropBorderColor( r or 0.3, g or 0.8, b or 1, 1 );
	hl.label:SetText( label or frame:GetName() or "" );
	hl:Show();
end

function MoveAnything_ClearHighlight()
	hl:Hide();
	hl.flashUntil = nil;
end

-- briefly outline a frame so it can be found on screen
function MoveAnything_FlashFrame( frame, seconds )
	if( not frame:IsVisible() ) then
		MoveAnything_Print( ( frame:GetName() or "That frame" ).." is not shown right now." );
	end
	MoveAnything_HighlightFrame( frame, frame:GetName(), 1, 0.82, 0 );
	hl.flashUntil = GetTime() + ( seconds or 3 );
end

hl:SetScript( "OnUpdate", function()
	if( this.flashUntil ) then
		local left = this.flashUntil - GetTime();
		if( left <= 0 ) then
			this.flashUntil = nil;
			this:Hide();
		else
			local a = 0.5 + 0.5 * math.abs( math.sin( left * 6 ) );
			this:SetAlpha( a );
		end
	else
		this:SetAlpha( 1 );
	end
end);

------------------------------------------------
-- Finding frames under the cursor
------------------------------------------------

local function IsInternal( f )
	local p = f;
	local guard = 0;
	while( p and guard < 30 ) do
		if( p.MAInternal ) then return true; end
		p = p:GetParent();
		guard = guard + 1;
	end
	return false;
end

local MODEL_TYPES = { Model = true, PlayerModel = true, DressUpModel = true, TabardModel = true };

-- the rect used for hit testing. 3D model frames often report a size far larger than what
-- they draw (pfUI portraits report about 1600 x 1600), so they are clipped to their parent.
local function HitRect( f )
	local l, b, w, h = MoveAnything_GetVisualRect( f );
	if( not l ) then return nil; end
	if( MODEL_TYPES[ f:GetObjectType() ] ) then
		local pl, pb, pw, ph = MoveAnything_GetVisualRect( f:GetParent() );
		if( pl ) then
			local r, t = math.min( l + w, pl + pw ), math.min( b + h, pb + ph );
			l, b = math.max( l, pl ), math.max( b, pb );
			w, h = r - l, t - b;
			if( w <= 0 or h <= 0 ) then return nil; end
		end
	end
	return l, b, w, h;
end

local function ContainsCursor( f, cx, cy )
	local l, b, w, h = HitRect( f );
	if( not l ) then return false; end
	return cx >= l and cx <= l + w and cy >= b and cy <= b + h, w * h;
end

-- frames covering (nearly) the whole screen: invisible canvases and overlays of other addons.
-- Frames sized by UIParent can report the same stale scale-1 size UIParent does (1365 x 768 on a
-- 1920 x 1080 screen), so they are compared against both sizes.
local function IsFullscreen( w, h )
	if( not w or not h ) then return false; end
	local SW, SH = MoveAnything_ScreenSize();
	local RW, RH = UIParent:GetWidth(), UIParent:GetHeight();
	if( RW and RH ) then SW, SH = math.min( SW, RW ), math.min( SH, RH ); end
	return w >= SW * 0.9 and h >= SH * 0.9;
end

-- our own invisible stand-ins for "where windows / the tooltip go". They are always shown and cover
-- the left of the screen, so they'd hide the real frames behind them
local PLACEHOLDERS = { UIPanelMover1 = true, UIPanelMover2 = true, TooltipMover = true, FramerateMover = true };

local function NamedAncestor( f )
	local guard = 0;
	while( f and not f:GetName() and guard < 30 ) do
		f = f:GetParent();
		guard = guard + 1;
	end
	return f;
end

-- Top-level frames (no parent) other than UIParent / WorldFrame. Found once per picker session
-- by walking the named globals, because EnumerateFrames is unreliable on some 1.12 clients
-- (it can loop forever and freeze the game).
local extraRoots;
local function FindExtraRoots()
	extraRoots = {};
	for k, v in pairs( getfenv( 0 ) ) do
		if( type( v ) == "table" and MoveAnything_IsFrameObject( v ) and v.GetParent and not v:GetParent()
			and v ~= UIParent and v ~= WorldFrame ) then
			table.insert( extraRoots, v );
		end
	end
end

local MAX_SCAN = 8000;

-- every visible frame, by walking the frame tree from the roots (children of hidden frames are
-- skipped, since they can't be visible). Bounded, and never visits a frame twice.
local function VisibleFrames()
	local out, visited, stack = {}, {}, {};
	local count = 0;
	if( UIParent ) then table.insert( stack, UIParent ); end
	if( WorldFrame ) then table.insert( stack, WorldFrame ); end
	if( not extraRoots ) then FindExtraRoots(); end
	for i, f in ipairs( extraRoots ) do table.insert( stack, f ); end
	local top = table.getn( stack );
	while( top > 0 and count < MAX_SCAN ) do
		local f = stack[top];
		stack[top] = nil;
		top = top - 1;
		if( not visited[f] ) then
			visited[f] = true;
			count = count + 1;
			if( f:IsVisible() ) then
				table.insert( out, f );
				if( f.GetChildren ) then
					local kids = { f:GetChildren() };
					for i = 1, table.getn( kids ) do
						local c = kids[i];
						if( c and not visited[c] ) then
							top = top + 1;
							stack[top] = c;
						end
					end
				end
			end
		end
	end
	return out;
end

-- parts: true lists the parts of Blizzard frames separately instead of as their owner
function MoveAnything_FramesUnderCursor( parts )
	local cx, cy = MoveAnything_CursorUI();
	local list, seen = {}, {};
	local all = VisibleFrames();
	for i = 1, table.getn( all ) do
		local f = all[i];
		if( f ~= picker and f ~= UIParent and f ~= WorldFrame ) then
			local inside, area = ContainsCursor( f, cx, cy );
			if( inside ) then
				local named = NamedAncestor( f );
				if( named and not parts ) then named = MoveAnything_PartOwner( named ) or named; end
				if( named and not seen[named] and named ~= UIParent and named ~= WorldFrame and not IsInternal( named ) ) then
					seen[named] = true;
					local nl, nb, nw, nh = HitRect( named );
					if( not nl ) then nw, nh = nil, nil; end
					table.insert( list, {
						frame = named,
						big = ( IsFullscreen( nw, nh ) or PLACEHOLDERS[ named:GetName() ] ) and 1 or 0,
						rank = STRATA_RANK[ named:GetFrameStrata() ] or 0,
						level = named:GetFrameLevel(),
						area = ( nw and nw * nh ) or area or 0,
					} );
				end
			end
		end
	end
	table.sort( list, function( a, b )
		-- full-screen frames and placeholders go to the end of the stack
		if( a.big ~= b.big ) then return a.big < b.big; end
		if( a.rank ~= b.rank ) then return a.rank > b.rank; end
		if( a.level ~= b.level ) then return a.level > b.level; end
		return a.area < b.area;
	end );
	local frames = {};
	for i, v in ipairs( list ) do
		table.insert( frames, v.frame );
	end
	return frames;
end

------------------------------------------------
-- Picker state
------------------------------------------------

local function Current()
	local f = picker.candidates[ picker.index ];
	local d = picker.parentDepth;
	while( f and d > 0 ) do
		local p = NamedAncestor( f:GetParent() );
		if( not p or p == UIParent or p == WorldFrame ) then break; end
		f = p;
		d = d - 1;
	end
	return f;
end

local function Describe( f )
	local name = f:GetName() or "?";
	local l, b, w, h = MoveAnything_GetVisualRect( f );
	local parent = f:GetParent();
	local pname = ( parent and ( parent:GetName() or "(unnamed)" ) ) or "none";
	local s = "|cffffff00"..name.."|r  |cff888888"..f:GetObjectType().."|r\n";
	s = s.."Parent: "..pname.."   Strata: "..f:GetFrameStrata().." / "..f:GetFrameLevel().."\n";
	if( l ) then
		s = s..string.format( "Size: %d x %d   Pos: %d, %d   Scale: %.2f", MoveAnything_Round( w ), MoveAnything_Round( h ), MoveAnything_Round( l ), MoveAnything_Round( b ), f:GetScale() ).."\n";
	end
	if( MoveAnything_IsModified( name ) ) then
		s = s.."|cff33ff99Already controlled by MoveAnything+|r\n";
	end
	local owner = MoveAnything_PartOwner( f );
	if( owner ) then
		s = s.."|cffff9933Only a part of "..owner:GetName().."|r\n";
	end
	return s;
end

local function UpdateInfo()
	local f = Current();
	local n = table.getn( picker.candidates );
	local txt;
	if( picker.prompt ) then
		txt = "|cff33ff99"..picker.prompt.."|r\n";
	else
		txt = "|cff33ff99MoveAnything+ frame finder|r\n";
	end
	if( f ) then
		txt = txt..Describe( f );
		txt = txt.."\n|cffaaaaaaFrame stack ("..picker.index.."/"..n.."):|r\n";
		local first = picker.index - 3;
		if( first < 1 ) then first = 1; end
		local last = first + 6;
		if( last > n ) then last = n; end
		for i = first, last do
			local c = picker.candidates[i];
			local nm = c:GetName() or "?";
			if( i == picker.index ) then
				txt = txt.."|cff33ff99> "..nm.."|r\n";
			else
				txt = txt.."   |cffcccccc"..nm.."|r\n";
			end
		end
		if( picker.parentDepth > 0 ) then
			txt = txt.."|cffff9933(walked up "..picker.parentDepth.." parent level(s))|r\n";
		end
		MoveAnything_HighlightFrame( f, f:GetName() );
	else
		txt = txt.."|cffaaaaaaNo named frame under the cursor.|r\n";
		hl:Hide();
	end
	txt = txt.."\n|cff99ccffWheel|r cycle   |cff99ccffShift-wheel|r parent / child\n|cff99ccffClick|r pick   |cff99ccffRight-click / Esc|r cancel\n|cff99ccffHold Alt|r single parts (border, bars)";
	if( not picker.callback ) then
		txt = txt.."\n|cff99ccffCtrl-click|r hide frame   |cff99ccffShift-click|r add to list only";
	end
	info.text:SetText( txt );
	info:SetWidth( math.max( 220, info.text:GetStringWidth() + 18 ) );
	info:SetHeight( info.text:GetHeight() + 16 );

	-- keep the panel next to the cursor but on screen
	local cx, cy = MoveAnything_CursorUI();
	local W, H = MoveAnything_ScreenSize();
	local x, y = cx + 24, cy - 24;
	if( x + info:GetWidth() > W ) then x = cx - 24 - info:GetWidth(); end
	if( y - info:GetHeight() < 0 ) then y = cy + 24 + info:GetHeight(); end
	info:ClearAllPoints();
	info:SetPoint( "TOPLEFT", UIParent, "BOTTOMLEFT", x, y );
end

local function Rescan()
	local keep = picker.candidates[ picker.index ];
	local oldTop = picker.candidates[1];
	picker.candidates = MoveAnything_FramesUnderCursor( picker.parts );
	picker.index = 1;
	-- a frame picked with the wheel stays selected only while the cursor is over the same thing;
	-- otherwise a large frame behind everything would stay selected wherever the cursor goes
	if( picker.candidates[1] ~= oldTop ) then keep = nil; end
	if( keep ) then
		for i, f in ipairs( picker.candidates ) do
			if( f == keep ) then picker.index = i; break; end
		end
	end
	if( picker.candidates[ picker.index ] ~= keep ) then picker.parentDepth = 0; end
end

picker:SetScript( "OnUpdate", function()
	this.elapsed = ( this.elapsed or 0 ) + arg1;
	if( this.elapsed < 0.05 ) then return; end
	this.elapsed = 0;
	local cx, cy = MoveAnything_CursorUI();
	local parts = IsAltKeyDown() and true or false;
	if( not this.lastX or parts ~= this.parts or math.abs( cx - this.lastX ) > 1 or math.abs( cy - this.lastY ) > 1 ) then
		this.lastX, this.lastY = cx, cy;
		this.parts = parts;
		Rescan();
		UpdateInfo();
	end
end);

picker:SetScript( "OnMouseWheel", function()
	local n = table.getn( this.candidates );
	if( n == 0 ) then return; end
	if( IsShiftKeyDown() ) then
		if( arg1 > 0 ) then
			this.parentDepth = this.parentDepth + 1;
			-- don't count steps past the top
			local before = Current();
			this.parentDepth = this.parentDepth - 1;
			if( Current() ~= before ) then this.parentDepth = this.parentDepth + 1; end
		elseif( this.parentDepth > 0 ) then
			this.parentDepth = this.parentDepth - 1;
		end
	else
		this.parentDepth = 0;
		this.index = this.index - arg1;
		if( this.index > n ) then this.index = 1; elseif( this.index < 1 ) then this.index = n; end
	end
	UpdateInfo();
end);

picker:SetScript( "OnKeyDown", function()
	if( arg1 == "ESCAPE" ) then
		MoveAnything_StopPicker();
	end
end);

picker:SetScript( "OnClick", function()
	if( arg1 == "RightButton" ) then
		MoveAnything_StopPicker();
		return;
	end
	local f = Current();
	if( not f ) then return; end
	local name = f:GetName();
	local callback = this.callback;
	local shift, ctrl = IsShiftKeyDown(), IsControlKeyDown();
	MoveAnything_StopPicker();
	if( callback ) then
		callback( name, f );
	elseif( ctrl ) then
		MoveAnything_AddFrameToMovableList( name );
		MoveAnything_HideFrame( f );
		MoveAnything_Print( "Hidden "..name..". Untick 'Hide' in /move to bring it back." );
		MoveAnything_NotePart( name, "hide" );
		if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
	elseif( shift ) then
		MoveAnything_AddFrameToMovableList( name );
		MoveAnything_Print( "Added "..name.." to the frame list." );
		if( MoveAnything_ShowInList ) then MoveAnything_ShowInList( name ); end
	else
		MoveAnything_Move( name );
	end
end);

picker:SetScript( "OnHide", function()
	info:Hide();
	if( not hl.flashUntil ) then hl:Hide(); end
end);

-- callback( frameName, frame ) is called instead of moving the picked frame
function MoveAnything_StartPicker( callback, prompt )
	picker.callback = callback;
	picker.prompt = prompt;
	picker.candidates = {};
	picker.index = 1;
	picker.parentDepth = 0;
	picker.lastX = nil;
	picker.parts = false;
	picker.elapsed = 1;
	extraRoots = nil; -- found again on the first scan
	hl.flashUntil = nil;
	picker:Show();
	info:Show();
end

function MoveAnything_StopPicker()
	picker:Hide();
	picker.callback = nil;
	picker.prompt = nil;
end

function MoveAnything_TogglePicker()
	if( picker:IsVisible() ) then MoveAnything_StopPicker(); else MoveAnything_StartPicker(); end
end
