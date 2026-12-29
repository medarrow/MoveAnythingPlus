--[[
	MoveAnythingPlus - pfUI skin.

	When pfUI is loaded, MoveAnything+ registers itself as a pfUI skin ("MoveAnything") so it
	shows up (and can be turned off) in pfUI's own skin settings. The skin uses pfUI's own API
	(CreateBackdrop, SkinButton, SkinCheckbox, ...) so it follows the user's pfUI border, color
	and font settings exactly like pfUI's Blizzard skins do.
]]

MoveAnything_Skinned = false;

local function Api()
	return pfUI and pfUI.api;
end

-- pfQuest (without pfUI) provides a partial pfUI.api flagged api.emulated. It has CreateBackdrop
-- and SkinButton but not SkinCloseButton, so require every function the skin calls unguarded.
local REQUIRED_API = { "CreateBackdrop", "SkinButton", "SkinCheckbox", "SkinCloseButton" };

local function SkinnableApi( api )
	if( not api or api.emulated ) then return false; end
	for i, name in ipairs( REQUIRED_API ) do
		if( type( api[name] ) ~= "function" ) then return false; end
	end
	return true;
end

local function ClassColor()
	local _, class = UnitClass( "player" );
	local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class];
	if( c ) then return c.r, c.g, c.b; end
	return 0.3, 0.8, 1;
end

local function PfFont( fs, delta )
	if( not fs or not fs.GetFont or not pfUI.font_default ) then return; end
	local _, size = fs:GetFont();
	local base = ( pfUI_config and pfUI_config.global and tonumber( pfUI_config.global.font_size ) ) or 12;
	size = base + ( delta or 0 );
	if( fs.MASmall ) then size = size - 1; end
	fs:SetFont( pfUI.font_default, size, "OUTLINE" );
end

-- list rows switch between a normal and a small font; keep pfUI's font when skinned
function MoveAnything_RowFont( fs, small )
	if( MoveAnything_Skinned and pfUI and pfUI.font_default ) then
		fs.MASmall = small;
		PfFont( fs );
	elseif( small ) then
		fs:SetFontObject( GameFontNormalSmall );
	else
		fs:SetFontObject( GameFontNormal );
	end
end

local function SkinPanel( api, f )
	if( not f or f.MApfSkinned ) then return; end
	f.MApfSkinned = true;
	f:SetBackdrop( nil );
	api.CreateBackdrop( f, nil, true, 0.85 );
	if( api.CreateBackdropShadow ) then api.CreateBackdropShadow( f ); end
	if( f.header ) then f.header:Hide(); end
	if( f.title ) then
		f.title:ClearAllPoints();
		f.title:SetPoint( "TOP", f, "TOP", 0, -10 );
		PfFont( f.title, 1 );
	end
	if( f.close ) then
		api.SkinCloseButton( f.close, f, -6, -6 );
	end
end

-- movers are created on demand, so this is also called from MoveAnything_GetMover
function MoveAnything_SkinMover( m )
	if( not MoveAnything_Skinned or not m or m.MApfSkinned ) then return; end
	local api = Api();
	if( not SkinnableApi( api ) ) then return; end
	m.MApfSkinned = true;
	local r, g, b = ClassColor();
	local bd = getglobal( m:GetName().."Backdrop" );
	if( bd ) then
		api.CreateBackdrop( bd, nil, true );
		bd:SetBackdropColor( r, g, b, 0.30 );
		bd:SetBackdropBorderColor( r, g, b, 1 );
		PfFont( getglobal( bd:GetName().."MovingFrameName" ) );
		local coords = getglobal( bd:GetName().."Coords" );
		if( coords ) then coords.MASmall = true; PfFont( coords ); end
	end
	local sides = { "TOP", "LEFT", "BOTTOM", "RIGHT" };
	for i, side in ipairs( sides ) do
		local h = getglobal( m:GetName().."Resize_"..side );
		if( h ) then
			api.CreateBackdrop( h, nil, true );
			h:SetBackdropColor( 1, 0.82, 0, 0.9 );
			h:SetBackdropBorderColor( 0, 0, 0, 1 );
		end
	end
end

