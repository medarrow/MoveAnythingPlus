--[[
	MoveAnythingPlus! v2.1.4
	https://github.com/medarrow/MoveAnythingPlus

	Based on MoveAnything! vJ.11000.2 (mod by Jason) and MoveAnything! 1.12 by Skrag.

	Core: saved settings, frame hooking, positioning (anchors / reparenting / mirroring),
	movers, undo and the Blizzard UI hooks. The UI lives in MA_Options.lua, the frame
	finder in MA_Picker.lua, grid + snapping in MA_Grid.lua and the pfUI skin in MA_Skin.lua.

	Written for the 1.12 client (Lua 5.0): no '#', no '%', no select(), no string.match.
]]

MOVEANYTHING_VERSION = "2.1.4";
MOVEANYTHING_TITLE = "MoveAnything|cff33ff99+|r";

------------------------------------------------
-- Printing
------------------------------------------------

local function MA_Print( msg, r, g, b )
	if( DEFAULT_CHAT_FRAME ) then
		DEFAULT_CHAT_FRAME:AddMessage( "|cff33ff99MoveAnything+|r "..tostring( msg ), r or 1, g or 1, b or 1 );
	end
end
MoveAnything_Print = MA_Print;

local function Error( msg )
	MA_Print( msg, 1.0, 0.25, 0.25 );
end
MoveAnything_Error = Error;

-- legacy globals that older versions exported; only define them when nobody else did
if( not Print ) then
	function Print( msg, r, g, b, frame )
		frame = frame or DEFAULT_CHAT_FRAME;
		if( frame ) then frame:AddMessage( msg, r or 1, g or 1, b or 1 ); end
	end
end
if( not table.find ) then
	function table.find( t, value )
		for i, v in pairs( t ) do
			if( v == value ) then return i; end
		end
		return nil;
	end
end

------------------------------------------------
-- Globals / saved variables
------------------------------------------------

BINDING_HEADER_MOVEANYTHING = "MoveAnything+";
BINDING_NAME_MOVEANYTHING_PICK = "Frame finder (pick frame under cursor)";
BINDING_NAME_MOVEANYTHING_OPTIONS = "Toggle options window";
BINDING_NAME_MOVEANYTHING_GRID = "Toggle grid";
BINDING_NAME_MOVEANYTHING_UNDO = "Undo last change";
BINDING_NAME_MOVEANYTHING_STOPALL = "Stop moving all frames";
MA_LEFTARROW = "<";
MA_RIGHTARROW = ">";
CurrentMover = 1;

MOVEANYTHING_MOVEATONETIME = 40;   -- movers are created on demand up to this many
MOVEANYTHING_SCROLL_HEIGHT = 22;

MoveAnything_Frames = {};                  -- the list shown in the options window
MoveAnything_CustomFrames = {};            -- saved: frames the user added
MoveAnything_CharacterSettings = {};       -- saved: profile name -> { frameName -> options }
MoveAnything_UseCharacterSettings = false; -- saved
MoveAnything_Settings = {};                -- saved: global addon settings (grid, snapping, ...)
MoveAnything_InitRun = false;
MoveAnything_FrameOptions = nil;           -- the active profile table
MoveAnything_UndoStack = {};
MoveAnything_Movers = {};

MoveAnything_DefaultSettings = {
	gridSize = 32,
	showGrid = false,
	gridWhileMoving = true,
	snapGrid = false,
	snapEdges = true,
	snapFrames = true,
	snapThreshold = 8,
	showCoords = true,
	modifiedOnly = false,
	tooltips = true,
};

function MoveAnything_Get( key )
	local v = nil;
	if( MoveAnything_Settings ) then v = MoveAnything_Settings[key]; end
	if( v == nil ) then v = MoveAnything_DefaultSettings[key]; end
	return v;
end

function MoveAnything_Set( key, value )
	if( type( MoveAnything_Settings ) ~= "table" ) then MoveAnything_Settings = {}; end
	MoveAnything_Settings[key] = value;
end

StaticPopupDialogs["MOVEANYTHING_RESET_CONFIRM"] = {
	text = "Reset all MoveAnything data for the current profile?",
	button1 = TEXT(YES),
	button2 = TEXT(NO),
	OnAccept = function()
		MoveAnythingOptions_ResetAll();
	end,
	timeout = 0,
	exclusive = 1,
	whileDead = 1,
	hideOnEscape = 1,
	showAlert = 1
};

------------------------------------------------
-- Frame tables
------------------------------------------------

MoveAnything_NoScale = { TooltipMover = true, FramerateMover = true };
MoveAnything_ScaleWH = { MainMenuExpBar = true };
MoveAnything_DetachFromParent = { MainMenuBarPerformanceBarFrame = true };
MoveAnything_NoHide = { MAOptions = true };
MoveAnything_HideList = {};
MoveAnything_HideList["MainMenuBar"] = {
	{ "MainMenuBarArtFrame", "BACKGROUND","ARTWORK"},
	{ "PetActionBarFrame", "OVERLAY"},
	{ "ShapeshiftBarFrame", "OVERLAY"},
	{ "MainMenuBar", "DISABLEMOUSE"},
	{ "BonusActionBarFrame", "OVERLAY", "DISABLEMOUSE"},
};
MoveAnything_HideList["MainMenuExpBar"] = {
	{ "MainMenuExpBar", "WH", "BORDER", "OVERLAY"},
	{ "ExhaustionTick", "FRAME"},
	{ "MainMenuExpBar", function( show )
							if( not MainMenuExpBar.TextString ) then return; end
							if( show ) then
								MoveAnything_AllowExternalVisibility( MainMenuExpBar.TextString );
							else
								MoveAnything_PreventExternalVisibility( MainMenuExpBar.TextString );
							end
						end},
};

MoveAnything_HideUsingWH = { MainMenuExpBar = true };

MoveAnything_MoveOnlyWhenVisible = {
	GroupLootFrame1 = true,
	GroupLootFrame2 = true,
	GroupLootFrame3 = true,
	GroupLootFrame4 = true,
};

-- frames that must never be picked / moved (they're the screen itself)
MoveAnything_NeverMove = { UIParent = true, WorldFrame = true };

MoveAnything_DefaultFrameList = {

	{ "MAOptions", "MoveAnything+ Options Window" },
	{ "MoveAnythingInspector", "MoveAnything+ Inspector" },

	{ "Separator", "**** Standard Party Frames ****" },
	{ "PlayerFrame", "Player" },
	{ "TargetFrame", "Target" },
	{ "PartyMemberFrame1", "Party Member 1" },
	{ "PartyMemberFrame2", "Party Member 2" },
	{ "PartyMemberFrame3", "Party Member 3" },
	{ "PartyMemberFrame4", "Party Member 4" },

	{ "Separator", "**** Pets ****" },
	{ "PetFrame", "Pet" },
	{ "PartyMemberFrame1PetFrame", "Party Pet 1" },
	{ "PartyMemberFrame2PetFrame", "Party Pet 2" },
	{ "PartyMemberFrame3PetFrame", "Party Pet 3" },
	{ "PartyMemberFrame4PetFrame", "Party Pet 4" },

	{ "Separator", "**** Bags ****" },
	{ "BagFrame1", "Bag 1 (Backpack)" },
	{ "BagFrame2", "Bag 2" },
	{ "BagFrame3", "Bag 3" },
	{ "BagFrame4", "Bag 4" },
	{ "BagFrame5", "Bag 5" },

	{ "Separator", "**** Bank ****" },
	{ "BankFrame", "Bank Teller Window" },
	{ "BankBagFrame1", "Bank Bag 1" },
	{ "BankBagFrame2", "Bank Bag 2" },
	{ "BankBagFrame3", "Bank Bag 3" },
	{ "BankBagFrame4", "Bank Bag 4" },
	{ "BankBagFrame5", "Bank Bag 5" },
	{ "BankBagFrame6", "Bank Bag 6" },

	{ "Separator", "**** Bottom Bar ****" },
	{ "MainMenuBar", "Bottom Bar" },
	{ "MainMenuBarArtFrame", "Art Frame" },
	{ "MainMenuBarMaxLevelBar", "Max Level Bar" },
	{ "MainMenuExpBar", "Experience Bar" },
	{ "MainMenuBarPerformanceBarFrame", "Lag Meter" },

	{ "Separator", "**** Action Button Bars ****" },
	{ "BasicActionButtonsMover", "Action Buttons" },
	{ "BasicActionButtonsVerticalMover", "Action Buttons (Vertical)" },
	{ "PetActionButtonsMover", "Pet Action Buttons" },
	{ "PetActionButtonsVerticalMover", "Pet Action Buttons (Vertical)" },
	{ "ShapeshiftButtonsMover", "Stance / Aura / Shapeshift Buttons" },
	{ "ShapeshiftButtonsVerticalMover", "Stance / Aura / Shapeshift (Vertical)" },

	{ "Separator", "**** Bag and Micro Button Bars ****" },
	{ "BagButtonsMover", "Bag Buttons" },
	{ "BagButtonsVerticalMover", "Bag Buttons (Vertical)" },
	{ "MicroButtonsMover", "Micro Buttons" },
	{ "MicroButtonsVerticalMover", "Micro Buttons (Vertical)" },

	{ "Separator", "**** Extra Action Bars ****" },
	{ "MultiBarBottomLeft", "Bottom Left ActionBar" },
	{ "MultiBarBottomRight", "Bottom Right ActionBar" },
	{ "MultiBarRight", "Right ActionBar" },
	{ "MultiBarLeft", "Right ActionBar 2" },

	{ "Separator", "**** Minimap and Minimap Hangers ****" },
	{ "MinimapCluster", "MiniMap" },
	{ "MinimapZoneTextButton", "MiniMap Zone Text" },
	{ "MinimapZoomIn", "MiniMap Zoom In Button" },
	{ "MinimapZoomOut", "MiniMap Zoom Out Button" },
	{ "MiniMapMailFrame", "MiniMap Mail Notification" },
	{ "MiniMapTrackingFrame", "MiniMap Tracking" },
	{ "MiniMapMeetingStoneFrame", "MiniMap Meeting Stone" },
	{ "MiniMapBattlefieldFrame", "MiniMap Battlefield" },
	{ "GameTimeFrame", "MiniMap Day-Night Clock" },

	{ "Separator", "**** Battle Grounds Elements ****" },
	{ "WorldStateAlwaysUpFrame", "Flags Frame"},
	{ "AlwaysUpFrame1", "Alliance Flag"},
	{ "AlwaysUpFrame2", "Horde Flag"},

	{ "Separator", "**** Dice Roll Frames ****" },
	{ "GroupLootFrame1", "Dice Roll Frame 1" },
	{ "GroupLootFrame2", "Dice Roll Frame 2" },
	{ "GroupLootFrame3", "Dice Roll Frame 3" },
	{ "GroupLootFrame4", "Dice Roll Frame 4" },

	{ "Separator", "**** Miscellaneous Screen Items ****" },
	{ "StaticPopup1", "Static Popup Frame" },
	{ "UIErrorsFrame", "UI Errors Frame" },
	{ "CastingBarFrame", "Casting Bar" },
	{ "BuffFrame", "Buff Window" },
	{ "TemporaryEnchantFrame", "Item buff/Debuff Windows" },
	{ "TooltipMover", "Tooltip" },
	{ "ItemRefTooltip", "Chat Link Tooltip" },
	{ "FramerateMover", "Framerate" },
	{ "DurabilityFrame", "Durability Damage Portrait" },
	{ "QuestWatchFrame", "Quest Tracker" },
	{ "QuestTimerFrame", "Quest Timer" },
	{ "ComboFrame", "Rogue Combo point counter" },
	{ "MirrorTimer1", "Breath/Fatigue Bar" },
	{ "ChatFrameEditBox", "Chat Edit Box" },

	{ "Separator", "**** General Info Panel Placement ****" },
	{ "UIPanelMover1", "Info Panel 1" },
	{ "UIPanelMover2", "Info Panel 2" },

	{ "Separator", "**** Specific Info Panels ****" },
	{ "CharacterFrame", "Character / Pet / Reputation / Skills" },
	{ "TradeSkillFrame", "Trade Skills" },
	{ "CraftFrame", "Crafting (Enchanting / Beast Training)" },
	{ "InspectFrame", "Inspect View" },
	{ "SpellBookFrame", "Spell Book" },
	{ "LootFrame", "Looting Window" },
	{ "TaxiFrame", "Flight Paths" },
	{ "QuestLogFrame", "Quest Log" },
	{ "QuestFrame", "Quest Dialog" },
	{ "GossipFrame", "Gossip (NPC Dialog)" },
	{ "MerchantFrame", "Merchant Inventory" },
	{ "ClassTrainerFrame", "Trainer" },
	{ "TradeFrame", "Trade Window" },
	{ "FriendsFrame", "Friends / Who / Guild / Raid" },
	{ "MacroFrame", "Macros" },
	{ "MailFrame", "Mailbox" },
	{ "OpenMailFrame", "Open Mail" },
	{ "TalentFrame", "Talent Tree" },
	{ "PetStableFrame", "Pet Stable" },
	{ "AuctionFrame", "Auction House" },
	{ "DressUpFrame", "Dressing Room" },
	{ "GameMenuFrame", "Game Menu" },
	{ "HelpFrame", "GM Help" },
}

------------------------------------------------
-- Small helpers
------------------------------------------------

local function IsFrameObject( f )
	return type( f ) == "table" and type( f.GetObjectType ) == "function" and type( f.GetLeft ) == "function";
end
MoveAnything_IsFrameObject = IsFrameObject;

-- Size of the screen in UIParent units. UIParent:GetWidth() / GetHeight() can't be trusted: on
-- 1.12 clients they can keep reporting the size at UI scale 1 (e.g. 1366 x 768) after the UI
-- scale changes (pfUI does that). The UI is always 768 units tall at an effective scale of 1,
-- so the height follows from UIParent's effective scale; the aspect ratio is still right.
function MoveAnything_ScreenSize()
	local w, h = UIParent:GetWidth(), UIParent:GetHeight();
	local s = UIParent:GetEffectiveScale();
	if( not s or s <= 0 or not w or not h or h <= 0 ) then return w, h; end
	local H = 768 / s;
	return w / h * H, H;
end

-- true for MoveAnything+'s own windows, movers and overlays (and anything inside them)
function MoveAnything_IsOwnFrame( f )
	local guard = 0;
	while( f and guard < 30 ) do
		if( f.MAInternal ) then return true; end
		local name = f.GetName and f:GetName();
		if( name and ( string.find( name, "^MAMove%d" ) or string.find( name, "^MoveAnything" ) or string.find( name, "^MAOptions" ) ) ) then
			return true;
		end
		f = f.GetParent and f:GetParent();
		guard = guard + 1;
	end
	return false;
end

function MoveAnything_GetFrame( name )
	if( type( name ) ~= "string" or name == "" ) then return nil; end
	local f = getglobal( name );
	if( IsFrameObject( f ) ) then return f; end
	return nil;
end

local function Round( v, places )
	local m = 1;
	if( places ) then
		for i = 1, places do m = m * 10; end
	end
	if( v >= 0 ) then
		return math.floor( v * m + 0.5 ) / m;
	end
	return -math.floor( -v * m + 0.5 ) / m;
end
MoveAnything_Round = Round;

local function CopyTable( t )
	if( type( t ) ~= "table" ) then return t; end
	local c = {};
	for k, v in pairs( t ) do
		c[k] = CopyTable( v );
	end
	return c;
end
MoveAnything_CopyTable = CopyTable;

-- tiny scheduler so we don't need an OnUpdate trick per feature
local MA_Timers = {};
local MA_TimerFrame = CreateFrame( "Frame", "MoveAnythingTimerFrame" );
MA_TimerFrame:Hide();
MA_TimerFrame:SetScript( "OnUpdate", function()
	local now = GetTime();
	local any = false;
	for i = table.getn( MA_Timers ), 1, -1 do
		local t = MA_Timers[i];
		if( now >= t.at ) then
			table.remove( MA_Timers, i );
			t.func();
		else
			any = true;
		end
	end
	if( not any and table.getn( MA_Timers ) == 0 ) then this:Hide(); end
end);

function MoveAnything_After( seconds, func )
	table.insert( MA_Timers, { at = GetTime() + seconds, func = func } );
	MA_TimerFrame:Show();
end

function MAGetParent( frame )
	if ( not frame or not frame.GetParent ) then return; end
	if( frame:GetParent() == nil ) then
		return UIParent;
	end
	return frame:GetParent();
end

function MAGetScale( frame, effective )
	if( not frame or frame:GetScale() == nil ) then
		return 1;
	end
	if ( effective ) then
		return frame:GetEffectiveScale();
	else
		return frame:GetScale();
	end
end

function MoveAnything_ScaleAllowed( frameName )
	if( MoveAnything_NoScale[ frameName ] or MoveAnything_ScaleWH[ frameName ] ) then
		return false;
	end
	return true;
end

------------------------------------------------
-- Geometry
--   "visual" coordinates are in UIParent units, measured from UIParent's bottom-left.
------------------------------------------------

MoveAnything_Points = { "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" };
MoveAnything_Stratas = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" };

local PointFactors = {
	TOPLEFT     = { 0,   1   }, TOP    = { 0.5, 1   }, TOPRIGHT    = { 1, 1   },
	LEFT        = { 0,   0.5 }, CENTER = { 0.5, 0.5 }, RIGHT       = { 1, 0.5 },
	BOTTOMLEFT  = { 0,   0   }, BOTTOM = { 0.5, 0   }, BOTTOMRIGHT = { 1, 0   },
};

function MoveAnything_PointFactors( point )
	local f = PointFactors[ point or "BOTTOMLEFT" ] or PointFactors.BOTTOMLEFT;
	return f[1], f[2];
end

function MoveAnything_IsValidPoint( point )
	return point ~= nil and PointFactors[ point ] ~= nil;
end

-- The size a frame is really drawn at, in its own units. GetWidth() / GetHeight() return the
-- frame's own stored size, which is wrong for frames stretched by two or more anchors (e.g.
-- SetAllPoints( UIParent )); the edges are what's actually on screen.
function MoveAnything_RealSize( f )
	local w, h = f:GetWidth(), f:GetHeight();
	local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom();
	if( l and r and r >= l ) then w = r - l; end
	if( t and b and t >= b ) then h = t - b; end
	return w, h, f:GetEffectiveScale();
