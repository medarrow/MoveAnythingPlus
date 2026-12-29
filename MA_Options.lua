--[[
	MoveAnythingPlus - options window (MAOptions) and the inspector (MoveAnythingInspector).

	Everything is built in Lua so it can be restyled in one place (see MA_Skin.lua for pfUI).
	All created widgets are registered in MoveAnything_UI so a skin can find them.
]]

local UI = { buttons = {}, checks = {}, edits = {}, panels = {}, rows = {}, fonts = {}, closes = {}, scrollbars = {} };
MoveAnything_UI = UI;

local ROWS = 14;
local ROW_HEIGHT = MOVEANYTHING_SCROLL_HEIGHT or 22;
local nameCount = 0;

local function NextName( prefix )
	nameCount = nameCount + 1;
	return prefix..nameCount;
end

------------------------------------------------
-- Widget kit
------------------------------------------------

local function ShowTip()
	if( not MoveAnything_Get( "tooltips" ) or not this.tipTitle ) then return; end
	GameTooltip:SetOwner( this, "ANCHOR_RIGHT" );
	GameTooltip:SetText( this.tipTitle );
	if( this.tipText ) then GameTooltip:AddLine( this.tipText, 1, 1, 1, 1 ); end
	GameTooltip:Show();
end

local function HideTip()
	GameTooltip:Hide();
end

local function Tooltip( widget, title, text )
	widget.tipTitle, widget.tipText = title, text;
	widget:SetScript( "OnEnter", ShowTip );
	widget:SetScript( "OnLeave", HideTip );
end

local function Label( parent, text, font )
	local fs = parent:CreateFontString( nil, "ARTWORK", font or "GameFontNormalSmall" );
	fs:SetText( text or "" );
	table.insert( UI.fonts, fs );
	return fs;
end

local function Button( parent, text, w, h, onClick, tipTitle, tipText )
	local b = CreateFrame( "Button", NextName( "MoveAnythingUIButton" ), parent, "UIPanelButtonTemplate" );
	b:SetWidth( w );
	b:SetHeight( h or 20 );
	b:SetText( text );
	b:RegisterForClicks( "LeftButtonUp", "RightButtonUp", "MiddleButtonUp" );
	b:SetScript( "OnClick", function()
		PlaySound( "igMainMenuOptionCheckBoxOn" );
		onClick( arg1 );
	end );
	if( tipTitle ) then Tooltip( b, tipTitle, tipText ); end
	table.insert( UI.buttons, b );
	return b;
end

local function Check( parent, label, onClick, tipTitle, tipText )
	local name = NextName( "MoveAnythingUICheck" );
	local c = CreateFrame( "CheckButton", name, parent, "UICheckButtonTemplate" );
	c:SetWidth( 24 );
	c:SetHeight( 24 );
	local t = getglobal( name.."Text" );
	if( t ) then
		t:SetText( label or "" );
		t:SetFontObject( GameFontHighlightSmall );
		table.insert( UI.fonts, t );
	end
	c.label = t;
	c:SetScript( "OnClick", function()
		onClick( this:GetChecked() and true or false );
	end );
	if( tipTitle ) then Tooltip( c, tipTitle, tipText ); end
	table.insert( UI.checks, c );
	return c;
end

local function Edit( parent, w, onEnter, tipTitle, tipText )
	local e = CreateFrame( "EditBox", NextName( "MoveAnythingUIEdit" ), parent );
	e:SetWidth( w );
	e:SetHeight( 18 );
	e:SetAutoFocus( false );
	e:SetFontObject( GameFontHighlightSmall );
	e:SetTextInsets( 5, 5, 0, 0 );
	e:SetMaxLetters( 80 );
	e:SetBackdrop( {
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 10,
		insets = { left = 2, right = 2, top = 2, bottom = 2 },
	} );
	e:SetBackdropColor( 0, 0, 0, 0.8 );
	e:SetBackdropBorderColor( 0.5, 0.5, 0.5, 1 );
	e:SetScript( "OnEscapePressed", function()
		this:ClearFocus();
		if( this.onEscape ) then this.onEscape(); end
	end );
	e:SetScript( "OnEnterPressed", function()
		this:ClearFocus();
		if( onEnter ) then onEnter( this:GetText() ); end
	end );
	e:SetScript( "OnEditFocusGained", function()
		this.hasFocus = true;
		this:HighlightText();
	end );
	e:SetScript( "OnEditFocusLost", function()
		this.hasFocus = nil;
		this:HighlightText( 0, 0 );
	end );
	if( tipTitle ) then Tooltip( e, tipTitle, tipText ); end
	table.insert( UI.edits, e );
	return e;
end

local function Panel( name, w, h, title )
	local f = CreateFrame( "Frame", name, UIParent );
	f:SetWidth( w );
	f:SetHeight( h );
	f:SetFrameStrata( "DIALOG" );
	if( f.SetToplevel ) then f:SetToplevel( true ); end
	if( f.SetClampedToScreen ) then f:SetClampedToScreen( true ); end
	f:EnableMouse( true );
	f:EnableMouseWheel( true );
	f:SetMovable( true );
	f:SetBackdrop( {
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true, tileSize = 32, edgeSize = 32,
		insets = { left = 11, right = 12, top = 12, bottom = 11 },
	} );
	f:SetScript( "OnMouseDown", function()
		if( arg1 == "LeftButton" ) then this:StartMoving(); end
	end );
	f:SetScript( "OnMouseUp", function()
		this:StopMovingOrSizing();
	end );
	f:Hide();
	f.MAInternal = true;

	f.header = f:CreateTexture( nil, "ARTWORK" );
	f.header:SetTexture( "Interface\\DialogFrame\\UI-DialogBox-Header" );
	f.header:SetWidth( 300 );
	f.header:SetHeight( 64 );
	f.header:SetPoint( "TOP", f, "TOP", 0, 12 );
	f.title = Label( f, title, "GameFontNormal" );
	f.title:SetPoint( "TOP", f.header, "TOP", 0, -14 );

	local close = CreateFrame( "Button", name.."CloseButton", f, "UIPanelCloseButton" );
	close:SetPoint( "TOPRIGHT", f, "TOPRIGHT", -4, -4 );
	table.insert( UI.closes, close );
	f.close = close;

	table.insert( UI.panels, f );
	return f;
end

local function CycleValue( list, cur, dir )
	local n = table.getn( list );
	local idx = 0;
	for i = 1, n do
		if( list[i] == cur ) then idx = i; end
	end
	idx = idx + ( dir or 1 );
	if( idx > n ) then idx = 1; elseif( idx < 1 ) then idx = n; end
	return list[idx];
end

------------------------------------------------
-- Dropdown menus
--
-- One shared popup, opened under the dropdown button that was clicked. It shows either a
-- list of choices or a 3x3 grid of anchor points. Clicking outside it or pressing Esc
-- closes it. Everything is created up front so the pfUI skin can style it.
------------------------------------------------

local MENU_ITEMS = 14;
local MENU_ITEM_HEIGHT = 16;

-- the 3x3 grid, laid out like the points on a frame
MoveAnything_PointGrid = {
	{ "TOPLEFT", "TL" }, { "TOP", "T" }, { "TOPRIGHT", "TR" },
	{ "LEFT", "L" }, { "CENTER", "C" }, { "RIGHT", "R" },
	{ "BOTTOMLEFT", "BL" }, { "BOTTOM", "B" }, { "BOTTOMRIGHT", "BR" },
};

-- clicking anywhere outside the menu closes it
local menuCatcher = CreateFrame( "Button", "MoveAnythingMenuCatcher", UIParent );
menuCatcher:SetAllPoints( UIParent );
menuCatcher:SetFrameStrata( "FULLSCREEN_DIALOG" );
menuCatcher:SetFrameLevel( 1 );
menuCatcher:EnableMouse( true );
menuCatcher:EnableMouseWheel( true );
menuCatcher:EnableKeyboard( true );
menuCatcher:RegisterForClicks( "LeftButtonUp", "RightButtonUp", "MiddleButtonUp" );
menuCatcher:Hide();
menuCatcher.MAInternal = true;

