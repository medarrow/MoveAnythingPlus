--[[
	MoveAnythingPlus - grid overlay, snapping and alignment guides.

	All coordinates here are UIParent units measured from UIParent's bottom-left.
	The grid is centered on the screen so that symmetric layouts line up on both sides.
]]

------------------------------------------------
-- Grid overlay
------------------------------------------------

local grid = CreateFrame( "Frame", "MoveAnythingGrid", UIParent );
grid:SetAllPoints( UIParent );
grid:SetFrameStrata( "BACKGROUND" );
grid:EnableMouse( false );
grid:Hide();
grid.MAInternal = true;
grid.lines = {};
grid.used = 0;

local function GridLine( i )
	local t = grid.lines[i];
	if( not t ) then
		t = grid:CreateTexture( nil, "BACKGROUND" );
		grid.lines[i] = t;
	end
	return t;
end

local function AddLine( vertical, pos, r, g, b, a, thick )
	grid.used = grid.used + 1;
	local t = GridLine( grid.used );
	t:SetTexture( r, g, b, a );
	t:ClearAllPoints();
	if( vertical ) then
		t:SetPoint( "TOPLEFT", grid, "TOPLEFT", pos - thick / 2, 0 );
		t:SetPoint( "BOTTOMLEFT", grid, "BOTTOMLEFT", pos - thick / 2, 0 );
		t:SetWidth( thick );
	else
		t:SetPoint( "BOTTOMLEFT", grid, "BOTTOMLEFT", 0, pos - thick / 2 );
		t:SetPoint( "BOTTOMRIGHT", grid, "BOTTOMRIGHT", 0, pos - thick / 2 );
		t:SetHeight( thick );
	end
	t:Show();
end

function MoveAnything_DrawGrid()
	local size = MoveAnything_Get( "gridSize" ) or 32;
	if( size < 4 ) then size = 4; end
	local W, H = UIParent:GetWidth(), UIParent:GetHeight();
	local cx, cy = W / 2, H / 2;
	-- a line that is exactly one physical pixel wide
	local px = 1 / UIParent:GetEffectiveScale();
	if( px < 0.5 ) then px = 0.5; end

	grid.used = 0;
	local k = 1;
	while( cx - k * size > 0 ) do
		local major = ( math.floor( k / 4 ) * 4 == k );
		local a = major and 0.28 or 0.14;
		AddLine( true, cx - k * size, 1, 1, 1, a, px );
		AddLine( true, cx + k * size, 1, 1, 1, a, px );
		k = k + 1;
	end
	k = 1;
	while( cy - k * size > 0 ) do
		local major = ( math.floor( k / 4 ) * 4 == k );
		local a = major and 0.28 or 0.14;
		AddLine( false, cy - k * size, 1, 1, 1, a, px );
		AddLine( false, cy + k * size, 1, 1, 1, a, px );
		k = k + 1;
	end
	-- center lines (symmetry axes)
	AddLine( true, cx, 1, 0.2, 0.2, 0.6, px * 2 );
	AddLine( false, cy, 1, 0.2, 0.2, 0.6, px * 2 );
	-- thirds help with symmetric unit frame layouts
	AddLine( true, W / 3, 0.3, 0.8, 1, 0.25, px );
	AddLine( true, W * 2 / 3, 0.3, 0.8, 1, 0.25, px );

	for i = grid.used + 1, table.getn( grid.lines ) do
		grid.lines[i]:Hide();
	end
	grid.drawnFor = size..":"..W..":"..H;
end

function MoveAnything_UpdateGridVisibility()
	local show = MoveAnything_Get( "showGrid" );
	if( not show and MoveAnything_Get( "gridWhileMoving" ) and MoveAnything_GetActiveMovers ) then
		show = table.getn( MoveAnything_GetActiveMovers() ) > 0;
	end
	if( show ) then
		local key = ( MoveAnything_Get( "gridSize" ) or 32 )..":"..UIParent:GetWidth()..":"..UIParent:GetHeight();
		if( grid.drawnFor ~= key ) then MoveAnything_DrawGrid(); end
		grid:Show();
	else
		grid:Hide();
	end
end

function MoveAnything_ToggleGrid()
	MoveAnything_Set( "showGrid", not MoveAnything_Get( "showGrid" ) );
	MoveAnything_UpdateGridVisibility();
	if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
end

-- redraw if the UI scale / resolution changes
grid:SetScript( "OnSizeChanged", function()
	if( this:IsVisible() ) then MoveAnything_DrawGrid(); end
end);

MoveAnything_GridSizes = { 8, 12, 16, 20, 24, 32, 40, 48, 64, 96, 128 };

function MoveAnything_CycleGridSize( dir )
	local cur = MoveAnything_Get( "gridSize" ) or 32;
	local sizes = MoveAnything_GridSizes;
	local n = table.getn( sizes );
	local idx = 1;
	for i = 1, n do
		if( sizes[i] <= cur ) then idx = i; end
	end
	idx = idx + ( dir or 1 );
	if( idx > n ) then idx = 1; elseif( idx < 1 ) then idx = n; end
	MoveAnything_Set( "gridSize", sizes[idx] );
	MoveAnything_UpdateGridVisibility();
	if( MoveAnything_UpdateUI ) then MoveAnything_UpdateUI(); end
end

------------------------------------------------
-- Alignment guides (shown while a snap is active)
------------------------------------------------