end

-- returns left, bottom, width, height of a frame in UIParent units (nil if it has no position)
function MoveAnything_GetVisualRect( f )
	if( not f ) then return nil; end
	local l, b = f:GetLeft(), f:GetBottom();
	if( not l or not b ) then return nil; end
	local w, h, es = MoveAnything_RealSize( f );
	if( not w or not h or not es ) then return nil; end
	local s = es / UIParent:GetEffectiveScale();
	return l * s, b * s, w * s, h * s;
end

-- Offsets (in the frame's own coordinate space, which is what SetPoint expects) that put the
-- frame's visual bottom-left corner at (vl, vb) when anchored point -> rel:relPoint.
function MoveAnything_ComputeOffsets( frame, point, rel, relPoint, vl, vb )
	local ui = UIParent:GetEffectiveScale();
	local fs = frame:GetEffectiveScale();
	local fx, fy = MoveAnything_PointFactors( point );
	local fw, fh = MoveAnything_RealSize( frame );
	local px = vl * ui / fs + fw * fx;
	local py = vb * ui / fs + fh * fy;

	local rl, rb = rel:GetLeft(), rel:GetBottom();
	if( not rl or not rb ) then
		rel = UIParent;
		rl, rb = 0, 0;
	end
	local rs = rel:GetEffectiveScale() / fs;
	local rfx, rfy = MoveAnything_PointFactors( relPoint );
	-- the edges, not GetWidth(): UIParent reports its scale-1 size (1365 x 768) on this client
	local rw, rh = MoveAnything_RealSize( rel );
	local rx = ( rl + rw * rfx ) * rs;
	local ry = ( rb + rh * rfy ) * rs;
	return Round( px - rx, 2 ), Round( py - ry, 2 );
end

-- is 'other' the frame itself or one of its descendants? (anchoring to those would loop)
local function IsSelfOrChild( frame, other )
	local p = other;
	local guard = 0;
	while( p and guard < 50 ) do
		if( p == frame ) then return true; end
		p = p:GetParent();
		guard = guard + 1;
	end
	return false;
end
MoveAnything_IsSelfOrChild = IsSelfOrChild;

function MoveAnything_GetRelativeFrame( frame, opt )
	if( opt and opt.relTo ) then
		local r = MoveAnything_GetFrame( opt.relTo );
		if( r and not IsSelfOrChild( frame, r ) ) then return r; end
	end
	if( MoveAnything_DetachFromParent[ frame:GetName() ] ) then
		return UIParent;
	end
	return MAGetParent( frame ) or UIParent;
end

local function RawClearAllPoints( frame )
	if( frame.HiddenClearAllPoints ) then frame:HiddenClearAllPoints(); else frame:ClearAllPoints(); end
end
local function RawSetPoint( frame, point, rel, relPoint, x, y )
	if( frame.HiddenSetPoint ) then
		frame:HiddenSetPoint( point, rel, relPoint, x, y );
	else
		frame:SetPoint( point, rel, relPoint, x, y );
	end
end
local function RawSetScale( frame, s )
	if( frame.HiddenSetScale ) then frame:HiddenSetScale( s ); else frame:SetScale( s ); end
end
MoveAnything_RawClearAllPoints = RawClearAllPoints;
MoveAnything_RawSetPoint = RawSetPoint;
MoveAnything_RawSetScale = RawSetScale;

-- anchor the frame according to its saved options
function MoveAnything_ApplyPosition( frame, opt )
	if( not opt or not opt.x or not opt.y ) then return; end
	local point = opt.point or "BOTTOMLEFT";
	local relPoint = opt.relPoint or point;
	local rel = MoveAnything_GetRelativeFrame( frame, opt );
	RawClearAllPoints( frame );
	RawSetPoint( frame, point, rel, relPoint, opt.x, opt.y );
end

-- store the frame's current on-screen position into opt (using opt's anchor settings)
function MoveAnything_SavePosition( frame, opt )
	local vl, vb = MoveAnything_GetVisualRect( frame );
	if( not vl or not opt ) then return; end
	local point = opt.point or "BOTTOMLEFT";
	local relPoint = opt.relPoint or point;
	local rel = MoveAnything_GetRelativeFrame( frame, opt );
	opt.x, opt.y = MoveAnything_ComputeOffsets( frame, point, rel, relPoint, vl, vb );
end

-- old (pre 2.0) helper, still used by legacy callers
function MoveAnything_GetRelativeBottomLeft( tagFrame )
	local parent = MAGetParent( tagFrame );
	local x, y = tagFrame:GetLeft(), tagFrame:GetBottom();
	if( not x or not y or not parent:GetLeft() ) then return x, y; end
	local ratio = parent:GetEffectiveScale() / tagFrame:GetEffectiveScale();
	return x - parent:GetLeft() * ratio, y - parent:GetBottom() * ratio;
end

------------------------------------------------
-- Settings / profiles
------------------------------------------------

function MoveAnything_CurrentSettingsName()
	local settingname = "default";
	if( MoveAnything_UseCharacterSettings ) then
		settingname = GetCVar( "realmName" ).." "..UnitName( "player" );
	end
	return settingname;
end

function MoveAnything_CopySettings( fromName, toName )
	if( fromName == toName ) then return; end
	if( MoveAnything_CharacterSettings[fromName] == nil ) then return; end
	MoveAnything_CharacterSettings[toName] = CopyTable( MoveAnything_CharacterSettings[fromName] );
	MoveAnything_FrameOptions = MoveAnything_CharacterSettings[MoveAnything_CurrentSettingsName()];
	MoveAnything_RefreshPositions();
end

function MoveAnything_Init()
	if( MoveAnything_InitRun ) then
		return;
	end
	if( type( MoveAnything_Settings ) ~= "table" ) then MoveAnything_Settings = {}; end
	if( type( MoveAnything_CharacterSettings ) ~= "table" ) then MoveAnything_CharacterSettings = {}; end
	if( type( MoveAnything_CustomFrames ) ~= "table" ) then MoveAnything_CustomFrames = {}; end

	MoveAnything_AddDefaultFrames();

	-- update settings from very old versions
	if( MoveAnything_FrameOptions ~= nil ) then
		MoveAnything_CharacterSettings["default"] = MoveAnything_FrameOptions;
		MoveAnything_FrameOptions = nil;
	end

	local settingname = MoveAnything_CurrentSettingsName();
	if( MoveAnything_CharacterSettings[settingname] == nil ) then
		MoveAnything_CharacterSettings[settingname] = {};
	end
	MoveAnything_FrameOptions = MoveAnything_CharacterSettings[settingname];

	-- drop broken entries left behind by older versions
	for name, opt in pairs( MoveAnything_FrameOptions ) do
		if( type( opt ) ~= "table" ) then
			MoveAnything_FrameOptions[name] = nil;
		else
			opt.name = name;
		end
	end

	-- now add all the custom frames
	local hadSeparator = false;
	for i, v in ipairs( MoveAnything_CustomFrames ) do
		if( v.name and not MoveAnything_FindFrame( v.name ) ) then
			if( not hadSeparator ) then
				MoveAnything_AddSeparator( "**** Custom Frames ****", true );
				hadSeparator = true;
			end
			-- pass true for isDefault, so it doesn't get re-added to the custom list
			MoveAnything_AddFrameToMovableList( v.name, v.helpfulName or v.helpfulname, true );
		end
	end

	MoveAnything_InitRun = true;

	MoveAnything_RefreshPositions();
end

function MoveAnything_AddPredefinedFrames( frameList )
	for i, val in ipairs( frameList ) do
		if( val[1] ) then
			if( val[1] == "Separator" ) then
				MoveAnything_AddSeparator( val[2], true );
			else
				MoveAnything_AddFrameToMovableList( val[1], val[2], true );
			end
		end
	end
end

function MoveAnything_AddDefaultFrames()
	MoveAnything_AddPredefinedFrames( MoveAnything_DefaultFrameList );
	if( MoveAnything_PredefinedCustomFrameList ) then
		MoveAnything_AddPredefinedFrames( MoveAnything_PredefinedCustomFrameList );
	end
end

function MoveAnything_GetFrameCount()
	return table.getn( MoveAnything_Frames );
end

function MoveAnything_ClearFrameOptions( frameName )
	MoveAnything_FrameOptions[frameName] = nil;
	MoveAnything_RemoveIfCustom( frameName );
end

function MoveAnything_FindFrameOptions( frameName, why )
	if( MoveAnything_FrameOptions == nil or frameName == nil ) then
		return;
	end
	return MoveAnything_FrameOptions[frameName];
end

-- get (or create) the options table for a frame
function MoveAnything_GetOptions( frameName )
	if( not MoveAnything_FrameOptions or not frameName ) then return nil; end
	local opt = MoveAnything_FrameOptions[frameName];
	if( not opt ) then
		opt = { name = frameName, movable = false, hidden = false };
		MoveAnything_FrameOptions[frameName] = opt;
	end
	return opt;
end

function MoveAnything_FindFrame( frameName )
	for i, v in ipairs( MoveAnything_Frames ) do
		if( v.name == frameName ) then
			return v;
		end
	end
	return nil;
end

function MoveAnything_RemoveIfCustom( frameName )
	local removed = false;
	for i, v in ipairs( MoveAnything_CustomFrames ) do
		if( v.name == frameName ) then
			table.remove( MoveAnything_CustomFrames, i );
			removed = true;
			break;
		end
	end
	if( removed ) then
		for i, v in ipairs( MoveAnything_Frames ) do
			if( v.name == frameName ) then
				table.remove( MoveAnything_Frames, i );
				break;
			end
		end
	end
end

------------------------------------------------
-- Hooking: block other code from moving / showing frames we control
------------------------------------------------

function MoveAnything_HiddenShow( this )
	this.MAWantsToBeVisible = true;
end

function MoveAnything_HiddenHide( this )
	this.MAWantsToBeVisible = false;
end

function MoveAnything_HiddenIsVisible( this )
	return this.MAWantsToBeVisible;
end

function MoveAnything_PreventExternalVisibility( frame )
	if( not frame ) then return; end
	-- already blocked: don't overwrite the saved originals with our own stubs
	if( not frame.HiddenShow ) then
		-- IsShown, not IsVisible: a frame inside a closed window is shown but not visible, and
		-- must still come back when it is unhidden
		frame.MAWantsToBeVisible = frame:IsShown();
		frame:Hide();
		frame.HiddenShow = frame.Show;
		frame.HiddenHide = frame.Hide;
		frame.HiddenIsVisible = frame.IsVisible;
		frame.Show = MoveAnything_HiddenShow;
		frame.Hide = MoveAnything_HiddenHide;
		frame.IsVisible = MoveAnything_HiddenIsVisible;
	end
	if( frame.attachedChildren ) then
		for i, val in ipairs( frame.attachedChildren ) do
			MoveAnything_PreventExternalVisibility( val );
		end
	end
end

function MoveAnything_AllowExternalVisibility( frame )
	if( not frame ) then return; end
	if( frame.HiddenShow ) then
		frame.Show = frame.HiddenShow;
		frame.Hide = frame.HiddenHide;
		frame.IsVisible = frame.HiddenIsVisible;
		frame.HiddenShow = nil;
		frame.HiddenHide = nil;
		frame.HiddenIsVisible = nil;
		if( frame.MAWantsToBeVisible ) then
			frame.MAWantsToBeVisible = nil;
			frame:Show();
		end
	end
	if( frame.attachedChildren ) then
		for i, val in ipairs( frame.attachedChildren ) do
			MoveAnything_AllowExternalVisibility( val );
		end
	end
end

local function NOOP() end