local menu = CreateFrame( "Frame", "MoveAnythingMenu", UIParent );
menu:SetFrameStrata( "FULLSCREEN_DIALOG" );
menu:SetFrameLevel( 20 );
menu:EnableMouse( true );
if( menu.SetClampedToScreen ) then menu:SetClampedToScreen( true ); end
menu:SetBackdrop( {
	bgFile = "Interface\\Buttons\\WHITE8X8",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 12,
	insets = { left = 3, right = 3, top = 3, bottom = 3 },
} );
menu:SetBackdropColor( 0.05, 0.05, 0.05, 0.97 );
menu:SetBackdropBorderColor( 0.6, 0.6, 0.6, 1 );
menu:Hide();
menu.MAInternal = true;
menu.items = {};
menu.cells = {};
MoveAnything_Menu = menu;

function MoveAnything_CloseMenu()
	menu:Hide();
	menuCatcher:Hide();
	menu.owner = nil;
	menu.onPick = nil;
end

menuCatcher:SetScript( "OnClick", function() MoveAnything_CloseMenu(); end );
menuCatcher:SetScript( "OnMouseWheel", function() MoveAnything_CloseMenu(); end );
menuCatcher:SetScript( "OnKeyDown", function()
	if( arg1 == "ESCAPE" ) then MoveAnything_CloseMenu(); end
end );

local function MenuPick( value )
	local onPick = menu.onPick;
	MoveAnything_CloseMenu();
	PlaySound( "igMainMenuOptionCheckBoxOn" );
	if( onPick ) then onPick( value ); end
end

for i = 1, MENU_ITEMS do
	local it = CreateFrame( "Button", "MoveAnythingMenuItem"..i, menu );
	it:SetHeight( MENU_ITEM_HEIGHT );
	it:SetPoint( "TOPLEFT", menu, "TOPLEFT", 6, -6 - ( i - 1 ) * MENU_ITEM_HEIGHT );
	it:SetPoint( "RIGHT", menu, "RIGHT", -6, 0 );
	local hl = it:CreateTexture( nil, "HIGHLIGHT" );
	hl:SetTexture( "Interface\\QuestFrame\\UI-QuestTitleHighlight" );
	hl:SetBlendMode( "ADD" );
	hl:SetAllPoints( it );
	it.check = it:CreateTexture( nil, "ARTWORK" );
	it.check:SetTexture( "Interface\\Buttons\\UI-CheckBox-Check" );
	it.check:SetWidth( 14 );
	it.check:SetHeight( 14 );
	it.check:SetPoint( "LEFT", it, "LEFT", 0, 0 );
	it.text = Label( it, "", "GameFontHighlightSmall" );
	it.text:SetPoint( "LEFT", it, "LEFT", 16, 0 );
	it.text:SetJustifyH( "LEFT" );
	it:SetScript( "OnClick", function() MenuPick( this.value ); end );
	menu.items[i] = it;
end

-- Textures\PointArrows.tga: a 4 x 4 atlas of 64 px cells; the first nine are the points in
-- MoveAnything_PointGrid order (built by tools\make_point_arrows.py). White, so they can be tinted.
local ARROWS = "Interface\\AddOns\\MoveAnything\\Textures\\PointArrows";
function MoveAnything_SetPointIcon( tex, index )
	local col = math.mod( index - 1, 4 );
	local row = math.floor( ( index - 1 ) / 4 );
	tex:SetTexture( ARROWS );
	tex:SetTexCoord( col / 4, ( col + 1 ) / 4, row / 4, ( row + 1 ) / 4 );
end

local CELL_W, CELL_H, ICON = 30, 26, 20;
for i, p in ipairs( MoveAnything_PointGrid ) do
	local col = math.mod( i - 1, 3 );
	local row = math.floor( ( i - 1 ) / 3 );
	local c = Button( menu, "", CELL_W, CELL_H, function() MenuPick( this.value ); end, p[1] );
	c:SetPoint( "TOPLEFT", menu, "TOPLEFT", 8 + col * ( CELL_W + 2 ), -8 - row * ( CELL_H + 2 ) );
	c.value = p[1];
	-- on its own child frame, so a skin that strips the button's textures keeps it
	local holder = CreateFrame( "Frame", nil, c );
	holder:SetAllPoints( c );
	holder:SetFrameLevel( c:GetFrameLevel() + 2 );
	c.icon = holder:CreateTexture( nil, "OVERLAY" );
	c.icon:SetWidth( ICON );
	c.icon:SetHeight( ICON );
	c.icon:SetPoint( "CENTER", c, "CENTER", 0, 0 );
	MoveAnything_SetPointIcon( c.icon, i );
	menu.cells[i] = c;
end

local function ShowMenuAt( owner, w, h )
	menu:SetWidth( w );
	menu:SetHeight( h );
	menu:ClearAllPoints();
	menu:SetPoint( "TOPLEFT", owner, "BOTTOMLEFT", 0, -2 );
	menu.owner = owner;
	menuCatcher:Show();
	menu:Show();
end

-- items: list of { value, text }; current: the value to tick
function MoveAnything_OpenListMenu( owner, items, current, onPick )
	if( menu:IsVisible() and menu.owner == owner ) then MoveAnything_CloseMenu(); return; end
	MoveAnything_CloseMenu();
	for i, c in ipairs( menu.cells ) do c:Hide(); end
	local n = table.getn( items );
	if( n > MENU_ITEMS ) then n = MENU_ITEMS; end
	local w = owner:GetWidth();
	for i = 1, MENU_ITEMS do
		local it = menu.items[i];
		local item = items[i];
		if( i <= n ) then
			it.value = item[1];
			it.text:SetText( item[2] or tostring( item[1] ) );
			if( item[1] == current ) then it.check:Show(); else it.check:Hide(); end
			local tw = it.text:GetStringWidth() + 30;
			if( tw > w ) then w = tw; end
			it:Show();
		else
			it:Hide();
		end
	end
	menu.onPick = onPick;
	ShowMenuAt( owner, w, n * MENU_ITEM_HEIGHT + 12 );
end

function MoveAnything_OpenPointMenu( owner, current, onPick )
	if( menu:IsVisible() and menu.owner == owner ) then MoveAnything_CloseMenu(); return; end
	MoveAnything_CloseMenu();
	for i, it in ipairs( menu.items ) do it:Hide(); end
	for i, c in ipairs( menu.cells ) do
		if( c.value == current ) then
			c:LockHighlight();
			c.icon:SetVertexColor( 0.2, 1, 0.6 );
		else
			c:UnlockHighlight();
			c.icon:SetVertexColor( 1, 0.82, 0 );
		end
		c:Show();
	end
	menu.onPick = onPick;
	ShowMenuAt( owner, 3 * CELL_W + 2 * 2 + 16, 3 * CELL_H + 2 * 2 + 16 );
end