local guides = CreateFrame( "Frame", "MoveAnythingGuides", UIParent );
guides:SetAllPoints( UIParent );
guides:SetFrameStrata( "FULLSCREEN_DIALOG" );
guides:EnableMouse( false );
guides.MAInternal = true;
guides.v = guides:CreateTexture( nil, "OVERLAY" );
guides.v:SetTexture( 1, 0.82, 0, 0.9 );
guides.v:SetWidth( 1 );
guides.v:Hide();
guides.h = guides:CreateTexture( nil, "OVERLAY" );
guides.h:SetTexture( 1, 0.82, 0, 0.9 );
guides.h:SetHeight( 1 );
guides.h:Hide();

local function ShowGuide( vertical, pos )
	local t = vertical and guides.v or guides.h;
	t:ClearAllPoints();
	if( vertical ) then
		t:SetPoint( "TOPLEFT", guides, "TOPLEFT", pos, 0 );
		t:SetPoint( "BOTTOMLEFT", guides, "BOTTOMLEFT", pos, 0 );
	else
		t:SetPoint( "BOTTOMLEFT", guides, "BOTTOMLEFT", 0, pos );
		t:SetPoint( "BOTTOMRIGHT", guides, "BOTTOMRIGHT", 0, pos );
	end
	t:Show();
end

function MoveAnything_HideGuides()
	guides.v:Hide();
	guides.h:Hide();
end

------------------------------------------------
-- Snapping
------------------------------------------------

-- nearest grid line to v (grid lines are centered on 'center')
local function NearestGridLine( v, center, size )
	return center + math.floor( ( v - center ) / size + 0.5 ) * size;
end

-- snap a rectangle's edges / center to the grid; returns the new left, bottom
function MoveAnything_SnapToGridRect( l, b, w, h )
	local size = MoveAnything_Get( "gridSize" ) or 32;
	local cx, cy = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2;
	local bestDX, bestDY = nil, nil;
	local edgesX = { l, l + w / 2, l + w };
	local edgesY = { b, b + h / 2, b + h };
	for i = 1, 3 do
		local dx = NearestGridLine( edgesX[i], cx, size ) - edgesX[i];
		if( not bestDX or math.abs( dx ) < math.abs( bestDX ) ) then bestDX = dx; end
		local dy = NearestGridLine( edgesY[i], cy, size ) - edgesY[i];
		if( not bestDY or math.abs( dy ) < math.abs( bestDY ) ) then bestDY = dy; end
	end
	return l + bestDX, b + bestDY;
end

-- collect magnet lines: screen edges / center / thirds and the edges of other movers & frames
local function CollectTargets( mover )
	local W, H = UIParent:GetWidth(), UIParent:GetHeight();
	local xs, ys = {}, {};
	if( MoveAnything_Get( "snapEdges" ) ) then
		table.insert( xs, 0 ); table.insert( xs, W / 2 ); table.insert( xs, W );
		table.insert( ys, 0 ); table.insert( ys, H / 2 ); table.insert( ys, H );
	end
	if( MoveAnything_Get( "snapFrames" ) ) then
		for i, m in ipairs( MoveAnything_GetActiveMovers() ) do
			if( m ~= mover and m:GetLeft() ) then
				local l, b, w, h = m:GetLeft(), m:GetBottom(), m:GetWidth(), m:GetHeight();
				table.insert( xs, l ); table.insert( xs, l + w / 2 ); table.insert( xs, l + w );
				table.insert( ys, b ); table.insert( ys, b + h / 2 ); table.insert( ys, b + h );
			end
		end
		-- frames that were moved earlier but don't have a mover open right now
		if( MoveAnything_FrameOptions ) then
			local tag = mover.tagged;
			for name, opt in pairs( MoveAnything_FrameOptions ) do
				if( opt.movable and not opt.hidden ) then
					local f = MoveAnything_GetFrame( name );
					if( f and f ~= tag and f:IsVisible() and not MoveAnything_FindMAFrame( name ) ) then
						local l, b, w, h = MoveAnything_GetVisualRect( f );
						if( l and w > 2 and h > 2 ) then
							table.insert( xs, l ); table.insert( xs, l + w / 2 ); table.insert( xs, l + w );
							table.insert( ys, b ); table.insert( ys, b + h / 2 ); table.insert( ys, b + h );
						end
					end
				end
			end
		end
	end
	return xs, ys;
end

-- find the smallest move (within threshold) that puts one of the edges on one of the targets
local function BestMagnet( edges, targets, threshold )
	local best, line = nil, nil;
	for i, e in ipairs( edges ) do
		for j, t in ipairs( targets ) do
			local d = t - e;
			if( math.abs( d ) <= threshold and ( not best or math.abs( d ) < math.abs( best ) ) ) then
				best, line = d, t;
			end
		end
	end
	return best, line;
end

-- called every frame while dragging a mover
function MoveAnything_Snap( mover, l, b )
	local w, h = mover:GetWidth(), mover:GetHeight();
	local threshold = MoveAnything_Get( "snapThreshold" ) or 8;
	local xs, ys = CollectTargets( mover );

	local dx, lineX = BestMagnet( { l, l + w / 2, l + w }, xs, threshold );
	local dy, lineY = BestMagnet( { b, b + h / 2, b + h }, ys, threshold );

	if( MoveAnything_Get( "snapGrid" ) ) then
		local gl, gb = MoveAnything_SnapToGridRect( l, b, w, h );
		if( not dx ) then dx = gl - l; end
		if( not dy ) then dy = gb - b; end
	end

	if( lineX ) then ShowGuide( true, lineX ); else guides.v:Hide(); end
	if( lineY ) then ShowGuide( false, lineY ); else guides.h:Hide(); end

	return l + ( dx or 0 ), b + ( dy or 0 );
end