function MoveAnything_ApplyPfUISkin()
	if( MoveAnything_Skinned ) then return; end
	local api = Api();
	if( not SkinnableApi( api ) ) then return; end
	MoveAnything_Skinned = true;
	local UI = MoveAnything_UI;
	local r, g, b = ClassColor();

	for i, f in ipairs( UI.panels ) do
		SkinPanel( api, f );
	end

	for i, btn in ipairs( UI.buttons ) do
		api.SkinButton( btn );
	end

	for i, c in ipairs( UI.checks ) do
		api.SkinCheckbox( c, 18 );
	end

	for i, e in ipairs( UI.edits ) do
		e:SetBackdrop( nil );
		api.CreateBackdrop( e, nil, true );
		e:SetFont( pfUI.font_default, ( tonumber( pfUI_config.global.font_size ) or 12 ) - 1, "OUTLINE" );
	end

	for i, sb in ipairs( UI.scrollbars ) do
		if( sb and api.SkinScrollbar ) then api.SkinScrollbar( sb ); end
	end

	for i, row in ipairs( UI.rows ) do
		if( row.bg ) then
			row.bg:SetBackdrop( nil );
			api.CreateBackdrop( row.bg, nil, true );
			row.bg:SetBackdropColor( 0.08, 0.08, 0.08, 0.9 );
		end
		if( row.status ) then row.status.MASmall = true; end
	end

	for i, fs in ipairs( UI.fonts ) do
		PfFont( fs );
	end

	-- dropdown menu
	local menu = MoveAnything_Menu;
	if( menu ) then
		menu:SetBackdrop( nil );
		api.CreateBackdrop( menu, nil, true );
		if( api.CreateBackdropShadow ) then api.CreateBackdropShadow( menu ); end
		-- nearly opaque: the menu sits on top of other controls, which must not show through
		local br, bg, bb = menu:GetBackdropColor();
		menu:SetBackdropColor( br or 0, bg or 0, bb or 0, 0.97 );
		if( menu.backdrop and menu.backdrop.SetBackdropColor ) then
			local r2, g2, b2 = menu.backdrop:GetBackdropColor();
			menu.backdrop:SetBackdropColor( r2 or 0, g2 or 0, b2 or 0, 0.97 );
		end
	end

	-- frame finder
	local hl = MoveAnything_PickerHighlight;
	if( hl ) then
		hl:SetBackdrop( nil );
		api.CreateBackdrop( hl, nil, true );
		hl:SetBackdropColor( r, g, b, 0.25 );
		hl:SetBackdropBorderColor( r, g, b, 1 );
		PfFont( hl.label );
	end
	local info = MoveAnything_PickerInfo;
	if( info ) then
		info:SetBackdrop( nil );
		api.CreateBackdrop( info, nil, true, 0.9 );
		if( api.CreateBackdropShadow ) then api.CreateBackdropShadow( info ); end
		info.text.MASmall = true;
		PfFont( info.text );
	end

	-- the game menu button is skinned by pfUI's thirdparty module already; just make sure
	if( GameMenuButtonMoveAnything and not GameMenuButtonMoveAnything.backdrop and api.SkinButton ) then
		api.SkinButton( GameMenuButtonMoveAnything );
	end

	-- movers that already exist
	for i, m in ipairs( MoveAnything_Movers ) do
		MoveAnything_SkinMover( m );
	end
end

------------------------------------------------
-- Registration with pfUI
------------------------------------------------

local registered = false;

local function SkinDisabledInPfUI()
	return pfUI_config and pfUI_config.disabled and pfUI_config.disabled["skin_MoveAnything"] == "1";
end

local function Register()
	if( registered or not pfUI ) then return; end
	if( not pfUI.bootup and SkinDisabledInPfUI() ) then
		-- pfUI already booted and the user turned this skin off
		registered = true;
		return;
	end
	if( pfUI.RegisterSkin ) then
		registered = true;
		-- pfUI calls this (with its own environment) once its config is loaded,
		-- unless the user disabled the "MoveAnything" skin in pfUI's settings
		pfUI:RegisterSkin( "MoveAnything", "vanilla:tbc", function()
			MoveAnything_ApplyPfUISkin();
		end );
	end
end

-- pfUI is an optional dependency, so it is normally loaded before us
Register();

-- fallback for setups where pfUI loaded after us or skipped the registration
function MoveAnything_OnEnterWorld()
	Register();
	if( not MoveAnything_Skinned and SkinnableApi( Api() ) and pfUI_config and not SkinDisabledInPfUI() ) then
		if( not pfUI.skin or not pfUI.skin["MoveAnything"] or not pfUI.bootup ) then
			MoveAnything_ApplyPfUISkin();
		end
	end
end