-- A button that shows the current value and opens a menu when clicked. The mouse wheel
-- steps through the choices without opening it.
--   spec.values()   list of { value, text }      (list menus)
--   spec.points     true for the 3x3 point grid
--   spec.current()  the current value, or nil when there is nothing to change
--   spec.onPick( value )
local function Dropdown( parent, w, spec, tipTitle, tipText )
	local b;
	b = Button( parent, "", w, 20, function()
		local cur = spec.current();
		if( cur == nil ) then
			MoveAnything_Error( "Start moving a frame first." );
			return;
		end
		if( spec.points ) then
			MoveAnything_OpenPointMenu( b, cur, spec.onPick );
		else
			MoveAnything_OpenListMenu( b, spec.values(), cur, spec.onPick );
		end
	end, tipTitle, tipText );
	-- on its own child frame, so a skin that strips the button's textures keeps it
	local holder = CreateFrame( "Frame", nil, b );
	holder:SetAllPoints( b );
	holder:SetFrameLevel( b:GetFrameLevel() + 2 );
	local arrow = holder:CreateTexture( nil, "OVERLAY" );
	arrow:SetTexture( "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up" );
	arrow:SetWidth( 16 );
	arrow:SetHeight( 16 );
	arrow:SetPoint( "RIGHT", b, "RIGHT", -2, 0 );
	b.arrow = arrow;
	-- keep the text clear of the arrow
	local text = getglobal( b:GetName().."Text" );
	if( text ) then
		text:ClearAllPoints();
		text:SetPoint( "LEFT", b, "LEFT", 4, 0 );
		text:SetPoint( "RIGHT", b, "RIGHT", -16, 0 );
	end
	b:EnableMouseWheel( true );
	b:SetScript( "OnMouseWheel", function()
		local cur = spec.current();
		if( cur == nil ) then return; end
		local list = {};
		if( spec.points ) then
			list = MoveAnything_Points;
		else
			for i, v in ipairs( spec.values() ) do table.insert( list, v[1] ); end
		end
		MoveAnything_CloseMenu();
		spec.onPick( CycleValue( list, cur, arg1 > 0 and -1 or 1 ) );
	end );
	return b;
end

------------------------------------------------
-- Options window
------------------------------------------------

local opts = Panel( "MAOptions", 500, 520, MOVEANYTHING_TITLE.." v"..MOVEANYTHING_VERSION );
opts:SetPoint( "CENTER", UIParent, "CENTER", -130, 30 );
tinsert( UISpecialFrames, "MAOptions" );

-- search
local searchLabel = Label( opts, "Search:", "GameFontNormalSmall" );
searchLabel:SetPoint( "TOPLEFT", opts, "TOPLEFT", 22, -40 );
local search = Edit( opts, 190, nil, "Search", "Filters the list as you type.\nPress Enter to also search every frame in the game (frames of other addons, unnamed in the list...)." );
search:SetPoint( "LEFT", searchLabel, "RIGHT", 6, 0 );
opts.search = search;
MAOptionsSearch = search;

local searchClear = Button( opts, "x", 20, 18, function()
	search:SetText( "" );
	search:ClearFocus();
	MoveAnythingOptions_SetGlobalResults( nil );
end, "Clear search" );
searchClear:SetPoint( "LEFT", search, "RIGHT", 2, 0 );

local modifiedOnly = Check( opts, "Modified only", function( checked )
	MoveAnything_Set( "modifiedOnly", checked );
	FauxScrollFrame_SetOffset( MAScrollFrame, 0 );
	MAScrollFrameScrollBar:SetValue( 0 );
	MoveAnythingOptions_Update();
end, "Modified only", "Only list frames that MoveAnything+ currently moves or hides." );
modifiedOnly:SetPoint( "LEFT", searchClear, "RIGHT", 10, 0 );
opts.modifiedOnly = modifiedOnly;

-- column headers
local hName = Label( opts, "Frame", "GameFontNormalSmall" );
hName:SetPoint( "TOPLEFT", opts, "TOPLEFT", 24, -66 );
local hMove = Label( opts, "Move", "GameFontNormalSmall" );
hMove:SetPoint( "TOPLEFT", opts, "TOPLEFT", 324, -66 );
local hHide = Label( opts, "Hide", "GameFontNormalSmall" );
hHide:SetPoint( "LEFT", hMove, "RIGHT", 10, 0 );

-- rows
local function Row_Entry( row )
	return row.entry;
end

local function Row_OnEnter()
	local row = this.row or this;
	local e = Row_Entry( row );
	if( not e or not e.name ) then return; end
	local f = MoveAnything_GetFrame( e.name );
	if( f and f:IsVisible() and not f.MAInternal ) then
		MoveAnything_HighlightFrame( f, e.name );
	end
	if( not MoveAnything_Get( "tooltips" ) ) then return; end
	GameTooltip:SetOwner( row, "ANCHOR_RIGHT" );
	GameTooltip:SetText( e.helpfulName or e.name );
	GameTooltip:AddLine( e.name, 0.7, 0.7, 0.7 );
	if( not f ) then
		GameTooltip:AddLine( "Not loaded right now (its addon / window hasn't been created yet).", 1, 0.4, 0.4, 1 );
	else
		local opt = MoveAnything_FindFrameOptions( e.name );
		if( opt and opt.movable ) then
			local point = opt.point or "BOTTOMLEFT";
			GameTooltip:AddDoubleLine( "Anchor", point.." / "..( opt.relPoint or point ), 1, 0.82, 0, 1, 1, 1 );
			GameTooltip:AddDoubleLine( "Offset", string.format( "%.1f, %.1f", opt.x or 0, opt.y or 0 ), 1, 0.82, 0, 1, 1, 1 );
			if( opt.relTo ) then GameTooltip:AddDoubleLine( "Relative to", opt.relTo, 1, 0.82, 0, 1, 1, 1 ); end
			if( opt.parent ) then GameTooltip:AddDoubleLine( "Parent", opt.parent, 1, 0.82, 0, 1, 1, 1 ); end
			if( opt.scale ) then GameTooltip:AddDoubleLine( "Scale", string.format( "%.2f", opt.scale ), 1, 0.82, 0, 1, 1, 1 ); end
			if( opt.alpha ) then GameTooltip:AddDoubleLine( "Alpha", string.format( "%.2f", opt.alpha ), 1, 0.82, 0, 1, 1, 1 ); end
			if( opt.mirror ) then GameTooltip:AddDoubleLine( "Mirrored with", opt.mirror, 1, 0.82, 0, 1, 1, 1 ); end
		end
		if( not f:IsVisible() ) then GameTooltip:AddLine( "Currently not shown.", 0.6, 0.6, 0.6 ); end
		local owner = MoveAnything_PartOwner( f );
		if( owner ) then GameTooltip:AddLine( "Only a part of "..owner:GetName()..".", 1, 0.6, 0.2 ); end
		for i, part in ipairs( MoveAnything_ChangedParts() ) do
			if( part.owner == e.name ) then
				GameTooltip:AddLine( ( part.hidden and "Hidden part: " or "Moved part: " )..part.name, 1, 0.35, 0.35 );
				GameTooltip:AddLine( "/move parts reset "..e.name.." puts it back", 0.6, 0.8, 1 );
			end
		end
	end
	GameTooltip:AddLine( " " );
	GameTooltip:AddLine( "Click: locate / select   Right-click: move", 0.6, 0.8, 1 );
	GameTooltip:AddLine( "Shift-click: put name into chat", 0.6, 0.8, 1 );
	GameTooltip:Show();
end

local function Row_OnLeave()
	GameTooltip:Hide();
	if( MoveAnything_PickerHighlight and not MoveAnything_PickerHighlight.flashUntil ) then
		MoveAnything_ClearHighlight();
	end
end

local function Row_OnClick()
	local e = Row_Entry( this );
	if( not e or not e.name ) then return; end
	if( IsShiftKeyDown() and ChatFrameEditBox and ChatFrameEditBox:IsVisible() ) then
		ChatFrameEditBox:Insert( e.name );
		return;
	end
	if( arg1 == "RightButton" ) then
		MoveAnything_ToggleMove( e.name );
		return;
	end
	local mover = MoveAnything_FindMAFrame( e.name );
	if( mover ) then
		CurrentMover = mover:GetID();
		MoveAnythingInspector:Show();
		MoveAnything_Inspector_Refresh();
	else
		local f = MoveAnything_GetFrame( e.name );
		if( f ) then MoveAnything_FlashFrame( f ); end
	end