function MoveAnything_PreventExternalMovement( frame )
	if( not frame ) then return; end
	if( frame.HiddenSetPoint == nil ) then
		frame.HiddenSetPoint = frame.SetPoint;
		frame.SetPoint = NOOP;
	end
	if( frame.HiddenSetAllPoints == nil ) then
		frame.HiddenSetAllPoints = frame.SetAllPoints;
		frame.SetAllPoints = NOOP;
	end
	if( frame.HiddenClearAllPoints == nil ) then
		frame.HiddenClearAllPoints = frame.ClearAllPoints;
		frame.ClearAllPoints = NOOP;
	end
	if( frame.HiddenSetScale == nil ) then
		frame.HiddenSetScale = frame.SetScale;
		frame.SetScale = NOOP;
	end
	if( frame.attachedChildren ) then
		for i, val in ipairs( frame.attachedChildren ) do
			MoveAnything_PreventExternalMovement( val );
		end
	end
end

function MoveAnything_AllowExternalMovement( frame )
	if( not frame ) then return; end
	if( frame.HiddenSetPoint ) then
		frame.SetPoint = frame.HiddenSetPoint;
		frame.HiddenSetPoint = nil;
	end
	if( frame.HiddenSetAllPoints ) then
		frame.SetAllPoints = frame.HiddenSetAllPoints;
		frame.HiddenSetAllPoints = nil;
	end
	if( frame.HiddenClearAllPoints ) then
		frame.ClearAllPoints = frame.HiddenClearAllPoints;
		frame.HiddenClearAllPoints = nil;
	end
	if( frame.HiddenSetScale ) then
		frame.SetScale = frame.HiddenSetScale;
		frame.HiddenSetScale = nil;
	end
	if( frame.attachedChildren ) then
		for i, val in ipairs( frame.attachedChildren ) do
			MoveAnything_AllowExternalMovement( val );
		end
	end
end

-- remember how the frame looked before we touched it, so Reset can put it back exactly
local function CaptureOriginals( frame )
	if( frame.MAOriginalsCaptured ) then return; end
	frame.MAOriginalsCaptured = true;
	frame.MAOrigParent = frame:GetParent();
	frame.MAOrigAlpha = frame:GetAlpha();
	if( frame.GetFrameStrata ) then frame.MAOrigStrata = frame:GetFrameStrata(); end
	if( frame.GetNumPoints and frame.GetPoint ) then
		frame.MAOrigPoints = {};
		for i = 1, frame:GetNumPoints() do
			local p, r, rp, x, y = frame:GetPoint( i );
			if( p ) then
				table.insert( frame.MAOrigPoints, { p, r, rp, x, y } );
			end
		end
	end
	-- A frame stretched by several anchors shrinks to its stored size once it is anchored by a
	-- single point, so give it the size it is actually drawn at. Reset puts the stored size back.
	frame.MAOrigWidth, frame.MAOrigHeight = frame:GetWidth(), frame:GetHeight();
	if( frame.MAOrigPoints and table.getn( frame.MAOrigPoints ) > 1 ) then
		local w, h = MoveAnything_RealSize( frame );
		-- Before its first layout (at login) a frame has no edges, and one made with setAllPoints has
		-- no stored size either. Use the size of what it's stretched over: at size 0 the frame and
		-- everything in it would vanish.
		local over = frame.MAOrigPoints[1][2];
		if( not IsFrameObject( over ) ) then over = MAGetParent( frame ); end
		if( not w or w <= 0 ) then w = MoveAnything_RealSize( over ); end
		if( not h or h <= 0 ) then
			local ow, oh = MoveAnything_RealSize( over );
			h = oh;
		end
		-- always set it, even if GetWidth() already returns this: that can be the stretched size
		if( w and w > 0 ) then frame:SetWidth( w ); end
		if( h and h > 0 ) then frame:SetHeight( h ); end
	end
end

function MoveAnything_HookFrame( frameName )
	local frame = MoveAnything_GetFrame( frameName );
	if( not frame ) then return; end

	CaptureOriginals( frame );

	if( not MoveAnything_IsFrameHooked( frameName ) ) then
		local opt = MoveAnything_GetOptions( frameName );
		if( not opt.originalScale and not opt.originalWidth ) then
			opt.originalLeft, opt.originalBottom = MoveAnything_GetRelativeBottomLeft( frame );
			if( MoveAnything_ScaleWH[ frameName ] ) then
				opt.originalWidth = frame:GetWidth();
				opt.originalHeight = frame:GetHeight();
				opt.originalScale = nil;
			else
				opt.originalWidth = nil;
				opt.originalHeight = nil;
				opt.originalScale = MAGetScale( frame );
			end
		end
	end
	if( UIPanelWindows[frameName] ) then
		local left = GetLeftFrame();
		local center = GetCenterFrame();

		if( frame == left ) then
			UIParent.left = nil;
			if( center ) then
				MovePanelToLeft();
			end
		elseif( frame == center and left ) then
			UIParent.center = nil;
		end
		local opt = MoveAnything_GetOptions( frameName );
		if( opt ) then
			opt.UIPanelWindows = UIPanelWindows[frameName];
		end
		UIPanelWindows[frameName] = nil;
	end
	if( frame.OnMoveAnythingHook and not frame.MAHookRan ) then
		frame.MAHookRan = true;
		frame.OnMoveAnythingHook( frame );
	end
	MoveAnything_PreventExternalMovement( frame );
end

function MoveAnything_IsFrameHooked( frameName )
	if( frameName == nil ) then return; end
	local opt = MoveAnything_FindFrameOptions( frameName );
	if( opt ) then
		if( opt.movable or opt.hidden ) then
			return true;
		end
	end
	return false;
end

function MoveAnything_IsFrameHidden( frameName )
	if( frameName == nil ) then return; end
	local opt = MoveAnything_FindFrameOptions( frameName );
	if( opt and opt.hidden ) then
		return true;
	end
	return false;
end

function MoveAnything_IsModified( frameName )
	local opt = MoveAnything_FindFrameOptions( frameName );
	return opt ~= nil and ( opt.movable or opt.hidden ) and true or false;
end

------------------------------------------------
-- Parts of Blizzard frames
--   The border, texts and bars of many stock frames are separate child frames, for example
--   TargetFrameTextureFrame, which covers all of TargetFrame. Picking one by accident tears the
--   frame apart, so the frame finder resolves such parts to the frame they belong to.
------------------------------------------------

-- only plain frames and bars can be parts; buttons, models and scroll frames are frames of their own
local PART_TYPES = { Frame = true, StatusBar = true };

local stockFrames;
local function IsStockFrame( name )
	if( not stockFrames ) then
		stockFrames = { TargetofTargetFrame = true };
		for i, e in ipairs( MoveAnything_DefaultFrameList ) do
			if( e[1] ~= "Separator" ) then stockFrames[ e[1] ] = true; end
		end
	end
	return stockFrames[ name ];
end

-- frames people place separately: everything in the default list, buttons, cast bars, buffs, debuffs
local function StandsAlone( frame, name )
	return IsStockFrame( name ) or not PART_TYPES[ frame:GetObjectType() ]
		or string.find( name, "Cast[ing]*Bar$" ) or string.find( name, "[Bb]uff%d+$" );
end

-- The frame that 'frame' is only a part of, or nil if it is a frame of its own. Only looks inside
-- the Blizzard frames of the default list, and a part's name must start like its owner's
-- (TargetFrame -> "Target..."), so frames that other addons attach stay separate.
function MoveAnything_PartOwner( frame )
	local name = frame and frame:GetName();
	if( not name or StandsAlone( frame, name ) ) then return nil; end
	local owner;
	local p = frame.MAOrigParent or frame:GetParent();
	local guard = 0;
	while( p and guard < 30 ) do
		local pname = p:GetName();
		if( pname ) then
			if( not owner and StandsAlone( p, pname ) ) then
				local prefix = string.gsub( pname, "Frame$", "" );
				if( string.sub( name, 1, string.len( prefix ) ) ~= prefix ) then return nil; end
				owner = p;
			end
			if( IsStockFrame( pname ) ) then return owner; end
		end
		p = p:GetParent();
		guard = guard + 1;
	end
	return nil;
end

-- every part of a Blizzard frame that the current profile hides or moves:
-- { { name =, owner =, hidden = true / false }, ... }
function MoveAnything_ChangedParts()
	local list = {};
	for name, opt in pairs( MoveAnything_FrameOptions or {} ) do
		if( type( opt ) == "table" and ( opt.hidden or opt.movable ) ) then
			local owner = MoveAnything_PartOwner( MoveAnything_GetFrame( name ) );
			if( owner ) then
				table.insert( list, { name = name, owner = owner:GetName(), hidden = opt.hidden and true or false } );
			end
		end
	end
	table.sort( list, function( a, b ) return a.name < b.name; end );
	return list;
end

-- only the hidden ones
function MoveAnything_HiddenParts()
	local list = {};
	for i, part in ipairs( MoveAnything_ChangedParts() ) do
		if( part.hidden ) then table.insert( list, part ); end
	end
	return list;
end

-- tell the user that the frame they just hid / moved by name is only a part of another one
function MoveAnything_NotePart( name, verb )
	local owner = MoveAnything_PartOwner( MoveAnything_GetFrame( name ) );
	if( not owner ) then return; end
	local text = "|cffffff00"..name.."|r is only a part of |cffffff00"..owner:GetName().."|r.";
	if( verb == "hide" ) then
		text = text.." |cffffff00/move show "..name.."|r brings it back.";
		local opt = MoveAnything_FindFrameOptions( name );
		if( opt ) then opt.partNoted = true; end
	else
		text = text.." |cffffff00/move "..owner:GetName().."|r moves the whole frame.";
	end
	MA_Print( text );
end

-- after login: mention changed parts once each. They may be changed on purpose, so nothing is changed.
function MoveAnything_AnnounceChangedParts()
	local names;
	for i, part in ipairs( MoveAnything_ChangedParts() ) do
		local opt = MoveAnything_FindFrameOptions( part.name );
		if( not opt.partNoted ) then
			opt.partNoted = true;
			names = ( names and names..", " or "" )..part.name;
		end
	end
	if( names ) then
		MA_Print( "Your layout hides or moves part of a Blizzard frame: |cffffff00"..names.."|r. If you didn't mean to, type |cffffff00/move parts reset|r to put it back." );
	end
end

-- /move parts [show|reset [frame]]
local function PartsCommand( action, which )
	action = action and string.lower( action );
	local parts = MoveAnything_ChangedParts();
	if( action == "reset" ) then
		local count = 0;
		for i, part in ipairs( parts ) do
			if( not which or which == part.name or which == part.owner ) then
				MoveAnything_ResetFrameOptions( part.name );
				MA_Print( "Put "..part.name.." back." );
				count = count + 1;
			end
		end
		if( count == 0 ) then MA_Print( "No hidden or moved parts to put back." ); end
		return;
	end
	if( action == "show" ) then
		parts = MoveAnything_HiddenParts();
		local count = 0;
		for i, part in ipairs( parts ) do
			if( not which or which == part.name or which == part.owner ) then
				MoveAnything_ShowFrame( MoveAnything_GetFrame( part.name ) );
				MA_Print( "Brought back "..part.name.."." );
				count = count + 1;
			end
		end
		if( count == 0 ) then MA_Print( "No hidden parts to bring back." ); end
		if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
		return;
	end
	if( table.getn( parts ) == 0 ) then
		MA_Print( "No parts of Blizzard frames are hidden or moved." );
		return;
	end
	MA_Print( "Changed parts of Blizzard frames:" );
	for i, part in ipairs( parts ) do
		DEFAULT_CHAT_FRAME:AddMessage( "  "..part.name.." |cff888888(part of "..part.owner..")|r "..( part.hidden and "|cffff5555hidden|r" or "|cff33ff99moved|r" ) );
	end
	DEFAULT_CHAT_FRAME:AddMessage( "  |cffffff00/move parts reset|r puts them all back, |cffffff00/move parts reset <frame>|r just one. |cffffff00/move parts show|r only unhides." );
end

------------------------------------------------
-- Applying everything we store for a frame
------------------------------------------------

local function ForFrameAndChildren( frame, func )
	func( frame );
	if( frame.attachedChildren ) then
		for i, v in ipairs( frame.attachedChildren ) do
			func( v );
		end
	end
end

function MoveAnything_ApplyParent( frame, opt )
	if( not opt.parent ) then return; end
	local p = MoveAnything_GetFrame( opt.parent );
	if( p and not IsSelfOrChild( frame, p ) and frame:GetParent() ~= p ) then
		frame:SetParent( p );
	end
end

function MoveAnything_ApplyScale( frame, opt )
	local name = frame:GetName();
	if( opt.scale and MoveAnything_ScaleAllowed( name ) ) then
		ForFrameAndChildren( frame, function( f ) RawSetScale( f, opt.scale ); end );
	end
	if( MoveAnything_ScaleWH[ name ] and opt.width and opt.height and not opt.hidden ) then
		frame:SetWidth( opt.width );
		frame:SetHeight( opt.height );
	end
end

function MoveAnything_ApplyLook( frame, opt )
	if( opt.alpha ) then
		ForFrameAndChildren( frame, function( f ) f:SetAlpha( opt.alpha ); end );
	end
	if( opt.strata and frame.SetFrameStrata ) then
		frame:SetFrameStrata( opt.strata );
	end
end

-- full apply: parent -> scale -> position -> alpha / strata
function MoveAnything_ApplyFrame( frame, opt )
	if( not frame or not opt or not opt.movable ) then return; end
	MoveAnything_ApplyParent( frame, opt );
	MoveAnything_ApplyScale( frame, opt );
	MoveAnything_ApplyPosition( frame, opt );
	MoveAnything_ApplyLook( frame, opt );
end

function MoveAnything_RefreshPositions()
	if( not MoveAnything_InitRun or not MoveAnything_FrameOptions ) then
		return;
	end

	for name, opt in pairs( MoveAnything_FrameOptions ) do
		local frame = MoveAnything_GetFrame( name );
		if( frame and type( opt ) == "table" ) then
			opt.name = name;
			if( opt.movable or opt.hidden ) then
				MoveAnything_HookFrame( name );
			end
			-- never fight an active mover
			if( opt.movable and not MoveAnything_FindMAFrame( name ) ) then
				MoveAnything_ApplyFrame( frame, opt );
			end
			if( opt.hidden ) then
				MoveAnything_HideFrame( frame );
			end
		end
	end
	if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
end

------------------------------------------------
-- The movable list
------------------------------------------------

function MoveAnything_AddFrameToMovableList( frameName, helpfulName, isDefault )
	if( not frameName ) then return; end
	if( not MoveAnything_FindFrame( frameName ) ) then
		local listOptions = {};
		listOptions.name = frameName;
		listOptions.helpfulName = helpfulName or frameName;
		table.insert( MoveAnything_Frames, listOptions );
		-- if this is not a built-in default frame, we also need to add it to CustomFrames
		if( not isDefault ) then
			table.insert( MoveAnything_CustomFrames, { name = frameName, helpfulName = listOptions.helpfulName } );
		end
		if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
	end
end

function MoveAnything_AddSeparator( separatorText, isDefault )
	local listOptions = {};
	listOptions.name = nil;
	listOptions.helpfulName = separatorText;
	table.insert( MoveAnything_Frames, listOptions );
	if( not isDefault ) then
		table.insert( MoveAnything_CustomFrames, listOptions );
	end
	if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