end

for i = 1, ROWS do
	local row = CreateFrame( "Button", "MAMove"..i, opts );
	row:SetWidth( 430 );
	row:SetHeight( ROW_HEIGHT );
	if( i == 1 ) then
		row:SetPoint( "TOPLEFT", opts, "TOPLEFT", 16, -80 );
	else
		row:SetPoint( "TOPLEFT", UI.rows[i - 1], "BOTTOMLEFT", 0, 0 );
	end
	row:RegisterForClicks( "LeftButtonUp", "RightButtonUp" );
	row:SetScript( "OnClick", Row_OnClick );
	row:SetScript( "OnEnter", Row_OnEnter );
	row:SetScript( "OnLeave", Row_OnLeave );

	local bg = CreateFrame( "Frame", "MAMove"..i.."Backdrop", row );
	bg:SetPoint( "TOPLEFT", row, "TOPLEFT", 0, -1 );
	bg:SetPoint( "BOTTOMRIGHT", row, "BOTTOMLEFT", 296, 1 );
	bg:SetBackdrop( {
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12,
		insets = { left = 2, right = 2, top = 2, bottom = 2 },
	} );
	bg:SetBackdropColor( 0.03, 0.03, 0.03 );
	bg:SetBackdropBorderColor( 0.4, 0.4, 0.4 );
	bg:EnableMouse( false );
	row.bg = bg;

	-- the labels live on their own layer: the backdrop frame above is a child of the row, so it
	-- would otherwise be drawn on top of text created on the row itself
	local textLayer = CreateFrame( "Frame", nil, row );
	textLayer:SetAllPoints( row );
	textLayer:SetFrameLevel( row:GetFrameLevel() + 3 );
	textLayer:EnableMouse( false );
	row.textLayer = textLayer;

	row.text = textLayer:CreateFontString( "MAMove"..i.."FrameNameText", "OVERLAY", "GameFontNormal" );
	row.text:SetPoint( "LEFT", row, "LEFT", 8, 0 );
	row.text:SetWidth( 230 );
	row.text:SetHeight( ROW_HEIGHT );
	row.text:SetJustifyH( "LEFT" );
	table.insert( UI.fonts, row.text );

	row.status = textLayer:CreateFontString( nil, "OVERLAY", "GameFontHighlightSmall" );
	row.status:SetPoint( "RIGHT", row, "LEFT", 292, 0 );
	row.status:SetJustifyH( "RIGHT" );
	table.insert( UI.fonts, row.status );

	row.move = Check( row, "", function( checked )
		local e = Row_Entry( this:GetParent() );
		if( not e or not e.name ) then return; end
		if( checked ) then
			if( not MoveAnything_Move( e.name, e.helpfulName ) ) then this:SetChecked( nil ); end
		else
			MoveAnything_StopMoving( e.name );
		end
		MoveAnythingOptions_Update();
	end );
	row.move:SetPoint( "LEFT", row, "LEFT", 304, 0 );
	row.move.row = row;

	row.hide = Check( row, "", function( checked )
		local e = Row_Entry( this:GetParent() );
		local f = e and MoveAnything_GetFrame( e.name );
		if( not f ) then this:SetChecked( nil ); return; end
		MoveAnything_AddFrameToMovableList( e.name, e.helpfulName );
		if( checked ) then
			MoveAnything_HideFrame( f );
			MoveAnything_NotePart( e.name, "hide" );
		else
			MoveAnything_ShowFrame( f );
		end
		MoveAnythingOptions_Update();
	end );
	row.hide:SetPoint( "LEFT", row.move, "RIGHT", 10, 0 );
	row.hide.row = row;

	row.reset = Button( row, "Reset", 52, 18, function()
		local e = Row_Entry( this:GetParent() );
		if( e and e.name ) then MoveAnything_ResetFrameOptions( e.name ); end
	end, "Reset", "Put this frame back exactly where it was and forget its settings." );
	row.reset:SetPoint( "LEFT", row.hide, "RIGHT", 8, 0 );

	UI.rows[i] = row;
end

local scroll = CreateFrame( "ScrollFrame", "MAScrollFrame", opts, "FauxScrollFrameTemplate" );
scroll:SetPoint( "TOPLEFT", UI.rows[1], "TOPRIGHT", -2, -2 );
scroll:SetPoint( "BOTTOMRIGHT", UI.rows[ROWS], "BOTTOMRIGHT", 10, 2 );
scroll:SetScript( "OnVerticalScroll", function()
	FauxScrollFrame_OnVerticalScroll( ROW_HEIGHT, MoveAnythingOptions_Update );
end );
table.insert( UI.scrollbars, MAScrollFrameScrollBar );

opts:SetScript( "OnMouseWheel", function()
	local sb = MAScrollFrameScrollBar;
	sb:SetValue( sb:GetValue() - arg1 * ROW_HEIGHT * 3 );
end );

-- bottom: tools
local bPick = Button( opts, "Find frame", 96, 22, function() MoveAnything_StartPicker(); end,
	"Frame finder", "Point at anything on screen. Mouse wheel cycles through the stack of frames under the cursor, Shift-wheel walks to the parent. Click to start moving it.\nBlizzard frames are picked whole; hold Alt to pick a single part (border, bars)." );
bPick:SetPoint( "BOTTOMLEFT", opts, "BOTTOMLEFT", 20, 72 );
local bUnlock = Button( opts, "Unlock all", 86, 22, function() MoveAnything_UnlockAll(); end,
	"Unlock all", "Show movers for every frame you have moved, so you can rearrange your whole layout at once." );
bUnlock:SetPoint( "LEFT", bPick, "RIGHT", 4, 0 );
local bLock = Button( opts, "Lock all", 80, 22, function() MoveAnything_StopMovingAll(); end,
	"Lock all", "Stop moving every frame (positions are kept)." );
bLock:SetPoint( "LEFT", bUnlock, "RIGHT", 4, 0 );
local bUndo = Button( opts, "Undo", 64, 22, function() MoveAnything_Undo(); end,
	"Undo", "Undo the last position / anchor / scale change (up to 50 steps)." );
bUndo:SetPoint( "LEFT", bLock, "RIGHT", 4, 0 );
local bInspector = Button( opts, "Inspector", 80, 22, function()
	if( MoveAnythingInspector:IsVisible() ) then MoveAnythingInspector:Hide(); else MoveAnythingInspector:Show(); end
end, "Inspector", "Exact coordinates, anchors, parent, strata, symmetry and nudging for the selected mover." );
bInspector:SetPoint( "LEFT", bUndo, "RIGHT", 4, 0 );

-- bottom: grid & snapping
local cGrid = Check( opts, "Grid", function( checked )
	MoveAnything_Set( "showGrid", checked );
	MoveAnything_UpdateGridVisibility();
end, "Show grid", "Show a grid centered on the screen. Red lines are the symmetry axes." );
cGrid:SetPoint( "BOTTOMLEFT", opts, "BOTTOMLEFT", 18, 44 );
local bGridSize = Dropdown( opts, 52, {
	values = function()
		local t = {};
		for i, v in ipairs( MoveAnything_GridSizes ) do table.insert( t, { v, v.." px" } ); end
		return t;
	end,
	current = function() return MoveAnything_Get( "gridSize" ) or 32; end,
	onPick = function( v )
		MoveAnything_Set( "gridSize", v );
		MoveAnything_UpdateGridVisibility();
		MoveAnything_UpdateUI();
	end,
}, "Grid size", "Click to choose the grid size. Mouse wheel: step through sizes.\n(/move grid <size> for any value)" );
bGridSize:SetHeight( 18 );
bGridSize:SetPoint( "LEFT", cGrid, "RIGHT", 34, 0 );
local cGridMoving = Check( opts, "while moving", function( checked )
	MoveAnything_Set( "gridWhileMoving", checked );
	MoveAnything_UpdateGridVisibility();
end, "Grid while moving", "Show the grid automatically whenever a mover is open." );
cGridMoving:SetPoint( "LEFT", bGridSize, "RIGHT", 4, 0 );
local snapLabel = Label( opts, "Snap to:", "GameFontNormalSmall" );
snapLabel:SetPoint( "LEFT", cGridMoving, "RIGHT", 74, 0 );
local cSnapGrid = Check( opts, "grid", function( checked ) MoveAnything_Set( "snapGrid", checked ); end,
	"Snap to grid", "Dragged frames lock onto the grid lines. Hold Alt while dragging to place freely." );
cSnapGrid:SetPoint( "LEFT", snapLabel, "RIGHT", 2, 0 );
local cSnapEdges = Check( opts, "screen", function( checked ) MoveAnything_Set( "snapEdges", checked ); end,
	"Snap to screen", "Frames are pulled to the screen edges and the screen center lines." );
cSnapEdges:SetPoint( "LEFT", cSnapGrid, "RIGHT", 28, 0 );
local cSnapFrames = Check( opts, "frames", function( checked ) MoveAnything_Set( "snapFrames", checked ); end,
	"Snap to frames", "Frames are pulled to the edges and centers of other frames you have moved." );
cSnapFrames:SetPoint( "LEFT", cSnapEdges, "RIGHT", 40, 0 );

-- bottom: profile & reset
local cChar = Check( opts, "Character specific settings", function( checked )
	MoveAnything_OnCheckCharacterSpecific( checked );
end, "Character specific", "Use a separate layout for this character. Your current layout is copied over when you switch." );
cChar:SetPoint( "BOTTOMLEFT", opts, "BOTTOMLEFT", 18, 16 );
MAOptionsCharacterSpecific = cChar;
local cCoords = Check( opts, "Coords", function( checked )
	MoveAnything_Set( "showCoords", checked );
	for i, m in ipairs( MoveAnything_Movers ) do MoveAnything_UpdateMoverText( m ); end
end, "Show coordinates", "Show position and scale on movers." );
cCoords:SetPoint( "LEFT", cChar, "RIGHT", 150, 0 );
local cTips = Check( opts, "Tips", function( checked ) MoveAnything_Set( "tooltips", checked ); end,
	"Tooltips", "Show help tooltips." );
cTips:SetPoint( "LEFT", cCoords, "RIGHT", 44, 0 );
local bResetAll = Button( opts, "Reset All", 86, 22, function()
	StaticPopup_Show( "MOVEANYTHING_RESET_CONFIRM" );
end, "Reset all", "Reset every frame in the current profile." );
bResetAll:SetPoint( "BOTTOMRIGHT", opts, "BOTTOMRIGHT", -18, 16 );
MAOptionsResetAll = bResetAll;

opts.count = Label( opts, "", "GameFontDisableSmall" );
opts.count:SetPoint( "TOPRIGHT", opts, "TOPRIGHT", -36, -44 );

------------------------------------------------
-- List contents
------------------------------------------------

local view = {};
local globalResults = nil;

function MoveAnythingOptions_SetGlobalResults( results )
	globalResults = results;
	if( opts:IsVisible() ) then MoveAnythingOptions_Update(); end
end

search:SetScript( "OnTextChanged", function()
	globalResults = nil;
	FauxScrollFrame_SetOffset( MAScrollFrame, 0 );
	MAScrollFrameScrollBar:SetValue( 0 );
	MoveAnythingOptions_Update();
end );
search:SetScript( "OnEnterPressed", function()
	this:ClearFocus();
	local text = this:GetText();
	if( string.len( text ) >= 2 ) then
		MoveAnythingOptions_SetGlobalResults( MoveAnything_SearchGlobalFrames( text, 60 ) );
	end
end );

local function BuildView()
	local text = string.lower( search:GetText() or "" );
	local modOnly = MoveAnything_Get( "modifiedOnly" );
	local list = {};
	if( text == "" and not modOnly ) then
		for i, e in ipairs( MoveAnything_Frames ) do table.insert( list, e ); end
		return list;
	end
	local inList = {};
	for i, e in ipairs( MoveAnything_Frames ) do
		if( e.name ) then
			inList[e.name] = true;
			local match = ( text == "" )
				or string.find( string.lower( e.helpfulName or "" ), text, 1, true )
				or string.find( string.lower( e.name ), text, 1, true );
			if( match and ( not modOnly or MoveAnything_IsModified( e.name ) ) ) then
				table.insert( list, e );
			end
		end
	end
	if( text ~= "" and not modOnly ) then
		if( globalResults ) then
			local extra = {};
			for i, name in ipairs( globalResults ) do
				if( not inList[name] ) then table.insert( extra, { name = name, helpfulName = name, isGlobal = true } ); end
			end
			if( table.getn( extra ) > 0 ) then
				table.insert( list, { helpfulName = "**** Other frames ("..table.getn( extra )..") ****" } );
				for i, e in ipairs( extra ) do table.insert( list, e ); end
			else
				table.insert( list, { helpfulName = "|cff888888No other frames match.|r" } );
			end
		elseif( string.len( text ) >= 2 ) then
			table.insert( list, { helpfulName = "|cff888888Press Enter to search all frames...|r" } );
		end
	end
	return list;
end

function MoveAnythingOptions_Update()
	if( not opts:IsVisible() ) then return; end
	view = BuildView();
	local count = table.getn( view );
	FauxScrollFrame_Update( MAScrollFrame, count, ROWS, ROW_HEIGHT );
	local offset = FauxScrollFrame_GetOffset( MAScrollFrame );
	local partTag = {};
	for i, part in ipairs( MoveAnything_ChangedParts() ) do
		if( part.hidden ) then partTag[ part.owner ] = "part hidden";
		elseif( not partTag[ part.owner ] ) then partTag[ part.owner ] = "part moved"; end
	end

	for i = 1, ROWS do
		local row = UI.rows[i];
		local e = view[ offset + i ];
		row.entry = e;
		if( e ) then
			row:Show();
			if( e.name ) then
				local frame = MoveAnything_GetFrame( e.name );
				local opt = MoveAnything_FindFrameOptions( e.name );
				local moving = MoveAnything_FindMAFrame( e.name );
				local color = "";
				if( not frame ) then color = "|cff777777";
				elseif( moving ) then color = "|cff33ff99";
				elseif( opt and ( opt.movable or opt.hidden ) ) then color = "|cffffffff";
				end
				row.text:SetText( color..( e.helpfulName or e.name ) );
				MoveAnything_RowFont( row.text, false );
				row.bg:Show();
				row.move:Show();

				local tags = "";
				if( not frame ) then tags = "|cff777777n/a|r";
				else
					if( opt and opt.mirror ) then tags = tags.."|cffff9933mirror|r "; end
					if( opt and opt.parent ) then tags = tags.."|cff99ccffparent|r "; end
					if( partTag[ e.name ] ) then tags = tags.."|cffff5555"..partTag[ e.name ].."|r "; end
					if( opt and opt.hidden ) then tags = tags.."|cffff5555hidden|r";
					elseif( opt and opt.movable ) then tags = tags.."|cff33ff99moved|r"; end
				end
				row.status:SetText( tags );

				row.move:SetChecked( moving and 1 or nil );
				if( frame ) then row.move:Enable(); else row.move:Disable(); end
				row.hide:SetChecked( ( opt and opt.hidden ) and 1 or nil );
				if( MoveAnything_NoHide[ e.name ] or not frame ) then row.hide:Hide(); else row.hide:Show(); end
				if( MoveAnything_IsFrameHooked( e.name ) or ( opt and not frame ) ) then row.reset:Show(); else row.reset:Hide(); end
			else
				-- separator / info line
				row.text:SetText( e.helpfulName or "" );
				MoveAnything_RowFont( row.text, true );
				row.status:SetText( "" );
				row.bg:Hide();
				row.move:Hide();
				row.hide:Hide();
				row.reset:Hide();
			end
		else
			row:Hide();
		end
	end

	-- footer state
	if( MoveAnything_UseCharacterSettings ) then cChar:SetChecked( 1 ); else cChar:SetChecked( nil ); end
	modifiedOnly:SetChecked( MoveAnything_Get( "modifiedOnly" ) and 1 or nil );
	cGrid:SetChecked( MoveAnything_Get( "showGrid" ) and 1 or nil );
	cGridMoving:SetChecked( MoveAnything_Get( "gridWhileMoving" ) and 1 or nil );
	cSnapGrid:SetChecked( MoveAnything_Get( "snapGrid" ) and 1 or nil );
	cSnapEdges:SetChecked( MoveAnything_Get( "snapEdges" ) and 1 or nil );
	cSnapFrames:SetChecked( MoveAnything_Get( "snapFrames" ) and 1 or nil );
	cCoords:SetChecked( MoveAnything_Get( "showCoords" ) and 1 or nil );
	cTips:SetChecked( MoveAnything_Get( "tooltips" ) and 1 or nil );
	bGridSize:SetText( tostring( MoveAnything_Get( "gridSize" ) ) );

	local modified = 0;
	if( MoveAnything_FrameOptions ) then
		for name, opt in pairs( MoveAnything_FrameOptions ) do
			if( opt.movable or opt.hidden ) then modified = modified + 1; end
		end
	end
	opts.count:SetText( modified.." modified" );