end

------------------------------------------------
-- Movers
------------------------------------------------

function MoveAnything_GetMover( i )
	local m = MoveAnything_Movers[i];
	if( not m ) then
		m = getglobal( "MoveAnything"..i );
		if( not m ) then
			m = CreateFrame( "Frame", "MoveAnything"..i, UIParent, "MoveAnythingTemplate" );
		end
		m:SetID( i );
		m.MAInternal = true;
		MoveAnything_Movers[i] = m;
		if( MoveAnything_SkinMover ) then MoveAnything_SkinMover( m ); end
	end
	return m;
end

function MoveAnything_GetMoverCount()
	return table.getn( MoveAnything_Movers );
end

function MoveAnything_FindMAFrame( moveFrameName )
	local target = MoveAnything_GetFrame( moveFrameName );
	if( not target ) then return nil; end
	for i, m in ipairs( MoveAnything_Movers ) do
		if( m:IsVisible() and m.tagged == target ) then
			return m;
		end
	end
	return nil;
end

function MoveAnything_FindAvailableFrame()
	for i, m in ipairs( MoveAnything_Movers ) do
		if( not m:IsVisible() and not m.tagged ) then
			return m;
		end
	end
	local n = table.getn( MoveAnything_Movers );
	if( n < MOVEANYTHING_MOVEATONETIME ) then
		return MoveAnything_GetMover( n + 1 );
	end
	return nil;
end

function MoveAnything_GetActiveMovers()
	local list = {};
	for i, m in ipairs( MoveAnything_Movers ) do
		if( m:IsVisible() and m.tagged ) then
			table.insert( list, m );
		end
	end
	return list;
end

function MoveAnything_GetCurrentMover()
	local m = MoveAnything_Movers[ CurrentMover ];
	if( m and m:IsVisible() and m.tagged ) then return m; end
	return nil;
end

function MoveAnything_SizingAnchor( button )
	local s, e = string.find( button:GetName(), "Resize_" );
	local anchorto = string.sub( button:GetName(), e + 1 );
	local anchor;

	if( anchorto == "LEFT" ) then anchor = "RIGHT";
	elseif( anchorto == "RIGHT" ) then anchor = "LEFT";
	elseif( anchorto == "TOP" ) then anchor = "BOTTOM";
	elseif( anchorto == "BOTTOM" ) then anchor = "TOP";
	end

	return anchorto, anchor;
end

function MoveAnything_Move( moveFrameName, helpfulName )
	if( not moveFrameName or moveFrameName == "" ) then return; end
	local frame = MoveAnything_GetFrame( moveFrameName );

	if( MoveAnything_MoveOnlyWhenVisible[ moveFrameName ] ) then
		if( frame == nil or not frame:IsVisible() ) then
			Error( "That window may only be moved when it is visible" );
			return;
		end
	end

	local existing = MoveAnything_FindMAFrame( moveFrameName );
	if( existing ) then return existing; end

	if( frame == nil ) then
		Error( "\""..moveFrameName.."\" is not a valid frame name. Try |cffffff00/move find "..moveFrameName.."|r or |cffffff00/move pick|r." );
		return;
	end
	if( MoveAnything_NeverMove[ moveFrameName ] ) then
		Error( moveFrameName.." can't be moved." );
		return;
	end

	local mover = MoveAnything_FindAvailableFrame();
	if( mover == nil ) then
		Error( "You can only move "..MOVEANYTHING_MOVEATONETIME.." frames at once." );
		return;
	end

	MoveAnything_AddFrameToMovableList( moveFrameName, helpfulName );
	MoveAnything_HookFrame( moveFrameName );
	if( not MoveAnything_Attach( mover, frame ) ) then
		return;
	end
	if( frame.OnMoveAnythingPostAttach ) then
		frame.OnMoveAnythingPostAttach( frame );
	end
	if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
	return mover;
end