end

function MoveAnything_OnCheckCharacterSpecific( checked )
	local oldName = MoveAnything_CurrentSettingsName();
	MoveAnything_StopMovingAll();
	MoveAnything_UseCharacterSettings = checked and true or false;
	local newName = MoveAnything_CurrentSettingsName();
	if( MoveAnything_CharacterSettings[newName] == nil ) then
		MoveAnything_CopySettings( oldName, newName );
	else
		MoveAnything_FrameOptions = MoveAnything_CharacterSettings[newName];
		MoveAnything_RefreshPositions();
	end
	MoveAnything_UndoStack = {};
	MoveAnythingOptions_Update();
end

-- jump to a frame in the list
function MoveAnything_ShowInList( name )
	opts:Show();
	search:SetText( name );
end

function MoveAnything_ToggleOptionsMenu()
	if( opts:IsVisible() ) then opts:Hide(); else opts:Show(); end
end

opts:SetScript( "OnShow", function()
	MoveAnythingInspector:Show();
	MoveAnythingOptions_Update();
end );
opts:SetScript( "OnHide", function()
	MoveAnything_CloseMenu();
	this:StopMovingOrSizing();
	MoveAnythingOptions_OnHide();
	if( MoveAnything_ClearHighlight ) then MoveAnything_ClearHighlight(); end
end );

------------------------------------------------
-- Inspector
------------------------------------------------

local insp = Panel( "MoveAnythingInspector", 260, 466, "Inspector" );
insp:SetPoint( "LEFT", opts, "RIGHT", 6, 0 );
insp.header:SetWidth( 200 );
ResizingNudger = insp; -- old name, some macros used it

local function CurName()
	local m = MoveAnything_GetCurrentMover();
	return m and m.tagged and m.tagged:GetName();
end

local function WithCurrent( func )
	return function( a1 )
		local name = CurName();
		if( name ) then func( name, a1 ); else MoveAnything_Error( "Start moving a frame first." ); end
	end;
end

local y = -36;
local function NextRow( h )
	local cur = y;
	y = y - ( h or 24 );
	return cur;
end

-- mover selector
insp.prev = Button( insp, "<", 22, 20, function() MA_Mover( -1 ); end, "Previous mover" );
insp.next = Button( insp, ">", 22, 20, function() MA_Mover( 1 ); end, "Next mover" );
insp.which = Label( insp, "", "GameFontNormalSmall" );
local r = NextRow( 22 );
insp.prev:SetPoint( "TOPLEFT", insp, "TOPLEFT", 16, r );
insp.next:SetPoint( "TOPRIGHT", insp, "TOPRIGHT", -16, r );
insp.which:SetPoint( "TOP", insp, "TOP", 0, r - 4 );
ResizingNudgerTitle = insp.which;

insp.name = Label( insp, "", "GameFontHighlight" );
r = NextRow( 30 );
insp.name:SetPoint( "TOP", insp, "TOP", 0, r );
insp.name:SetWidth( 228 );
insp.name:SetHeight( 28 );

local function LabelAt( text, x, yy )
	local l = Label( insp, text, "GameFontNormalSmall" );
	l:SetPoint( "TOPLEFT", insp, "TOPLEFT", x, yy - 3 );
	return l;
end

local function SetOffsets( name, which, value )
	value = tonumber( value );
	local mover = MoveAnything_FindMAFrame( name );
	local opt = MoveAnything_FindFrameOptions( name );
	if( not value or not opt ) then MoveAnything_Inspector_Refresh(); return; end
	MoveAnything_PushUndo( name );
	opt[which] = value;
	if( mover ) then MoveAnything_SyncMover( mover ); else MoveAnything_ApplyPosition( MoveAnything_GetFrame( name ), opt ); end
	MoveAnything_UpdateMirror( name );
	MoveAnything_Inspector_Refresh();
end

-- offsets
r = NextRow();
LabelAt( "X", 18, r );
insp.x = Edit( insp, 72, WithCurrent( function( name, v ) SetOffsets( name, "x", v ); end ), "X offset", "Offset from the anchor, in the frame's own units. Enter to apply." );
insp.x:SetPoint( "TOPLEFT", insp, "TOPLEFT", 32, r );
LabelAt( "Y", 120, r );
insp.y = Edit( insp, 72, WithCurrent( function( name, v ) SetOffsets( name, "y", v ); end ), "Y offset", "Offset from the anchor, in the frame's own units. Enter to apply." );
insp.y:SetPoint( "TOPLEFT", insp, "TOPLEFT", 134, r );

-- scale / alpha
r = NextRow();
LabelAt( "Scale", 18, r );
insp.scale = Edit( insp, 56, WithCurrent( function( name, v ) MoveAnything_SetFrameScale( name, v ); end ), "Scale", "Enter a scale (0.1 - 5). Ctrl-wheel on the mover also scales." );
insp.scale:SetPoint( "TOPLEFT", insp, "TOPLEFT", 52, r );
LabelAt( "Alpha", 120, r );
insp.alpha = Edit( insp, 56, WithCurrent( function( name, v ) MoveAnything_SetFrameAlpha( name, v ); end ), "Alpha", "Enter an opacity (0 - 1). Shift-wheel on the mover also changes it." );
insp.alpha:SetPoint( "TOPLEFT", insp, "TOPLEFT", 156, r );

-- anchor points
r = NextRow();
LabelAt( "Point", 18, r );
local function CurOpt()
	local name = CurName();
	return name, name and MoveAnything_GetOptions( name );
end
insp.point = Dropdown( insp, 92, {
	points = true,
	current = function()
		local name, opt = CurOpt();
		return opt and ( opt.point or "BOTTOMLEFT" );
	end,
	onPick = function( v )
		local name = CurName();
		if( name ) then MoveAnything_SetAnchor( name, v ); end
	end,
}, "Anchor point", "Which point of the frame is pinned. The frame stays where it is; only the anchor changes, so the frame grows/shrinks from this point.\nClick: pick from a grid   Mouse wheel: step through points" );
insp.point:SetPoint( "TOPLEFT", insp, "TOPLEFT", 52, r );
insp.relPoint = Dropdown( insp, 92, {
	points = true,
	current = function()
		local name, opt = CurOpt();
		return opt and ( opt.relPoint or opt.point or "BOTTOMLEFT" );
	end,
	onPick = function( v )
		local name = CurName();
		if( name ) then MoveAnything_SetAnchor( name, nil, v ); end
	end,
}, "Relative point", "The point on the anchor target the frame is pinned to.\nClick: pick from a grid   Mouse wheel: step through points" );
insp.relPoint:SetPoint( "LEFT", insp.point, "RIGHT", 18, 0 );
insp.arrow = Label( insp, "->", "GameFontNormalSmall" );
insp.arrow:SetPoint( "LEFT", insp.point, "RIGHT", 3, 0 );

-- anchor target
r = NextRow();
LabelAt( "Rel. to", 18, r );
insp.relTo = Label( insp, "", "GameFontHighlightSmall" );
insp.relTo:SetPoint( "TOPLEFT", insp, "TOPLEFT", 60, r - 3 );
insp.relTo:SetWidth( 104 );
insp.relTo:SetHeight( 14 );
insp.relTo:SetJustifyH( "LEFT" );
insp.relToPick = Button( insp, "Pick", 40, 20, WithCurrent( function( name )
	MoveAnything_StartPicker( function( target )
		MoveAnything_SetAnchor( name, nil, nil, target );
	end, "Pick the frame to anchor "..name.." to" );
end ), "Anchor to another frame", "Pin this frame to another frame so it follows it around. Uses the frame finder." );
insp.relToPick:SetPoint( "TOPLEFT", insp, "TOPLEFT", 166, r );
insp.relToClear = Button( insp, "x", 22, 20, WithCurrent( function( name )
	MoveAnything_SetAnchor( name, nil, nil, false );
end ), "Anchor to parent again" );
insp.relToClear:SetPoint( "LEFT", insp.relToPick, "RIGHT", 2, 0 );

-- parent
r = NextRow();
LabelAt( "Parent", 18, r );
insp.parent = Label( insp, "", "GameFontHighlightSmall" );
insp.parent:SetPoint( "TOPLEFT", insp, "TOPLEFT", 60, r - 3 );
insp.parent:SetWidth( 104 );
insp.parent:SetHeight( 14 );
insp.parent:SetJustifyH( "LEFT" );
insp.parentPick = Button( insp, "Pick", 40, 20, function( button )
	local name = CurName();
	if( not name ) then return; end
	if( button == "RightButton" ) then
		MoveAnything_SetParentFrame( name, "UIParent" );
		return;
	end
	MoveAnything_StartPicker( function( target )
		MoveAnything_SetParentFrame( name, target );
	end, "Pick the new parent for "..name );
end, "Reparent", "Give the frame a new parent (it then inherits that frame's visibility, scale and alpha).\nLeft-click: pick with the frame finder\nRight-click: parent to UIParent (escape a hidden parent)" );
insp.parentPick:SetPoint( "TOPLEFT", insp, "TOPLEFT", 166, r );
insp.parentClear = Button( insp, "x", 22, 20, WithCurrent( function( name )
	MoveAnything_SetParentFrame( name, nil );
end ), "Restore the original parent" );
insp.parentClear:SetPoint( "LEFT", insp.parentPick, "RIGHT", 2, 0 );

-- strata + auto anchor
r = NextRow( 26 );
LabelAt( "Strata", 18, r );
insp.strata = Dropdown( insp, 120, {
	values = function()
		local t = { { "ORIGINAL", "Original" } };
		for i, v in ipairs( MoveAnything_Stratas ) do table.insert( t, { v, v } ); end
		return t;
	end,
	current = function()
		local name, opt = CurOpt();
		if( not opt ) then return nil; end
		if( opt.strata ) then return opt.strata; end
		local f = MoveAnything_GetFrame( name );
		return f and f:GetFrameStrata();
	end,
	onPick = function( v )
		local name = CurName();
		if( not name ) then return; end
		if( v == "ORIGINAL" ) then v = nil; end
		MoveAnything_SetFrameStrata( name, v );
	end,
}, "Frame strata", "Draw the frame above / below others. Pick \"Original\" to undo.\nMouse wheel: step through stratas" );
insp.strata:SetPoint( "TOPLEFT", insp, "TOPLEFT", 52, r );
insp.auto = Button( insp, "Auto", 58, 20, WithCurrent( function( name )
	local p = MoveAnything_AutoAnchor( name );
	if( p ) then MoveAnything_Print( name.." anchored "..p.." to the screen." ); end
end ), "Auto anchor", "Anchor the frame to the nearest screen corner / edge / center. Great for frames that change size (buffs, quest tracker): they then grow away from the screen edge." );
insp.auto:SetPoint( "LEFT", insp.strata, "RIGHT", 6, 0 );

-- nudge cluster
r = NextRow( 0 );
local cx, cy = 130, r - 34;
local function Nudge( text, dir, x, yy, tip )
	local b = Button( insp, text, 24, 22, function( button ) MA_Nudge( dir, button ); end, tip,
		"Left: 1px   Shift-left: 10px\nRight: 50px   Shift-right: 250px\nMiddle: one grid step (snap to grid on)" );
	b:SetPoint( "CENTER", insp, "TOPLEFT", x, yy );
	return b;
end
insp.up = Nudge( "^", 1, cx, cy + 22, "Nudge up" );
insp.down = Nudge( "v", 2, cx, cy - 22, "Nudge down" );
insp.left = Nudge( MA_LEFTARROW, 3, cx - 24, cy, "Nudge left" );
insp.right = Nudge( MA_RIGHTARROW, 4, cx + 24, cy, "Nudge right" );
insp.center = Button( insp, "C", 24, 22, function() MA_Center( 0 ); end, "Center on screen" );
insp.center:SetPoint( "CENTER", insp, "TOPLEFT", cx, cy );
insp.centerH = Button( insp, "C-H", 40, 20, function() MA_Center( 1 ); end, "Center horizontally" );
insp.centerH:SetPoint( "CENTER", insp, "TOPLEFT", 48, cy + 11 );
insp.centerV = Button( insp, "C-V", 40, 20, function() MA_Center( 2 ); end, "Center vertically" );
insp.centerV:SetPoint( "CENTER", insp, "TOPLEFT", 48, cy - 11 );
insp.flipH = Button( insp, "Flip H", 52, 20, WithCurrent( function( name ) MoveAnything_Flip( name, "H" ); end ),
	"Flip horizontally", "Move the frame to the mirrored position on the other side of the screen's vertical center line." );
insp.flipH:SetPoint( "CENTER", insp, "TOPLEFT", 214, cy + 11 );
insp.flipV = Button( insp, "Flip V", 52, 20, WithCurrent( function( name ) MoveAnything_Flip( name, "V" ); end ),
	"Flip vertically", "Move the frame to the mirrored position across the screen's horizontal center line." );
insp.flipV:SetPoint( "CENTER", insp, "TOPLEFT", 214, cy - 11 );
y = cy - 40;