function MoveAnything_Attach( moveFrame, tagFrame )
	if( moveFrame.tagged ) then
		MoveAnything_Detach( moveFrame );
	end

	local name = tagFrame:GetName();
	local listOptions = MoveAnything_FindFrame( name );
	local opt = MoveAnything_GetOptions( name );
	moveFrame.helpfulName = ( listOptions and listOptions.helpfulName ) or name;

	if( tagFrame.OnBeginMove ) then
		if( not tagFrame:OnBeginMove() ) then
			if( not opt.movable and not opt.hidden ) then
				MoveAnything_AllowExternalMovement( tagFrame );
			end
			moveFrame:Hide();
			moveFrame.tagged = nil;
			return false;
		end
	end
	opt.movable = true;

	if( tagFrame:GetLeft() == nil ) then tagFrame:Show(); tagFrame:Hide(); end
	local l, b, w, h = MoveAnything_GetVisualRect( tagFrame );
	if( not l ) then
		-- the frame has never been laid out; start it in the middle of the screen
		local s = tagFrame:GetEffectiveScale() / UIParent:GetEffectiveScale();
		w = ( tagFrame:GetWidth() or 100 ) * s;
		h = ( tagFrame:GetHeight() or 100 ) * s;
		local SW, SH = MoveAnything_ScreenSize();
		l = ( SW - w ) / 2;
		b = ( SH - h ) / 2;
	end
	if( w < 8 ) then w = 8; end
	if( h < 8 ) then h = 8; end

	moveFrame.tagged = nil; -- so OnSizeChanged doesn't rescale while we lay the mover out
	moveFrame:ClearAllPoints();
	moveFrame:SetPoint( "BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b );
	moveFrame:SetWidth( w );
	moveFrame:SetHeight( h );
	moveFrame:SetFrameLevel( math.min( tagFrame:GetFrameLevel() + 1, 120 ) );

	RawClearAllPoints( tagFrame );
	RawSetPoint( tagFrame, "BOTTOMLEFT", moveFrame, "BOTTOMLEFT", 0, 0 );

	moveFrame.tagged = tagFrame;
	if( not opt.x or not opt.y ) then
		MoveAnything_SavePosition( tagFrame, opt );
	end

	moveFrame:Show();
	return true;
end

function MoveAnything_Detach( moveFrame )
	local tag = moveFrame.tagged;
	if( tag ) then
		local opt = MoveAnything_GetOptions( tag:GetName() );
		MoveAnything_SavePosition( tag, opt );
		moveFrame.tagged = nil;
		MoveAnything_ApplyPosition( tag, opt );
	end
	moveFrame.dragging = nil;
	moveFrame.tagged = nil;
	moveFrame:Hide();
end

-- re-lay the mover over its frame after the options changed underneath it
function MoveAnything_SyncMover( mover )
	local tag = mover and mover.tagged;
	if( not tag ) then return; end
	local opt = MoveAnything_GetOptions( tag:GetName() );
	mover.tagged = nil;
	MoveAnything_ApplyFrame( tag, opt );
	local l, b, w, h = MoveAnything_GetVisualRect( tag );
	if( l ) then
		mover:ClearAllPoints();
		mover:SetPoint( "BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b );
		mover:SetWidth( math.max( w, 8 ) );
		mover:SetHeight( math.max( h, 8 ) );
	end
	RawClearAllPoints( tag );
	RawSetPoint( tag, "BOTTOMLEFT", mover, "BOTTOMLEFT", 0, 0 );
	mover.tagged = tag;
	MoveAnything_UpdateMoverText( mover );
end

-- write the mover's position back into the options
function MoveAnything_UpdatePosition( moveFrame )
	if( not moveFrame or not moveFrame.tagged ) then return; end
	local tag = moveFrame.tagged;
	local opt = MoveAnything_GetOptions( tag:GetName() );
	MoveAnything_SavePosition( tag, opt );
	MoveAnything_UpdateMoverText( moveFrame );
	MoveAnything_UpdateMirror( tag:GetName() );
	if( MoveAnything_Inspector_Refresh ) then MoveAnything_Inspector_Refresh(); end
	return opt.x, opt.y, MoveAnything_GetRelativeFrame( tag, opt );
end

function MoveAnything_StopMoving( moveFrameName )
	local frame = MoveAnything_FindMAFrame( moveFrameName );
	if( frame ) then
		MoveAnything_Detach( frame );
		if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
	end
end

function MoveAnything_StopMovingAll()
	for i, m in ipairs( MoveAnything_GetActiveMovers() ) do
		MoveAnything_Detach( m );
	end
	if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
end

function MoveAnything_ToggleMove( moveFrameName )
	if( MoveAnything_FindMAFrame( moveFrameName ) ) then
		MoveAnything_StopMoving( moveFrameName );
	else
		MoveAnything_Move( moveFrameName );
	end
end

-- show movers for every frame that has been moved (an "edit mode")
function MoveAnything_UnlockAll()
	local count = 0;
	for name, opt in pairs( MoveAnything_FrameOptions ) do
		if( opt.movable and MoveAnything_GetFrame( name ) and not MoveAnything_MoveOnlyWhenVisible[ name ]
				and not MoveAnything_FindMAFrame( name ) and name ~= "MAOptions" and name ~= "MoveAnythingInspector" ) then
			if( MoveAnything_Move( name ) ) then count = count + 1; end
		end
	end
	MA_Print( "Unlocked "..count.." moved frame(s)." );
end

-- The visual position of a frame was decided (center, flip, mirror, picker...): move it there.
function MoveAnything_SetVisualPosition( frameOrName, vl, vb )
	local frame = frameOrName;
	if( type( frameOrName ) == "string" ) then frame = MoveAnything_GetFrame( frameOrName ); end
	if( not frame ) then return; end
	local name = frame:GetName();
	local mover = MoveAnything_FindMAFrame( name );
	if( mover ) then
		mover:ClearAllPoints();
		mover:SetPoint( "BOTTOMLEFT", UIParent, "BOTTOMLEFT", vl, vb );
		MoveAnything_UpdatePosition( mover );
		return;
	end
	MoveAnything_AddFrameToMovableList( name );
	MoveAnything_HookFrame( name );
	local opt = MoveAnything_GetOptions( name );
	opt.movable = true;
	local point = opt.point or "BOTTOMLEFT";
	opt.x, opt.y = MoveAnything_ComputeOffsets( frame, point, MoveAnything_GetRelativeFrame( frame, opt ), opt.relPoint or point, vl, vb );
	MoveAnything_ApplyPosition( frame, opt );
	MoveAnything_UpdateMirror( name );
end

------------------------------------------------
-- Anchors, reparenting, scale / alpha / strata
------------------------------------------------

-- make sure a frame is hooked and marked as moved, without opening a mover
local function EnsureControlled( name )
	local frame = MoveAnything_GetFrame( name );
	if( not frame ) then Error( "\""..tostring( name ).."\" is not a valid frame name." ); return nil; end
	if( MoveAnything_NeverMove[ name ] ) then Error( name.." can't be changed." ); return nil; end
	MoveAnything_AddFrameToMovableList( name );
	MoveAnything_HookFrame( name );
	local opt = MoveAnything_GetOptions( name );
	if( not opt.movable ) then
		opt.movable = true;
		MoveAnything_SavePosition( frame, opt );
	end
	return frame, opt;
end
MoveAnything_EnsureControlled = EnsureControlled;

-- after an option changed: keep the frame where it visually is and re-anchor it
local function Reanchor( frame, opt, vl, vb )
	local mover = MoveAnything_FindMAFrame( frame:GetName() );
	if( mover ) then
		MoveAnything_UpdatePosition( mover );
	else
		if( vl ) then
			local point = opt.point or "BOTTOMLEFT";
			opt.x, opt.y = MoveAnything_ComputeOffsets( frame, point, MoveAnything_GetRelativeFrame( frame, opt ), opt.relPoint or point, vl, vb );
		end
		MoveAnything_ApplyPosition( frame, opt );
	end
	if( MoveAnything_Inspector_Refresh ) then MoveAnything_Inspector_Refresh(); end
end

-- change which point of the frame is anchored, keeping it where it is on screen
function MoveAnything_SetAnchor( name, point, relPoint, relTo )
	local frame, opt = EnsureControlled( name );
	if( not frame ) then return; end
	if( point and not MoveAnything_IsValidPoint( point ) ) then Error( "Invalid anchor point "..point ); return; end
	if( relPoint and not MoveAnything_IsValidPoint( relPoint ) ) then Error( "Invalid anchor point "..relPoint ); return; end
	MoveAnything_PushUndo( name );
	local vl, vb = MoveAnything_GetVisualRect( frame );
	if( point ) then opt.point = point; end
	if( relPoint ) then
		if( relPoint == opt.point ) then opt.relPoint = nil; else opt.relPoint = relPoint; end
	end
	if( relTo ~= nil ) then
		if( relTo == false or relTo == "" ) then
			opt.relTo = nil;
		else
			local r = MoveAnything_GetFrame( relTo );
			if( not r ) then Error( "\""..relTo.."\" is not a valid frame name." ); return; end
			if( IsSelfOrChild( frame, r ) ) then Error( "Can't anchor a frame to itself or one of its children." ); return; end
			opt.relTo = relTo;
		end
	end
	if( opt.point == "BOTTOMLEFT" and not opt.relPoint ) then opt.point = nil; end
	Reanchor( frame, opt, vl, vb );
end

-- choose the anchor point nearest to the frame's position on screen (keeps growing frames sane)
function MoveAnything_AutoAnchor( name )
	local frame = MoveAnything_GetFrame( name );
	if( not frame ) then return; end
	local l, b, w, h = MoveAnything_GetVisualRect( frame );
	if( not l ) then return; end
	local cx, cy = l + w / 2, b + h / 2;
	local W, H = MoveAnything_ScreenSize();
	local v, hz;
	if( cy > H * 2 / 3 ) then v = "TOP"; elseif( cy < H / 3 ) then v = "BOTTOM"; else v = ""; end
	if( cx > W * 2 / 3 ) then hz = "RIGHT"; elseif( cx < W / 3 ) then hz = "LEFT"; else hz = ""; end
	local point = v..hz;
	if( point == "" ) then point = "CENTER"; end
	-- anchor to the matching point on the screen
	MoveAnything_SetAnchor( name, point, point, "UIParent" );
	return point;
end

function MoveAnything_SetParentFrame( name, parentName )
	local frame, opt = EnsureControlled( name );
	if( not frame ) then return; end
	local vl, vb = MoveAnything_GetVisualRect( frame );
	MoveAnything_PushUndo( name );
	if( not parentName or parentName == "" or parentName == false ) then
		opt.parent = nil;
		local orig = frame.MAOrigParent or MoveAnything_GetFrame( opt.origParent ) or UIParent;
		if( frame:GetParent() ~= orig ) then frame:SetParent( orig ); end
	else
		local p = MoveAnything_GetFrame( parentName );
		if( not p ) then Error( "\""..parentName.."\" is not a valid frame name." ); return; end
		if( IsSelfOrChild( frame, p ) ) then Error( "Can't parent a frame to itself or one of its children." ); return; end
		if( not opt.origParent and frame.MAOrigParent and frame.MAOrigParent:GetName() ) then
			opt.origParent = frame.MAOrigParent:GetName();
		end
		opt.parent = parentName;
		frame:SetParent( p );
	end
	-- reapply scale / strata: reparenting changes the effective scale
	MoveAnything_ApplyScale( frame, opt );
	MoveAnything_ApplyLook( frame, opt );
	local mover = MoveAnything_FindMAFrame( name );
	if( mover ) then
		-- keep the frame where it was: put it on the mover position again
		Reanchor( frame, opt, vl, vb );
		MoveAnything_SyncMover( mover );
	else
		Reanchor( frame, opt, vl, vb );
	end
end

function MoveAnything_SetFrameScale( name, s )
	if( not MoveAnything_ScaleAllowed( name ) ) then Error( name.." can't be scaled." ); return; end
	s = tonumber( s );
	if( not s ) then return; end
	if( s < 0.1 ) then s = 0.1; elseif( s > 5 ) then s = 5; end
	local frame, opt = EnsureControlled( name );
	if( not frame ) then return; end
	MoveAnything_PushUndo( name, true );
	local l, b, w, h = MoveAnything_GetVisualRect( frame );
	opt.scale = Round( s, 3 );
	MoveAnything_ApplyScale( frame, opt );
	local mover = MoveAnything_FindMAFrame( name );
	-- stored size: right after SetScale the edges may not be laid out again yet
	local nw = frame:GetWidth() * frame:GetEffectiveScale() / UIParent:GetEffectiveScale();
	local nh = frame:GetHeight() * frame:GetEffectiveScale() / UIParent:GetEffectiveScale();
	if( l ) then
		-- scale around the center
		local nl, nb = l + w / 2 - nw / 2, b + h / 2 - nh / 2;
		if( mover ) then
			local tag = mover.tagged;
			mover.tagged = nil;
			mover:SetWidth( math.max( nw, 8 ) );
			mover:SetHeight( math.max( nh, 8 ) );
			mover.tagged = tag;
		end
		MoveAnything_SetVisualPosition( frame, nl, nb );
	end
	if( MoveAnything_Inspector_Refresh ) then MoveAnything_Inspector_Refresh(); end
end

function MoveAnything_SetFrameAlpha( name, a )
	a = tonumber( a );
	if( not a ) then return; end
	if( a < 0 ) then a = 0; elseif( a > 1 ) then a = 1; end
	local frame, opt = EnsureControlled( name );
	if( not frame ) then return; end
	MoveAnything_PushUndo( name, true );
	opt.alpha = Round( a, 2 );
	if( opt.alpha == 1 ) then
		opt.alpha = nil;
		ForFrameAndChildren( frame, function( f ) f:SetAlpha( 1 ); end );
	end
	MoveAnything_ApplyLook( frame, opt );
	if( MoveAnything_Inspector_Refresh ) then MoveAnything_Inspector_Refresh(); end
end

function MoveAnything_SetFrameStrata( name, strata )
	local frame, opt = EnsureControlled( name );
	if( not frame ) then return; end
	if( strata ) then strata = string.upper( strata ); end
	if( strata and not table.find( MoveAnything_Stratas, strata ) ) then Error( "Invalid strata "..strata ); return; end
	MoveAnything_PushUndo( name );
	opt.strata = strata;
	if( not strata and frame.MAOrigStrata ) then frame:SetFrameStrata( frame.MAOrigStrata ); end
	MoveAnything_ApplyLook( frame, opt );
	if( MoveAnything_Inspector_Refresh ) then MoveAnything_Inspector_Refresh(); end
end

------------------------------------------------
-- Symmetry: mirrored pairs and flips
------------------------------------------------

local MA_InMirror = false;

-- axis: "H" = left/right mirror across the vertical center line,
--       "V" = top/bottom mirror across the horizontal center line,
--       "HV" = point mirror through the screen center
function MoveAnything_MirrorRect( l, b, w, h, pw, ph, axis )
	local W, H = MoveAnything_ScreenSize();
	local nl, nb;
	if( axis == "V" ) then
		nl = l + w / 2 - pw / 2;
		nb = H - b - ph;
	elseif( axis == "HV" ) then
		nl = W - l - pw;
		nb = H - b - ph;
	else
		nl = W - l - pw;
		nb = b + h - ph;
	end
	return nl, nb;
end

function MoveAnything_UpdateMirror( name )
	if( MA_InMirror ) then return; end
	local opt = MoveAnything_FindFrameOptions( name );
	if( not opt or not opt.mirror ) then return; end
	local frame = MoveAnything_GetFrame( name );
	local partner = MoveAnything_GetFrame( opt.mirror );
	if( not frame or not partner ) then return; end
	local l, b, w, h = MoveAnything_GetVisualRect( frame );
	local pl, pb, pw, ph = MoveAnything_GetVisualRect( partner );
	if( not l or not pl ) then return; end
	MA_InMirror = true;
	local nl, nb = MoveAnything_MirrorRect( l, b, w, h, pw, ph, opt.mirrorAxis or "H" );
	MoveAnything_SetVisualPosition( partner, nl, nb );
	MA_InMirror = false;
end

function MoveAnything_LinkMirror( a, b, axis )
	axis = string.upper( axis or "H" );
	if( axis ~= "H" and axis ~= "V" and axis ~= "HV" ) then Error( "Mirror axis must be h, v or hv." ); return; end
	if( a == b ) then Error( "Pick two different frames to mirror." ); return; end
	local fa, oa = EnsureControlled( a );
	local fb, ob = EnsureControlled( b );
	if( not fa or not fb ) then return; end
	MoveAnything_UnlinkMirror( a, true );
	MoveAnything_UnlinkMirror( b, true );
	oa.mirror, oa.mirrorAxis = b, axis;
	ob.mirror, ob.mirrorAxis = a, axis;
	MoveAnything_PushUndo( b );
	MoveAnything_UpdateMirror( a );
	MA_Print( "Mirrored |cffffff00"..b.."|r to |cffffff00"..a.."|r ("..axis.."). Moving either one now moves both." );
	if( MoveAnything_Inspector_Refresh ) then MoveAnything_Inspector_Refresh(); end
end

function MoveAnything_UnlinkMirror( name, quiet )
	local opt = MoveAnything_FindFrameOptions( name );
	if( not opt or not opt.mirror ) then return; end
	local other = MoveAnything_FindFrameOptions( opt.mirror );
	if( other and other.mirror == name ) then
		other.mirror, other.mirrorAxis = nil, nil;
	end
	if( not quiet ) then MA_Print( "Unlinked "..name.." from "..opt.mirror.."." ); end
	opt.mirror, opt.mirrorAxis = nil, nil;
	if( MoveAnything_Inspector_Refresh ) then MoveAnything_Inspector_Refresh(); end
end

-- flip a frame's own position across the screen's center line(s)
function MoveAnything_Flip( name, axis )
	local frame = MoveAnything_GetFrame( name );
	if( not frame ) then return; end
	local l, b, w, h = MoveAnything_GetVisualRect( frame );
	if( not l ) then return; end
	MoveAnything_PushUndo( name );
	local W, H = MoveAnything_ScreenSize();
	if( axis == "H" or axis == "HV" ) then l = W - l - w; end
	if( axis == "V" or axis == "HV" ) then b = H - b - h; end
	MoveAnything_SetVisualPosition( frame, l, b );
end

------------------------------------------------
-- Undo
------------------------------------------------

local UNDO_FIELDS = { "movable", "x", "y", "point", "relPoint", "relTo", "parent", "scale", "alpha", "strata", "width", "height" };
local MA_LastUndo = { name = nil, time = 0 };

-- coalesce: repeated calls for the same frame within half a second only store one step (mouse wheel)
function MoveAnything_PushUndo( name, coalesce )
	local opt = MoveAnything_FindFrameOptions( name );
	if( not opt ) then return; end
	local now = GetTime();
	if( coalesce and MA_LastUndo.name == name and now - MA_LastUndo.time < 0.5 ) then
		MA_LastUndo.time = now;
		return;
	end
	MA_LastUndo.name, MA_LastUndo.time = name, now;
	local snap = { name = name, profile = MoveAnything_FrameOptions };
	for i, f in ipairs( UNDO_FIELDS ) do
		snap[f] = opt[f];
	end
	table.insert( MoveAnything_UndoStack, snap );
	if( table.getn( MoveAnything_UndoStack ) > 50 ) then
		table.remove( MoveAnything_UndoStack, 1 );
	end
end

function MoveAnything_Undo()
	local snap = table.remove( MoveAnything_UndoStack );
	MA_LastUndo.name = nil;
	if( not snap ) then
		MA_Print( "Nothing to undo." );
		return;
	end
	if( snap.profile ~= MoveAnything_FrameOptions ) then
		MoveAnything_UndoStack = {};
		MA_Print( "Profile changed - undo history cleared." );
		return;
	end
	local frame = MoveAnything_GetFrame( snap.name );
	local opt = MoveAnything_GetOptions( snap.name );
	if( not frame or not opt ) then return; end
	local oldParent = opt.parent;
	for i, f in ipairs( UNDO_FIELDS ) do
		opt[f] = snap[f];
	end
	if( oldParent and not opt.parent ) then
		frame:SetParent( frame.MAOrigParent or UIParent );
	end
	if( not opt.alpha ) then frame:SetAlpha( frame.MAOrigAlpha or 1 ); end
	if( not opt.strata and frame.MAOrigStrata ) then frame:SetFrameStrata( frame.MAOrigStrata ); end
	if( not opt.scale and opt.originalScale and MoveAnything_ScaleAllowed( snap.name ) ) then
		ForFrameAndChildren( frame, function( f ) RawSetScale( f, opt.originalScale ); end );
	end
	local mover = MoveAnything_FindMAFrame( snap.name );
	if( mover ) then
		MoveAnything_SyncMover( mover );
	elseif( opt.movable ) then
		MoveAnything_ApplyFrame( frame, opt );
	end
	MoveAnything_UpdateMirror( snap.name );
	MA_Print( "Undid last change to "..snap.name.."." );
	if( MoveAnything_Inspector_Refresh ) then MoveAnything_Inspector_Refresh(); end
end

------------------------------------------------
-- Mover interaction (scripts from MoveAnythingTemplate)
------------------------------------------------

local function CursorUI()
	local x, y = GetCursorPosition();
	local s = UIParent:GetEffectiveScale();
	return x / s, y / s;
end
MoveAnything_CursorUI = CursorUI;

function MoveAnything_Mover_OnLoad()
	this.MAInternal = true;
	this:EnableMouseWheel( true );
	local bd = getglobal( this:GetName().."Backdrop" );
	bd:SetBackdropColor( 0.2, 0.6, 1.0, 0.35 );
	bd:SetBackdropBorderColor( 0.4, 0.8, 1.0, 0.9 );
end

function MoveAnything_Mover_StartDrag( mover )
	if( not mover.tagged ) then return; end
	MoveAnything_PushUndo( mover.tagged:GetName() );
	local cx, cy = CursorUI();
	mover.dragOffX = cx - ( mover:GetLeft() or 0 );
	mover.dragOffY = cy - ( mover:GetBottom() or 0 );
	mover.dragging = true;
	CurrentMover = mover:GetID();
	if( MoveAnything_Inspector_Refresh ) then MoveAnything_Inspector_Refresh(); end
end

function MoveAnything_Mover_StopDrag( mover )
	if( not mover.dragging ) then return; end
	mover.dragging = nil;
	if( MoveAnything_HideGuides ) then MoveAnything_HideGuides(); end
	MoveAnything_UpdatePosition( mover );
end

function MoveAnything_Mover_OnMouseDown( button )
	if( button == "LeftButton" ) then
		MoveAnything_Mover_StartDrag( this );
	end
end

function MoveAnything_Mover_OnMouseUp( button )
	if( this.dragging ) then
		MoveAnything_Mover_StopDrag( this );
		return;
	end
	if( button == "RightButton" and this.tagged ) then
		if( IsShiftKeyDown() ) then
			local t = getglobal( this:GetName().."Backdrop" );
			if( t:IsVisible() ) then t:Hide(); else t:Show(); end
		else
			MoveAnything_StopMoving( this.tagged:GetName() );
		end
	elseif( button == "MiddleButton" and this.tagged ) then
		CurrentMover = this:GetID();
		if( MoveAnythingInspector ) then MoveAnythingInspector:Show(); end
		if( MoveAnything_Inspector_Refresh ) then MoveAnything_Inspector_Refresh(); end
	end
end

function MoveAnything_Mover_OnUpdate()
	if( not this.dragging ) then return; end
	if( not IsMouseButtonDown or IsMouseButtonDown( "LeftButton" ) ) then
		local cx, cy = CursorUI();
		local l, b = cx - this.dragOffX, cy - this.dragOffY;
		if( MoveAnything_Snap and not IsAltKeyDown() ) then
			l, b = MoveAnything_Snap( this, l, b );
		elseif( MoveAnything_HideGuides ) then
			MoveAnything_HideGuides();
		end
		this:ClearAllPoints();
		this:SetPoint( "BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b );
		MoveAnything_UpdateMoverText( this );
		local opt = this.tagged and MoveAnything_FindFrameOptions( this.tagged:GetName() );
		if( opt and opt.mirror ) then
			MoveAnything_UpdatePosition( this );
		end
	else
		-- the button was released somewhere we didn't get the event
		MoveAnything_Mover_StopDrag( this );
	end
end

function MoveAnything_Mover_OnMouseWheel( delta )
	if( not this.tagged ) then return; end
	local name = this.tagged:GetName();
	local opt = MoveAnything_GetOptions( name );
	if( IsShiftKeyDown() ) then
		local a = ( opt.alpha or this.tagged:GetAlpha() or 1 ) + delta * 0.05;
		MoveAnything_SetFrameAlpha( name, a );
	elseif( IsControlKeyDown() ) then
		local step = 0.05;
		if( IsAltKeyDown() ) then step = 0.01; end
		MoveAnything_SetFrameScale( name, ( opt.scale or MAGetScale( this.tagged ) ) + delta * step );
	else
		-- plain wheel nudges vertically, alt-wheel horizontally
		CurrentMover = this:GetID();
		if( IsAltKeyDown() ) then
			MA_Nudge( delta > 0 and 4 or 3 );
		else
			MA_Nudge( delta > 0 and 1 or 2 );
		end
	end
	MoveAnything_Mover_OnEnter( this );
end

function MoveAnything_Mover_OnShow()
	MA_MoverOnShow();
	local bd = getglobal( this:GetName().."Backdrop" );
	bd:Show();
	getglobal( this:GetName().."BackdropMovingFrameName" ):SetText( this.helpfulName or "" );
	local noscale = this.tagged and MoveAnything_NoScale[ this.tagged:GetName() ];
	local sides = { "TOP", "LEFT", "BOTTOM", "RIGHT" };
	for i, side in ipairs( sides ) do
		local h = getglobal( this:GetName().."Resize_"..side );
		if( noscale ) then h:Hide(); else h:Show(); end
	end
	MoveAnything_UpdateMoverText( this );
	if( MoveAnything_UpdateGridVisibility ) then MoveAnything_UpdateGridVisibility(); end
end

function MoveAnything_Mover_OnHide()
	this.dragging = nil;
	this:StopMovingOrSizing();
	MA_MoverOnHide();
	if( MoveAnything_UpdateGridVisibility ) then MoveAnything_UpdateGridVisibility(); end
	if( MoveAnything_HideGuides ) then MoveAnything_HideGuides(); end
end

function MoveAnything_UpdateMoverText( mover )
	if( not mover ) then return; end
	local fs = getglobal( mover:GetName().."BackdropCoords" );
	if( not fs ) then return; end
	if( not MoveAnything_Get( "showCoords" ) or not mover.tagged ) then fs:SetText( "" ); return; end
	local l, b = mover:GetLeft(), mover:GetBottom();
	if( not l ) then fs:SetText( "" ); return; end
	local opt = MoveAnything_FindFrameOptions( mover.tagged:GetName() );
	local s = MAGetScale( mover.tagged );
	local txt = string.format( "%d, %d", Round( l ), Round( b ) );
	if( s ~= 1 ) then txt = txt..string.format( "  x%.2f", s ); end
	if( opt and opt.mirror ) then txt = txt.."  |cffff9933<>|r "..opt.mirror; end
	fs:SetText( txt );
end

function MoveAnything_Mover_OnEnter( mover )
	mover = mover or this;
	if( not MoveAnything_Get( "tooltips" ) or not mover.tagged ) then return; end
	local name = mover.tagged:GetName();
	local opt = MoveAnything_FindFrameOptions( name ) or {};
	GameTooltip:SetOwner( mover, "ANCHOR_TOPLEFT" );
	GameTooltip:AddLine( mover.helpfulName or name );
	if( mover.helpfulName ~= name ) then GameTooltip:AddLine( name, 0.7, 0.7, 0.7 ); end
	local rel = MoveAnything_GetRelativeFrame( mover.tagged, opt );
	local point = opt.point or "BOTTOMLEFT";
	GameTooltip:AddDoubleLine( "Anchor", point.." -> "..( rel:GetName() or "?" ).." "..( opt.relPoint or point ), 1, 0.82, 0, 1, 1, 1 );
	GameTooltip:AddDoubleLine( "Offset", string.format( "%.1f, %.1f", opt.x or 0, opt.y or 0 ), 1, 0.82, 0, 1, 1, 1 );
	GameTooltip:AddDoubleLine( "Scale / Alpha", string.format( "%.2f / %.2f", MAGetScale( mover.tagged ), mover.tagged:GetAlpha() ), 1, 0.82, 0, 1, 1, 1 );
	if( opt.parent ) then GameTooltip:AddDoubleLine( "Parent", opt.parent, 1, 0.82, 0, 1, 1, 1 ); end
	if( opt.mirror ) then GameTooltip:AddDoubleLine( "Mirrored with", opt.mirror.." ("..( opt.mirrorAxis or "H" )..")", 1, 0.82, 0, 1, 1, 1 ); end
	GameTooltip:AddLine( " " );
	GameTooltip:AddLine( "Drag: move   Alt-drag: no snapping", 0.6, 0.8, 1 );
	GameTooltip:AddLine( "Wheel: nudge   Alt-wheel: nudge sideways", 0.6, 0.8, 1 );
	GameTooltip:AddLine( "Ctrl-wheel: scale   Shift-wheel: alpha", 0.6, 0.8, 1 );
	GameTooltip:AddLine( "Edges: resize   Middle-click: inspector", 0.6, 0.8, 1 );
	GameTooltip:AddLine( "Right-click: done   Shift-right: toggle overlay", 0.6, 0.8, 1 );
	GameTooltip:Show();
end

function MoveAnything_Mover_OnLeave()
	GameTooltip:Hide();
end

-- resize handles
function MoveAnything_Handle_OnMouseDown( button )
	local mover = this:GetParent();
	if( button == "RightButton" ) then
		if( IsShiftKeyDown() ) then
			local t = getglobal( mover:GetName().."Backdrop" );
			if( t ) then if( t:IsVisible() ) then t:Hide(); else t:Show(); end end
		else
			MoveAnything_Mover_StartDrag( mover );
		end
	else
		if( mover.tagged ) then MoveAnything_PushUndo( mover.tagged:GetName() ); end
		mover.MASizingAnchor = MoveAnything_SizingAnchor( this );
		mover.MASizing = true;
		mover:StartSizing( MoveAnything_SizingAnchor( this ) );
	end
end

function MoveAnything_Handle_OnMouseUp( button )
	local mover = this:GetParent();
	mover:StopMovingOrSizing();
	if( mover.dragging ) then
		MoveAnything_Mover_StopDrag( mover );
	end
	mover.MASizing = nil;
	mover.MASizingAnchor = nil;
	if( mover.tagged ) then
		-- StartSizing may have re-anchored the mover; normalise it back to BOTTOMLEFT
		local l, b = mover:GetLeft(), mover:GetBottom();
		if( l ) then
			mover:ClearAllPoints();
			mover:SetPoint( "BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b );
		end
		MoveAnything_UpdatePosition( mover );
	end
end

function MoveAnything_OnSizeChanged( this )
	if( not this.tagged or not this.MASizing ) then return; end
	local tag = this.tagged;
	local name = tag:GetName();
	local opt = MoveAnything_GetOptions( name );
	local ui = UIParent:GetEffectiveScale();

	if( MoveAnything_ScaleWH[ name ] ) then
		local ratio = ui / tag:GetEffectiveScale();
		tag:SetHeight( this:GetHeight() * ratio );
		tag:SetWidth( this:GetWidth() * ratio );
		opt.width = tag:GetWidth();
		opt.height = tag:GetHeight();
		return;
	end
	if( not MoveAnything_ScaleAllowed( name ) ) then return; end
	local tw, th = tag:GetWidth(), tag:GetHeight();
	if( not tw or tw <= 0 or not th or th <= 0 ) then return; end

	local w, h;
	if( this.MASizingAnchor == "LEFT" or this.MASizingAnchor == "RIGHT" ) then
		w = this:GetWidth();
		h = w * ( th / tw );
		if( h < 16 ) then
			h = 16;
			w = h * ( tw / th );
		end
	else
		h = this:GetHeight();
		w = h * ( tw / th );
		if( w < 16 ) then
			w = 16;
			h = w * ( th / tw );
		end
	end
	local parentScale = MAGetScale( tag:GetParent() or UIParent, 1 );
	local s = Round( w * ui / ( tw * parentScale ), 3 );
	opt.scale = s;
	ForFrameAndChildren( tag, function( f ) RawSetScale( f, s ); end );
	this:SetWidth( w );
	this:SetHeight( h );
	MoveAnything_UpdateMoverText( this );
end

------------------------------------------------
-- Nudger / inspector actions (operate on the current mover)
------------------------------------------------

function MA_Mover( dir )
	local active = MoveAnything_GetActiveMovers();
	local n = table.getn( active );
	if( n == 0 ) then return; end
	local idx = 1;
	for i, m in ipairs( active ) do
		if( m:GetID() == CurrentMover ) then idx = i; end
	end
	if( dir > 0 ) then idx = idx + 1; else idx = idx - 1; end
	if( idx > n ) then idx = 1; elseif( idx < 1 ) then idx = n; end
	CurrentMover = active[idx]:GetID();
	MA_NudgerFrameRefresh();
end

function MA_GetFirstMover()
	for i, m in ipairs( MoveAnything_Movers ) do
		if( m:IsVisible() and m.tagged ) then
			return i;
		end
	end
end

function MoveAnythingOptions_OnHide()
	MA_MoverOnHide();
end

function MA_MoverOnShow()
	if( MoveAnythingInspector ) then MoveAnythingInspector:Show(); end
	CurrentMover = tonumber( this:GetID() );
	MA_NudgerFrameRefresh();
end

function MA_MoverOnHide()
	local first = MA_GetFirstMover();
	if( first ) then
		if( not MoveAnything_GetCurrentMover() ) then CurrentMover = first; end
		MA_NudgerFrameRefresh();
	elseif( MAOptions and MAOptions:IsVisible() ) then
		CurrentMover = 1;
		MA_NudgerFrameRefresh( 1 );
	elseif( MoveAnythingInspector ) then
		MoveAnythingInspector:Hide();
	end
end

function MA_NudgerOnShow()
	MA_NudgerFrameRefresh();
end

function MA_NudgerFrameRefresh( reset )
	if( MoveAnything_Inspector_Refresh ) then MoveAnything_Inspector_Refresh(); end
end

function MA_Center( lock )
	local mover = MoveAnything_GetCurrentMover();
	if( not mover ) then return; end
	MoveAnything_PushUndo( mover.tagged:GetName() );
	local l, b = mover:GetLeft(), mover:GetBottom();
	local w, h = mover:GetWidth(), mover:GetHeight();
	local SW, SH = MoveAnything_ScreenSize();
	local cl = ( SW - w ) / 2;
	local cb = ( SH - h ) / 2;
	if( lock == 0 ) then
		l, b = cl, cb;
	elseif( lock == 1 ) then
		l = cl;
	elseif( lock == 2 ) then
		b = cb;
	end
	mover:ClearAllPoints();
	mover:SetPoint( "BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b );
	MoveAnything_UpdatePosition( mover );
end

function MA_Nudge( dir, button )
	local mover = MoveAnything_GetCurrentMover();
	if( not mover ) then return; end
	MoveAnything_PushUndo( mover.tagged:GetName(), true );

	local offsetAmount;
	if( button == "RightButton" ) then
		if( IsShiftKeyDown() ) then offsetAmount = 250; else offsetAmount = 50; end
	else
		if( IsShiftKeyDown() ) then offsetAmount = 10; else offsetAmount = 1; end
	end
	if( MoveAnything_Get( "snapGrid" ) and button == "MiddleButton" ) then
		offsetAmount = MoveAnything_Get( "gridSize" );
	end

	local offsetX, offsetY = 0, 0;
	if( dir == 1 ) then offsetY = offsetAmount;
	elseif( dir == 2 ) then offsetY = -offsetAmount;
	elseif( dir == 3 ) then offsetX = -offsetAmount;
	elseif( dir == 4 ) then offsetX = offsetAmount;
	end

	local x, y = mover:GetLeft(), mover:GetBottom();
	mover:ClearAllPoints();
	mover:SetPoint( "BOTTOMLEFT", UIParent, "BOTTOMLEFT", x + offsetX, y + offsetY );
	MoveAnything_UpdatePosition( mover );
end

function MoveAnything_SnapCurrentToGrid()
	local mover = MoveAnything_GetCurrentMover();
	if( not mover or not MoveAnything_SnapToGridRect ) then return; end
	MoveAnything_PushUndo( mover.tagged:GetName() );
	local l, b = MoveAnything_SnapToGridRect( mover:GetLeft(), mover:GetBottom(), mover:GetWidth(), mover:GetHeight() );
	mover:ClearAllPoints();
	mover:SetPoint( "BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b );
	MoveAnything_UpdatePosition( mover );
end

-- legacy measuring helper (see MALocator in the XML)
function MALocate()
	if( MALocator and not MALocator:IsVisible() ) then MALocator:Show(); end
end

function MoveAnything_MoveFrameUnderCursor()
	local obj = GetMouseFocus();
	local guard = 0;
	while( obj and not obj:GetName() and guard < 30 ) do obj = obj:GetParent(); guard = guard + 1; end
	if( obj and not IsAltKeyDown() ) then obj = MoveAnything_PartOwner( obj ) or obj; end
	if( obj and obj ~= WorldFrame and obj ~= UIParent and not MoveAnything_IsOwnFrame( obj ) ) then
		MoveAnything_ToggleMove( obj:GetName() );
	end
end

------------------------------------------------
-- Reset / hide / show
------------------------------------------------

function MoveAnything_ResetFrameOptions( frameName )
	MoveAnything_StopMoving( frameName );
	local frame = MoveAnything_GetFrame( frameName );
	if ( not frame ) then
		-- frame doesn't exist (addon not loaded): just forget its settings
		if( MoveAnything_FrameOptions ) then MoveAnything_ClearFrameOptions( frameName ); end
		return;
	end

	if( frame.OnMoveAnythingPreReset ) then
		frame.OnMoveAnythingPreReset( frame );
	end

	MoveAnything_UnlinkMirror( frameName, true );
	MoveAnything_AllowExternalMovement( frame );
	local opt = MoveAnything_FindFrameOptions( frameName );
	local left, bottom, width, height = nil, nil, nil, nil;
	if( opt ) then
		left = opt.originalLeft;
		bottom = opt.originalBottom;
		width = opt.originalWidth;
		height = opt.originalHeight;
		if( opt.hidden ) then
			opt.hidden = false;
			opt.movable = true; -- make ShowFrame do a plain show
			MoveAnything_ShowFrame( frame );
		end
	end

	-- parent first, then points (anchors are resolved against the parent)
	if( frame.MAOrigParent and frame:GetParent() ~= frame.MAOrigParent ) then
		frame:SetParent( frame.MAOrigParent );
	elseif( opt and opt.parent and not frame.MAOrigParent ) then
		local p = MoveAnything_GetFrame( opt.origParent ) or UIParent;
		frame:SetParent( p );
	end

	frame:ClearAllPoints();
	if( not width and frame.MAOrigWidth and frame.MAOrigWidth > 0 ) then frame:SetWidth( frame.MAOrigWidth ); end
	if( not height and frame.MAOrigHeight and frame.MAOrigHeight > 0 ) then frame:SetHeight( frame.MAOrigHeight ); end
	if( frame.MAOrigPoints and table.getn( frame.MAOrigPoints ) > 0 ) then
		for i, p in ipairs( frame.MAOrigPoints ) do
			frame:SetPoint( p[1], p[2] or MAGetParent( frame ), p[3] or p[1], p[4] or 0, p[5] or 0 );
		end
	elseif( left and bottom ) then
		frame:SetPoint( "BOTTOMLEFT", MAGetParent( frame ), "BOTTOMLEFT", left, bottom );
	else
		frame:SetPoint( "CENTER", MAGetParent( frame ), "CENTER", 0, 0 );
	end

	if( opt and opt.originalScale and MoveAnything_ScaleAllowed( frameName ) ) then
		ForFrameAndChildren( frame, function( f ) f:SetScale( opt.originalScale ); end );
	end
	if( width ) then frame:SetWidth( width ); end
	if( height ) then frame:SetHeight( height ); end
	ForFrameAndChildren( frame, function( f ) f:SetAlpha( frame.MAOrigAlpha or 1 ); end );
	if( frame.MAOrigStrata and frame.SetFrameStrata ) then frame:SetFrameStrata( frame.MAOrigStrata ); end

	if( frame.OnMoveAnythingPostReset ) then
		frame.OnMoveAnythingPostReset( frame );
	end
	frame.MAHookRan = nil;
	frame.MAOriginalsCaptured = nil;

	frame.attachedChildren = nil;
	if( opt and opt.UIPanelWindows ) then
		UIPanelWindows[frameName] = opt.UIPanelWindows;
		if( frame:IsVisible() ) then
			frame:Hide();
			ShowUIPanel( frame );
		end
	end
	MoveAnything_ClearFrameOptions( frameName );
	if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
end

function MoveAnything_ToggleVisibilityOnFrame( frame )
	if ( not frame ) then return; end
	local opt = MoveAnything_FindFrameOptions( frame:GetName() );
	if( opt and opt.hidden == true ) then
		MoveAnything_ShowFrame( frame );
	else
		MoveAnything_HideFrame( frame );
	end
end

function MoveAnything_HideFrame( frame )
	if ( not frame ) then return; end
	local name = frame:GetName();
	if( MoveAnything_NoHide[ name ] ) then return; end
	if ( not MoveAnything_IsFrameHooked( name ) ) then
		MoveAnything_HookFrame( name );
	end
	local opt = MoveAnything_GetOptions( name );
	opt.hidden = true;
	if( MoveAnything_HideList[ name ] ) then
		for hIndex, hideEntry in ipairs( MoveAnything_HideList[ name ] ) do
			local val = getglobal( hideEntry[1] );
			if( val ) then
				for i = 2, table.getn( hideEntry ) do
					local hideType = hideEntry[i];
					if( type( hideType ) == "function" ) then
						hideType( false );
					elseif( hideType == "DISABLEMOUSE" ) then
						val:EnableMouse( false );
					elseif( hideType == "FRAME" ) then
						MoveAnything_PreventExternalVisibility( val );
					elseif( hideType == "WH" ) then
						MoveAnything_StopMoving( name );
						val:SetWidth( 1 );
						val:SetHeight( 1 );
					else
						val:DisableDrawLayer( hideType );
					end
				end
			end
		end
	elseif( MoveAnything_HideUsingWH[ name ] ) then
		MoveAnything_StopMoving( name );
		frame:SetWidth( 1 );
		frame:SetHeight( 1 );
	else
		MoveAnything_PreventExternalVisibility( frame );
	end
end

function MoveAnything_ShowFrame( frame )
	if ( not frame ) then return; end
	local name = frame:GetName();
	local opt = MoveAnything_FindFrameOptions( name );
	-- if being hidden is the only thing we're controlling with this frame
	-- do a full reset instead of a simple show
	if( opt and opt.hidden and not opt.movable ) then
		MoveAnything_ResetFrameOptions( name );
		return;
	end

	if( opt ) then
		opt.hidden = false;
	end
	if( MoveAnything_HideList[ name ] ) then
		for hIndex, hideEntry in ipairs( MoveAnything_HideList[ name ] ) do
			local val = getglobal( hideEntry[1] );
			if( val ) then
				for i = 2, table.getn( hideEntry ) do
					local hideType = hideEntry[i];
					if( type( hideType ) == "function" ) then
						hideType( true );
					elseif( hideType == "DISABLEMOUSE" ) then
						val:EnableMouse( true );
					elseif( hideType == "FRAME" ) then
						MoveAnything_AllowExternalVisibility( val );
					elseif( hideType == "WH" ) then
						if( opt and opt.originalWidth ) then
							val:SetWidth( opt.width or opt.originalWidth );
							val:SetHeight( opt.height or opt.originalHeight );
						end
					else
						val:EnableDrawLayer( hideType );
					end
				end
			end
		end
	elseif( MoveAnything_HideUsingWH[ name ] ) then
		if( opt and opt.originalWidth ) then
			frame:SetWidth( opt.width or opt.originalWidth );
			frame:SetHeight( opt.height or opt.originalHeight );
		end
	else
		MoveAnything_AllowExternalVisibility( frame );
	end
end

function MoveAnythingOptions_ResetAll()
	MoveAnything_StopMovingAll();
	local names = {};
	for name, v in pairs( MoveAnything_FrameOptions ) do
		table.insert( names, name );
	end
	for i, name in ipairs( names ) do
		MoveAnything_ResetFrameOptions( name );
	end
	-- clear in place so the profile table stays linked to the saved variables
	for k in pairs( MoveAnything_FrameOptions ) do
		MoveAnything_FrameOptions[k] = nil;
	end
	MoveAnything_UndoStack = {};
	if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
end

------------------------------------------------
-- Container (bag) helpers
------------------------------------------------

function MoveAnything_FindContainerFrame( id )
	local i = 1;
	local container;
	while( 1 ) do
		container = getglobal( "ContainerFrame"..i );
		if( not container ) then break; end
		if( container:IsVisible() and container:GetID() == id ) then
			return container;
		end
		i = i + 1;
	end
	return nil;
end

function MoveAnything_GrabContainerFrame( container, movableBag )
	if( movableBag and MoveAnything_IsFrameHooked( movableBag:GetName() ) ) then
		MoveAnything_PreventExternalMovement( container );
		container.MAContainerOriginalScale = MAGetScale( container );
		movableBag:Show();
		container:HiddenClearAllPoints();
		container:HiddenSetScale( MAGetScale( movableBag ) );
		container:HiddenSetPoint( "BOTTOMLEFT", movableBag:GetName(), "BOTTOMLEFT", 0, 0 );
		movableBag.attachedChildren = {};
		table.insert( movableBag.attachedChildren, container );
		local opt = MoveAnything_FindFrameOptions( movableBag:GetName() );
		if( opt and opt.alpha ) then container:SetAlpha( opt.alpha ); end
	end
end

function MoveAnything_RemoveContainerFromList( container )
	-- Remove this bag from the list and collapse the rest of the entries
	local index = 1;
	while ContainerFrame1.bags[index] do
		if ( ContainerFrame1.bags[index] == container:GetName() ) then
			ContainerFrame1.bagsShown = ContainerFrame1.bagsShown - 1;
			local tempIndex = index;
			while ContainerFrame1.bags[tempIndex] do
				if ( ContainerFrame1.bags[tempIndex + 1] ) then
					ContainerFrame1.bags[tempIndex] = ContainerFrame1.bags[tempIndex + 1];
				else
					ContainerFrame1.bags[tempIndex] = nil;
				end
				tempIndex = tempIndex + 1;
			end
		end
		index = index + 1;
	end
	updateContainerFrameAnchors();
end

------------------------------------------------
-- Blizzard hooks
------------------------------------------------

-- TOOLTIP HOOKS
MoveAnything_OriginalSetDefaultAnchor = GameTooltip_SetDefaultAnchor;
function GameTooltip_SetDefaultAnchor( tooltip, parent )
	if( MoveAnything_IsFrameHooked( "TooltipMover" ) and tooltip == GameTooltip ) then
		-- anchor the tooltip to the side of the mover that is closest to the edge
		local l, r, t, b, a, anchor;
		l = TooltipMover:GetLeft() - UIParent:GetLeft();
		r = UIParent:GetRight() - TooltipMover:GetRight();
		t = UIParent:GetTop() - TooltipMover:GetTop();
		b = TooltipMover:GetBottom() - UIParent:GetBottom();
		a = t;
		anchor = "TOP";
		if( l < a ) then a = l; anchor = "LEFT"; end
		if( r < a ) then a = r; anchor = "RIGHT"; end
		if( b < a ) then a = b; anchor = "BOTTOM"; end

		tooltip:ClearAllPoints();
		tooltip:SetOwner( parent, "ANCHOR_NONE" );
		tooltip:SetPoint( anchor, "TooltipMover", anchor, 0, 0 );
		tooltip.default = 1;
	else
		tooltip:ClearAllPoints();
		MoveAnything_OriginalSetDefaultAnchor( tooltip, parent );
	end
end
MoveAnything_OriginalGameTooltip_OnHide = GameTooltip_OnHide;
function GameTooltip_OnHide()
	MoveAnything_AllowExternalMovement( this );
	MoveAnything_OriginalGameTooltip_OnHide();
end

-- BAG FRAME HOOKS
MoveAnything_BagFrames = {};
MoveAnything_OriginalGenerateFrame = ContainerFrame_GenerateFrame;
function ContainerFrame_GenerateFrame( frame, size, id )
	local bag = MoveAnything_BagFrames[id];
	MoveAnything_OriginalGenerateFrame( frame, size, id );
	MoveAnything_GrabContainerFrame( frame, bag );
end
MoveAnything_OriginalOnHide = ContainerFrame_OnHide;
function ContainerFrame_OnHide()
	local bag = MoveAnything_BagFrames[this:GetID()];
	if( bag and MoveAnything_IsFrameHooked( bag:GetName() ) ) then
		MoveAnything_AllowExternalMovement( this );
		if( this.MAContainerOriginalScale ) then
			this:SetScale( this.MAContainerOriginalScale );
			this.MAContainerOriginalScale = nil;
		end
		this:SetAlpha( 1 );
		this:ClearAllPoints();
		-- we removed the container from the list before, but now we have to add
		-- it back, since the container code is going to try to remove it, and doesn't
		-- particularly care if it's already gone
		ContainerFrame1.bagsShown = ContainerFrame1.bagsShown + 1;
		ContainerFrame1.bags[ContainerFrame1.bagsShown] = this:GetName();
	end
	MoveAnything_OriginalOnHide();
end
MoveAnything_OriginalOnShow = ContainerFrame_OnShow;
function ContainerFrame_OnShow()
	MoveAnything_OriginalOnShow();
	local bag = MoveAnything_BagFrames[this:GetID()];
	if( bag and MoveAnything_IsFrameHooked( bag:GetName() ) ) then
		MoveAnything_RemoveContainerFromList( this );
	end
end

-- TALENT BUTTON HOOK
MoveAnything_OriginalUpdateTalentButton = UpdateTalentButton;
function UpdateTalentButton()
	if( MoveAnything_IsFrameHooked( "MicroButtonsVerticalMover" ) ) then
		if ( UnitLevel("player") < 10 ) then
			TalentMicroButton:Hide();
			QuestLogMicroButton:SetPoint("TOPLEFT", "TalentMicroButton", "TOPLEFT", 0, 0);
		else
			TalentMicroButton:Show();
			QuestLogMicroButton:SetPoint("TOPLEFT", "TalentMicroButton", "BOTTOMLEFT", 0, 24);
		end
	else
		MoveAnything_OriginalUpdateTalentButton();
	end
end

--- UI PANEL HOOKS
function MoveAnything_SetLeftFrameLocation()
	local left = GetLeftFrame();
	if( left ) then
		if( MoveAnything_IsFrameHooked( "UIPanelMover1" ) ) then
			left:ClearAllPoints();
			left:SetPoint( "TOPLEFT", "UIPanelMover1", "TOPLEFT" );
			left:SetScale( MAGetScale( UIPanelMover1 ) );
		else
			left:SetScale( 1 );
		end
	end
end

function MoveAnything_SetCenterFrameLocation()
	-- don't mess with the normal center panels, just the ones
	-- that are pushed over from the left
	if( GetLeftFrame() ) then
		local center = GetCenterFrame();
		if( center ) then
			if( MoveAnything_IsFrameHooked( "UIPanelMover2" ) ) then
				center:ClearAllPoints();
				center:SetPoint( "TOPLEFT", "UIPanelMover2", "TOPLEFT" );
				center:SetScale( MAGetScale( UIPanelMover2 ) );
			else
				center:SetScale( 1 );
			end
		end
	end
end

MoveAnything_OriginalShowUIPanel = ShowUIPanel;
function ShowUIPanel( frame, force )
	MoveAnything_OriginalShowUIPanel( frame, force );
	MoveAnything_SetLeftFrameLocation();
	MoveAnything_SetCenterFrameLocation();
end
MoveAnything_OriginalMovePanelToLeft = MovePanelToLeft;
function MovePanelToLeft()
	MoveAnything_OriginalMovePanelToLeft();
	MoveAnything_SetLeftFrameLocation();
end
MoveAnything_OriginalMovePanelToCenter = MovePanelToCenter;
function MovePanelToCenter()
	MoveAnything_OriginalMovePanelToCenter();
	MoveAnything_SetCenterFrameLocation();
end
MoveAnything_OriginalCloseAllWindows = CloseAllWindows;
function CloseAllWindows( ignoreCenter )
	local closed = nil;
	for i, v in ipairs( MoveAnything_Frames ) do
		if( v.name and MoveAnything_IsFrameHooked( v.name ) ) then
			local opt = MoveAnything_FindFrameOptions( v.name );
			if( opt and opt.UIPanelWindows ) then
				local f = MoveAnything_GetFrame( v.name );
				if( f and f:IsVisible() ) then
					f:Hide();
					closed = true;
				end
			end
		end
	end
	local oclosed = MoveAnything_OriginalCloseAllWindows( ignoreCenter );
	if( oclosed or closed ) then
		return true;
	end
	return nil;
end

--- ACTION BUTTON HOOKS
MoveAnything_OriginalShowBonusActionBar = ShowBonusActionBar;
function ShowBonusActionBar()
	if( MoveAnything_IsFrameHooked( "BasicActionButtonsMover" ) or
		MoveAnything_IsFrameHooked( "BasicActionButtonsVerticalMover" ) or
		MoveAnything_IsFrameHidden( "MainMenuBar" ) ) then
		for i = 1, 12, 1 do
			getglobal( "ActionButton"..i ):Hide();
			MoveAnything_PreventExternalVisibility( getglobal( "ActionButton"..i ) );
		end
	end
	MoveAnything_OriginalShowBonusActionBar();
end

MoveAnything_OriginalHideBonusActionBar = HideBonusActionBar;
function HideBonusActionBar()
	local hooked = nil;
	local opt = nil;
	if( MoveAnything_IsFrameHooked( "BasicActionButtonsMover" ) ) then
		hooked = "BasicActionButtonsMover";
	elseif( MoveAnything_IsFrameHooked( "BasicActionButtonsVerticalMover" ) ) then
		hooked = "BasicActionButtonsVerticalMover";
	end
	if( hooked ) then
		opt = MoveAnything_FindFrameOptions( hooked );
	end
	if( hooked or MoveAnything_IsFrameHidden( "MainMenuBar" ) ) then
		for i = 1, 12, 1 do
			-- give the buttons their real Show back first, otherwise Show() is swallowed
			if( (not opt) or (not opt.hidden) ) then
				MoveAnything_AllowExternalVisibility( getglobal( "ActionButton"..i ) );
			end
			getglobal( "ActionButton"..i ):Show();
		end
	end
	MoveAnything_OriginalHideBonusActionBar();
end

------------------------------------------------
-- Frame search (better frame finding)
------------------------------------------------

-- search global frames by (plain, case-insensitive) substring; returns a sorted list of names
function MoveAnything_SearchGlobalFrames( pattern, limit )
	local results = {};
	if( not pattern or string.len( pattern ) < 2 ) then return results; end
	pattern = string.lower( pattern );
	limit = limit or 50;
	for k, v in pairs( getfenv( 0 ) ) do
		if( type( k ) == "string" and type( v ) == "table" and string.find( string.lower( k ), pattern, 1, true ) ) then
			if( IsFrameObject( v ) and v.GetName and v:GetName() == k and not v.MAInternal ) then
				table.insert( results, k );
			end
		end
	end
	table.sort( results, function( a, b )
		-- shorter / exact-ish names first
		local la, lb = string.len( a ), string.len( b );
		if( la ~= lb ) then return la < lb; end
		return a < b;
	end );
	while( table.getn( results ) > limit ) do
		table.remove( results );
	end
	return results;
end

------------------------------------------------
-- Events
------------------------------------------------

local MA_EventFrame = CreateFrame( "Frame", "MoveAnythingEventFrame" );
MA_EventFrame:RegisterEvent( "VARIABLES_LOADED" );
MA_EventFrame:RegisterEvent( "ADDON_LOADED" );
MA_EventFrame:RegisterEvent( "PLAYER_ENTERING_WORLD" );
MA_EventFrame:SetScript( "OnEvent", function()
	if( event == "VARIABLES_LOADED" ) then
		MoveAnything_Init();
		if( MoveAnything_OnInit ) then MoveAnything_OnInit(); end
	elseif( event == "ADDON_LOADED" ) then
		-- load-on-demand frames (talents, auction house...) appear here
		if( MoveAnything_InitRun ) then MoveAnything_RefreshPositions(); end
	elseif( event == "PLAYER_ENTERING_WORLD" ) then
		MoveAnything_Init();
		MoveAnything_RefreshPositions();
		-- some addons lay out their frames a moment after login: apply once more
		MoveAnything_After( 1.5, MoveAnything_RefreshPositions );
		MoveAnything_After( 3, MoveAnything_AnnounceChangedParts );
		if( MoveAnything_OnEnterWorld ) then MoveAnything_OnEnterWorld(); end
	end
end);

------------------------------------------------
-- Slash commands
------------------------------------------------

local function Trim( s )
	return ( string.gsub( s or "", "^%s*(.-)%s*$", "%1" ) );
end

local function SplitArgs( msg )
	local args = {};
	for w in string.gfind and string.gfind( msg, "%S+" ) or string.gmatch( msg, "%S+" ) do
		table.insert( args, w );
	end
	return args;
end
MoveAnything_SplitArgs = SplitArgs;

local function TargetName( name )
	-- "cur" / "current" / "" refers to the frame of the active mover
	if( not name or name == "" or name == "cur" or name == "current" ) then
		local m = MoveAnything_GetCurrentMover();
		if( m ) then return m.tagged:GetName(); end
		return nil;
	end
	return name;
end

MoveAnything_Help = {
	"|cffffff00/move|r - toggle the options window",
	"|cffffff00/move <FrameName>|r - start/stop moving a frame",
	"|cffffff00/move pick|r - frame finder: hover, mouse wheel cycles the frame stack, click to move",
	"|cffffff00/move find <text>|r - list global frames whose name contains text",
	"|cffffff00/move unlock|r / |cffffff00lock|r - show movers for all moved frames / stop moving all",
	"|cffffff00/move grid [size]|r - toggle the grid (or set its size)",
	"|cffffff00/move snap [grid|edges|frames]|r - toggle snapping",
	"|cffffff00/move undo|r - undo the last change",
	"|cffffff00/move anchor <frame> <point> [relPoint] [relTo]|r - change the anchor, keeps position",
	"|cffffff00/move autoanchor <frame>|r - anchor to the nearest screen corner/edge",
	"|cffffff00/move parent <frame> <newParent|reset>|r - reparent a frame",
	"|cffffff00/move scale|alpha <frame> <value>|r, |cffffff00/move strata <frame> <STRATA|reset>|r",
	"|cffffff00/move mirror <frameA> <frameB> [h|v|hv]|r - keep B mirrored to A, |cffffff00/move unmirror <frame>|r",
	"|cffffff00/move flip <frame> [h|v|hv]|r - flip a frame's position across the screen center",
	"|cffffff00/move hide|show|reset <frame>|r, |cffffff00/move locate <frame>|r",
	"|cffffff00/move parts|r - list hidden or moved parts of Blizzard frames, |cffffff00/move parts reset [frame]|r - put them back",
	"|cffffff00/move coords|r, |cffffff00/move tooltips|r - toggle mover coordinates / tooltips",
	"|cffffff00/unmove <frame>|r, |cffffff00/movelist|r, |cffffff00/movecopy <profile>|r, |cffffff00/movedelete <profile>|r",
	"Use |cffffff00cur|r as the frame name to target the frame you are currently moving.",
};

function MoveAnything_SlashCommand( msg )
	msg = Trim( msg );
	if( msg == "" ) then
		MoveAnything_ToggleOptionsMenu();
		return;
	end
	local args = SplitArgs( msg );
	local cmd = string.lower( args[1] );

	if( cmd == "help" or cmd == "?" ) then
		MA_Print( "v"..MOVEANYTHING_VERSION.." commands:" );
		for i, line in ipairs( MoveAnything_Help ) do
			DEFAULT_CHAT_FRAME:AddMessage( "  "..line );
		end
	elseif( cmd == "pick" or cmd == "finder" ) then
		if( MoveAnything_StartPicker ) then MoveAnything_StartPicker(); end
	elseif( cmd == "find" or cmd == "search" ) then
		local pattern = Trim( string.sub( msg, string.len( args[1] ) + 1 ) );
		local results = MoveAnything_SearchGlobalFrames( pattern, 40 );
		if( table.getn( results ) == 0 ) then
			Error( "No frames matching \""..pattern.."\"." );
		else
			MA_Print( table.getn( results ).." frame(s) matching \""..pattern.."\":" );
			for i, name in ipairs( results ) do
				local f = getglobal( name );
				local vis = f:IsVisible() and "|cff33ff33shown|r" or "|cff888888hidden|r";
				DEFAULT_CHAT_FRAME:AddMessage( "  "..name.." |cff888888("..f:GetObjectType()..")|r "..vis );
			end
		end
	elseif( cmd == "unlock" or cmd == "edit" ) then
		MoveAnything_UnlockAll();
	elseif( cmd == "lock" or cmd == "stop" or cmd == "done" ) then
		MoveAnything_StopMovingAll();
	elseif( cmd == "grid" ) then
		local size = tonumber( args[2] );
		if( size ) then
			if( size < 4 ) then size = 4; elseif( size > 256 ) then size = 256; end
			MoveAnything_Set( "gridSize", math.floor( size ) );
			MoveAnything_Set( "showGrid", true );
		else
			MoveAnything_Set( "showGrid", not MoveAnything_Get( "showGrid" ) );
		end
		if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
		MA_Print( "Grid "..( MoveAnything_Get( "showGrid" ) and "on" or "off" ).." (size "..MoveAnything_Get( "gridSize" )..")." );
	elseif( cmd == "snap" ) then
		local what = string.lower( args[2] or "edges" );
		local key = ( what == "grid" and "snapGrid" ) or ( what == "frames" and "snapFrames" ) or "snapEdges";
		MoveAnything_Set( key, not MoveAnything_Get( key ) );
		if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
		MA_Print( "Snap to "..what.." "..( MoveAnything_Get( key ) and "on" or "off" ).."." );
	elseif( cmd == "undo" ) then
		MoveAnything_Undo();
	elseif( cmd == "anchor" ) then
		local name = TargetName( args[2] );
		if( not name or not args[3] ) then Error( "Syntax: /move anchor <frame> <point> [relPoint] [relTo]" ); return; end
		MoveAnything_SetAnchor( name, string.upper( args[3] ), args[4] and string.upper( args[4] ) or string.upper( args[3] ), args[5] );
	elseif( cmd == "autoanchor" ) then
		local name = TargetName( args[2] );
		if( name ) then
			local p = MoveAnything_AutoAnchor( name );
			if( p ) then MA_Print( name.." now anchored "..p.." to the screen." ); end
		end
	elseif( cmd == "parent" ) then
		local name = TargetName( args[2] );
		if( not name or not args[3] ) then Error( "Syntax: /move parent <frame> <newParent|reset>" ); return; end
		if( string.lower( args[3] ) == "reset" ) then
			MoveAnything_SetParentFrame( name, nil );
		else
			MoveAnything_SetParentFrame( name, args[3] );
		end
	elseif( cmd == "scale" ) then
		local name = TargetName( args[2] );
		if( name and args[3] ) then MoveAnything_SetFrameScale( name, args[3] ); end
	elseif( cmd == "alpha" ) then
		local name = TargetName( args[2] );
		if( name and args[3] ) then MoveAnything_SetFrameAlpha( name, args[3] ); end
	elseif( cmd == "strata" ) then
		local name = TargetName( args[2] );
		if( name and args[3] ) then
			if( string.lower( args[3] ) == "reset" ) then
				MoveAnything_SetFrameStrata( name, nil );
			else
				MoveAnything_SetFrameStrata( name, args[3] );
			end
		end
	elseif( cmd == "mirror" ) then
		local a, b = TargetName( args[2] ), args[3];
		if( not a or not b ) then Error( "Syntax: /move mirror <frameA> <frameB> [h|v|hv]" ); return; end
		MoveAnything_LinkMirror( a, b, args[4] );
	elseif( cmd == "unmirror" ) then
		local name = TargetName( args[2] );
		if( name ) then MoveAnything_UnlinkMirror( name ); end
	elseif( cmd == "flip" ) then
		local name = TargetName( args[2] );
		if( name ) then MoveAnything_Flip( name, string.upper( args[3] or "H" ) ); end
	elseif( cmd == "hide" or cmd == "show" ) then
		local f = MoveAnything_GetFrame( TargetName( args[2] ) );
		if( not f ) then Error( "Unknown frame." ); return; end
		MoveAnything_AddFrameToMovableList( f:GetName() );
		if( cmd == "hide" ) then MoveAnything_HideFrame( f ); MoveAnything_NotePart( f:GetName(), "hide" ); else MoveAnything_ShowFrame( f ); end
		if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
	elseif( cmd == "reset" ) then
		local name = TargetName( args[2] );
		if( name ) then MoveAnything_ResetFrameOptions( name ); MA_Print( "Reset "..name.."." ); end
	elseif( cmd == "parts" ) then
		PartsCommand( args[2], args[3] );
	elseif( cmd == "locate" ) then
		local f = MoveAnything_GetFrame( args[2] );
		if( f and MoveAnything_FlashFrame ) then MoveAnything_FlashFrame( f ); else Error( "Unknown frame." ); end
	elseif( cmd == "coords" ) then
		MoveAnything_Set( "showCoords", not MoveAnything_Get( "showCoords" ) );
		for i, m in ipairs( MoveAnything_Movers ) do MoveAnything_UpdateMoverText( m ); end
	elseif( cmd == "tooltips" ) then
		MoveAnything_Set( "tooltips", not MoveAnything_Get( "tooltips" ) );
		MA_Print( "Tooltips "..( MoveAnything_Get( "tooltips" ) and "on" or "off" ).."." );
	elseif( cmd == "refresh" ) then
		MoveAnything_RefreshPositions();
	else
		MoveAnything_ToggleMove( args[1] );
		if( MoveAnything_FindMAFrame( args[1] ) ) then MoveAnything_NotePart( args[1], "move" ); end
	end
end

SLASH_MOVEANYTHING1 = "/move";
SLASH_MOVEANYTHING2 = "/ma";
SLASH_MOVEANYTHING3 = "/moveanything";
SlashCmdList["MOVEANYTHING"] = MoveAnything_SlashCommand;

SLASH_UNMOVEANYTHING1 = "/unmove";
SlashCmdList["UNMOVEANYTHING"] = function( msg )
	msg = Trim( msg );
	local frame = MoveAnything_GetFrame( msg );
	if( not frame ) then
		Error( "Syntax: /unmove FrameName" );
		return;
	end
	MoveAnything_StopMoving( msg );
	MoveAnything_AllowExternalMovement( frame );
	frame:ClearAllPoints();
	frame:SetPoint( "CENTER", MAGetParent( frame ), "CENTER", 0, 0 );
end

SLASH_MOVEANYTHINGCOPYSETTINGS1 = "/movecopy";
SlashCmdList["MOVEANYTHINGCOPYSETTINGS"] = function( msg )
	msg = Trim( msg );
	if( msg == "" ) then
		Error( "Syntax: /movecopy ServerName PlayerName" );
		Error( "Use /movelist to see a current list of valid settings" );
		return;
	end

	if( MoveAnything_CharacterSettings[msg] == nil ) then
		Error( "No settings for server/character "..msg );
		Error( "Use /movelist to see a current list of valid settings" );
		return;
	end

	MoveAnything_CopySettings( msg, MoveAnything_CurrentSettingsName() );
	MA_Print( "Copied settings from "..msg.."." );
end

SLASH_MOVEANYTHINGLISTSETTINGS1 = "/movelist";
SlashCmdList["MOVEANYTHINGLISTSETTINGS"] = function( msg )
	MA_Print( "Server/Character Settings List:", 1.0, 1.0, 0.2 );
	for i, val in pairs( MoveAnything_CharacterSettings ) do
		local str = i;
		local count = 0;
		for k in pairs( val ) do count = count + 1; end
		str = str.." ("..count.." frames)";
		if( val == MoveAnything_FrameOptions ) then
			str = str.." |cff33ff33(Current)|r";
		end
		DEFAULT_CHAT_FRAME:AddMessage( "  "..str, 1.0, 1.0, 0.2 );
	end
end

SLASH_MOVEANYTHINGDELETESETTINGS1 = "/movedelete";
SLASH_MOVEANYTHINGDELETESETTINGS2 = "/movedel";
SlashCmdList["MOVEANYTHINGDELETESETTINGS"] = function( msg )
	msg = Trim( msg );
	if( msg == "" ) then
		Error( "Syntax: /movedelete ServerName PlayerName" );
		Error( "Use /movelist to see a current list of valid settings" );
		return;
	end

	if( MoveAnything_CharacterSettings[msg] == nil ) then
		Error( "No settings for server/character "..msg );
		Error( "Use /movelist to see a current list of valid settings" );
		return;
	end

	if( msg == MoveAnything_CurrentSettingsName() ) then
		MoveAnythingOptions_ResetAll();
	else
		MoveAnything_CharacterSettings[msg] = nil;
	end
	MoveAnything_FrameOptions = MoveAnything_CharacterSettings[MoveAnything_CurrentSettingsName()];
	MoveAnything_RefreshPositions();
end

------------------------------------------------
-- Game menu button
------------------------------------------------

if( not GameMenu_AddButton ) then
	function GameMenu_AddButton( button )
		if( GameMenu_InsertAfter == nil ) then
			GameMenu_InsertAfter = GameMenuButtonMacros;
		end
		if( GameMenu_InsertBefore == nil ) then
			GameMenu_InsertBefore = GameMenuButtonLogout;
		end

		button:ClearAllPoints();
		button:SetPoint( "TOP", GameMenu_InsertAfter:GetName(), "BOTTOM", 0, -1 );
		GameMenu_InsertBefore:SetPoint( "TOP", button:GetName(), "BOTTOM", 0, -1 );
		GameMenu_InsertAfter = button;
		GameMenuFrame:SetHeight( GameMenuFrame:GetHeight() + button:GetHeight() + 2 );
	end

	if ( GameMenuButtonAddOns ) then
		GameMenu_AddButton( GameMenuButtonAddOns );
	end
end