-- symmetry
MoveAnything_MirrorAxis = "H";
r = NextRow();
LabelAt( "Mirror", 18, r );
insp.mirror = Label( insp, "", "GameFontHighlightSmall" );
insp.mirror:SetPoint( "TOPLEFT", insp, "TOPLEFT", 60, r - 3 );
insp.mirror:SetWidth( 180 );
insp.mirror:SetHeight( 14 );
insp.mirror:SetJustifyH( "LEFT" );
r = NextRow();
insp.mirrorLink = Button( insp, "Link pair...", 86, 20, WithCurrent( function( name )
	MoveAnything_StartPicker( function( target )
		MoveAnything_LinkMirror( name, target, MoveAnything_MirrorAxis );
	end, "Pick the frame to mirror to "..name );
end ), "Symmetry pair", "Pick a second frame that will always sit at the mirrored position of this one (e.g. Player and Target frames). Moving either moves both." );
insp.mirrorLink:SetPoint( "TOPLEFT", insp, "TOPLEFT", 18, r );
insp.mirrorAxis = Dropdown( insp, 70, {
	values = function()
		return { { "H", "H: left / right" }, { "V", "V: top / bottom" }, { "HV", "HV: through the center" } };
	end,
	current = function() return MoveAnything_MirrorAxis; end,
	onPick = function( v )
		MoveAnything_MirrorAxis = v;
		local name = CurName();
		local opt = name and MoveAnything_FindFrameOptions( name );
		if( opt and opt.mirror ) then
			MoveAnything_LinkMirror( name, opt.mirror, MoveAnything_MirrorAxis );
		end
		MoveAnything_Inspector_Refresh();
	end,
}, "Mirror axis", "H: left / right   V: top / bottom   HV: through the screen center\nMouse wheel: step through axes" );
insp.mirrorAxis:SetPoint( "LEFT", insp.mirrorLink, "RIGHT", 4, 0 );
insp.mirrorUnlink = Button( insp, "Unlink", 64, 20, WithCurrent( function( name ) MoveAnything_UnlinkMirror( name ); end ),
	"Unlink", "Stop mirroring this frame." );
insp.mirrorUnlink:SetPoint( "LEFT", insp.mirrorAxis, "RIGHT", 4, 0 );

-- actions
r = NextRow( 26 );
insp.gridSnap = Button( insp, "To grid", 56, 20, function() MoveAnything_SnapCurrentToGrid(); end,
	"Align to grid", "Snap the selected frame to the nearest grid lines." );
insp.gridSnap:SetPoint( "TOPLEFT", insp, "TOPLEFT", 18, r );
insp.undo = Button( insp, "Undo", 48, 20, function() MoveAnything_Undo(); end, "Undo" );
insp.undo:SetPoint( "LEFT", insp.gridSnap, "RIGHT", 4, 0 );
insp.done = Button( insp, "Done", 48, 20, WithCurrent( function( name ) MoveAnything_StopMoving( name ); end ),
	"Done", "Stop moving this frame (keeps its position)." );
insp.done:SetPoint( "LEFT", insp.undo, "RIGHT", 4, 0 );
insp.reset = Button( insp, "Reset", 52, 20, WithCurrent( function( name ) MoveAnything_ResetFrameOptions( name ); end ),
	"Reset", "Put the frame back where it was originally." );
insp.reset:SetPoint( "LEFT", insp.done, "RIGHT", 4, 0 );

-- mouse-over info
r = NextRow( 0 );
insp.mouseover = Label( insp, "", "GameFontNormalSmall" );
insp.mouseover:SetPoint( "TOPLEFT", insp, "TOPLEFT", 18, r - 4 );
insp.mouseover:SetWidth( 224 );
insp.mouseover:SetJustifyH( "LEFT" );
ResizingNudgerMouseOver = insp.mouseover;

local function SetEdit( e, text )
	if( not e.hasFocus ) then e:SetText( text ); end
end

function MoveAnything_Inspector_Refresh()
	if( not insp:IsVisible() ) then return; end
	local active = MoveAnything_GetActiveMovers();
	local n = table.getn( active );
	local mover = MoveAnything_GetCurrentMover();
	if( not mover and n > 0 ) then
		mover = active[1];
		CurrentMover = mover:GetID();
	end
	local idx = 0;
	for i, m in ipairs( active ) do
		if( m == mover ) then idx = i; end
	end
	insp.axisText = "Axis: "..MoveAnything_MirrorAxis;
	insp.mirrorAxis:SetText( insp.axisText );

	if( not mover ) then
		insp.which:SetText( "No frame selected" );
		insp.name:SetText( "|cff888888Tick 'Move' in the list, right-click a row\nor use Find frame.|r" );
		SetEdit( insp.x, "" ); SetEdit( insp.y, "" ); SetEdit( insp.scale, "" ); SetEdit( insp.alpha, "" );
		insp.point:SetText( "-" ); insp.relPoint:SetText( "-" ); insp.strata:SetText( "-" );
		insp.relTo:SetText( "" ); insp.parent:SetText( "" ); insp.mirror:SetText( "" );
		return;
	end
	insp.which:SetText( "Mover "..idx.." / "..n );
	local tag = mover.tagged;
	local name = tag:GetName();
	local opt = MoveAnything_GetOptions( name );
	if( mover.helpfulName and mover.helpfulName ~= name ) then
		insp.name:SetText( mover.helpfulName.."\n|cff888888"..name.."|r" );
	else
		insp.name:SetText( name );
	end
	SetEdit( insp.x, string.format( "%.1f", opt.x or 0 ) );
	SetEdit( insp.y, string.format( "%.1f", opt.y or 0 ) );
	SetEdit( insp.scale, string.format( "%.2f", MAGetScale( tag ) ) );
	SetEdit( insp.alpha, string.format( "%.2f", tag:GetAlpha() ) );
	local point = opt.point or "BOTTOMLEFT";
	insp.point:SetText( point );
	insp.relPoint:SetText( opt.relPoint or point );
	local rel = MoveAnything_GetRelativeFrame( tag, opt );
	if( opt.relTo ) then
		insp.relTo:SetText( opt.relTo );
	else
		insp.relTo:SetText( "|cff888888"..( rel:GetName() or "(unnamed)" ).."|r" );
	end
	local p = tag:GetParent();
	if( opt.parent ) then
		insp.parent:SetText( opt.parent );
	else
		insp.parent:SetText( "|cff888888"..( ( p and p:GetName() ) or "(none)" ).."|r" );
	end
	if( opt.strata ) then
		insp.strata:SetText( opt.strata );
	else
		insp.strata:SetText( tag:GetFrameStrata() );
	end
	if( opt.mirror ) then
		insp.mirror:SetText( "|cffff9933"..opt.mirror.."|r ("..( opt.mirrorAxis or "H" )..")" );
	else
		insp.mirror:SetText( "|cff888888none|r" );
	end
end

local function MouseOverText()
	local obj = GetMouseFocus();
	local text = "Mouse over: ";
	local guard = 0;
	if( obj and obj ~= WorldFrame and not MoveAnything_IsOwnFrame( obj ) ) then
		text = text.."|cffffffff"..( obj:GetName() or "(unnamed)" ).."|r";
		local p = obj:GetParent();
		local label = "Parent";
		while( p and p ~= UIParent and p ~= WorldFrame and guard < 2 ) do
			text = text.."\n"..label..": |cffcccccc"..( p:GetName() or "(unnamed)" ).."|r";
			p = p:GetParent();
			label = "Parent's parent";
			guard = guard + 1;
		end
	end
	return text;
end

insp:SetScript( "OnUpdate", function()
	this.elapsed = ( this.elapsed or 0 ) + arg1;
	if( this.elapsed < 0.1 ) then return; end
	this.elapsed = 0;
	this.mouseover:SetText( MouseOverText() );
end );
insp:SetScript( "OnShow", function()
	MoveAnything_Inspector_Refresh();
end );
insp:SetScript( "OnHide", function()
	MoveAnything_CloseMenu();
	this:StopMovingOrSizing();
end );

-- kept for anything that still calls the old nudger API
function MA_NudgerOnUpdate()
	insp.mouseover:SetText( MouseOverText() );
end

------------------------------------------------
-- One refresh for everything
------------------------------------------------

function MoveAnything_UpdateUI()
	if( opts:IsVisible() ) then MoveAnythingOptions_Update(); end
	MoveAnything_Inspector_Refresh();
	if( MoveAnything_UpdateGridVisibility ) then MoveAnything_UpdateGridVisibility(); end
end
