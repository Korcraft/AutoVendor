-- Markers: the look shared by every AutoVendor marker on a bag slot -- an
-- outline (dotted = one-time, solid = permanent list) plus a soft, steady
-- glow, and the corner icons. Used by the default bags (DefaultBags.lua) and
-- Baganator (AutoVendor.lua, BagSpace.lua).
--   protect once (Alt+right-click)       red dotted outline + X
--   whitelist   (Ctrl+Alt+right-click)   red solid outline + X
--   sell once   (Alt+left-click)         gold dotted outline + coin
--   blacklist   (Ctrl+Alt+left-click)    gold solid outline + coin
--   bank once   (Shift+Alt+right-click)  blue dotted outline + bank icon
--   bank list   (Shift+Alt+left-click)   blue solid outline + bank icon
--   delete suggestion                    hot pink dotted outline
-- Each of the outline colours can be changed in /av (AutoVendorDB.colors);
-- markers already drawn pick up a change straight away.
-- The outlines above are the "Default" style. In /av
-- (AutoVendorDB.settings.markerStyle) every marker but the delete suggestion
-- can be switched to:
--   Dotted   dotted outline
--   Thin     solid outline
--   Brackets an L in each corner (8 px arms)
--   Slits    a short line (12 px) in the middle of each edge
--   Squares  a small square in each corner, no outline
-- The glow can be turned off for any style (.markerGlow), and the corner
-- icons too (.markerIcons). A slider sets the outline's thickness
-- (.borderSize, px), or with Squares the squares' size (.squareSize, px).
-- The delete suggestion always keeps the original look, glow included.

local _, ns = ...

local DASH, GAP, THICKNESS = 4, 3, 2 -- THICKNESS: the delete suggestion's outline
local BRACKET = 8 -- the Brackets style's arm length
local SLIT = 12 -- the Slits style's line length
local GLOW_SCALE = 1.75 -- the glow texture's bright ring sits well inside its edges

ns.MARKER_STYLES = { -- in the order the settings page shows them
	{ key = "default", label = "Default" },
	{ key = "dotted", label = "Dotted" },
	{ key = "thin", label = "Thin" },
	{ key = "brackets", label = "Brackets" },
	{ key = "slits", label = "Slits" },
	{ key = "squares", label = "Squares" },
}
local STYLE_KNOWN = {}
for _, s in ipairs(ns.MARKER_STYLES) do STYLE_KNOWN[s.key] = true end

-- The player's marker style, or "default".
function ns.MarkerStyle()
	local saved = AutoVendorDB and AutoVendorDB.settings and AutoVendorDB.settings.markerStyle
	return STYLE_KNOWN[saved] and saved or "default"
end

local function iconsShown()
	return not (AutoVendorDB and AutoVendorDB.settings and AutoVendorDB.settings.markerIcons == false)
end

local function glowShown()
	return not (AutoVendorDB and AutoVendorDB.settings and AutoVendorDB.settings.markerGlow == false)
end

-- The two sliders' ranges (Settings.lua builds them from these).
ns.BORDER_SIZE = { min = 1, max = 4, step = 1, default = 2 } -- px
ns.SQUARE_SIZE = { min = 1, max = 6, step = 1, default = 3 } -- px

local function sizeSetting(key, spec)
	local v = AutoVendorDB and AutoVendorDB.settings and AutoVendorDB.settings[key]
	if type(v) ~= "number" then return spec.default end
	return math.max(spec.min, math.min(spec.max, v))
end

ns.MARKER_COLORS = { -- in the order the settings page shows them, 3 per row
	{ key = "whitelist", label = "Whitelist", default = { 0.9, 0.1, 0.1 } },
	{ key = "blacklist", label = "Blacklist", default = { 1, 0.82, 0 } },
	{ key = "bankList", label = "Bank list", default = { 0.25, 0.6, 1 } },
	{ key = "protectOnce", label = "Protect once", default = { 0.9, 0.1, 0.1 } },
	{ key = "sellOnce", label = "Sell once", default = { 1, 0.82, 0 } },
	{ key = "bankOnce", label = "Bank once", default = { 0.25, 0.6, 1 } },
	{ key = "suggest", label = "Delete suggestion", default = { 1, 0.2, 0.6 } },
}
local DEFAULT_COLOR = {}
for _, c in ipairs(ns.MARKER_COLORS) do DEFAULT_COLOR[c.key] = c.default end

-- The colour ({ r, g, b }) for one kind of marker: the player's pick, or the default.
function ns.MarkerColor(key)
	local saved = AutoVendorDB and AutoVendorDB.colors and AutoVendorDB.colors[key]
	if type(saved) == "table" and saved[1] and saved[2] and saved[3] then return saved end
	return DEFAULT_COLOR[key]
end

local redraws = {} -- one per outline and corner icon built

-- Redraws every marker already drawn (after a colour, style or icon change).
function ns.RedrawMarkers()
	for _, redraw in ipairs(redraws) do redraw() end
end

-- r = nil puts that marker back to its default colour.
function ns.SetMarkerColor(key, r, g, b)
	AutoVendorDB.colors = AutoVendorDB.colors or {}
	AutoVendorDB.colors[key] = r and { r, g, b } or nil
	ns.RedrawMarkers()
	if ns.RefreshLists then ns.RefreshLists() end
end

-- Texture number `used` from `pool`, made on `box` the first time, in `color`.
local function poolTexture(box, pool, used, color)
	local t = pool[used]
	if not t then
		t = box:CreateTexture(nil, "OVERLAY", nil, 7)
		pool[used] = t
	end
	t:SetColorTexture(color[1], color[2], color[3], 1)
	t:ClearAllPoints()
	t:Show()
	return t
end

-- Lays dashes along one edge of `box`, reusing textures from `pool`. A solid
-- edge is one dash the whole length.
local function layoutEdge(box, pool, used, color, horizontal, length, anchor, solid, thickness)
	local dash = solid and length or DASH
	local count = solid and 1 or math.max(1, math.floor((length + GAP) / (DASH + GAP)))
	local span = count * dash + (count - 1) * GAP
	local start = math.floor((length - span) / 2)
	for i = 0, count - 1 do
		used = used + 1
		local t = poolTexture(box, pool, used, color)
		local offset = start + i * (dash + GAP)
		if horizontal then
			t:SetSize(dash, thickness)
			t:SetPoint(anchor, box, anchor, offset, 0)
		else
			t:SetSize(thickness, dash)
			t:SetPoint(anchor, box, anchor, 0, -offset)
		end
	end
	return used
end

local CORNERS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
local EDGES = { "TOP", "BOTTOM", "LEFT", "RIGHT" }

-- Returns a frame (show/hide it as a whole) holding an outline around
-- `anchorTo` and a glow behind it: dotted for one-time marks and the delete
-- suggestion, solid (`solid` = true) for the permanent lists. `parent` owns
-- it, so if a parent is hidden (e.g. a Baganator corner widget), the marker
-- hides with it. `colorKey` is one of the ns.MARKER_COLORS keys. `styled` =
-- true follows the player's marker style; without it (the delete suggestion)
-- it always looks the original way.
function ns.CreateOutline(parent, anchorTo, colorKey, solid, styled)
	local box = CreateFrame("Frame", nil, parent)
	box:SetAllPoints(anchorTo)
	box:SetFrameLevel(anchorTo:GetFrameLevel() + 2)

	local glow = box:CreateTexture(nil, "OVERLAY", nil, 6)
	glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	glow:SetBlendMode("ADD")
	glow:SetPoint("CENTER", box, "CENTER")

	local pool = {}
	local function layout()
		local w, h = box:GetSize()
		if not w or w <= 0 or not h or h <= 0 then return end
		local color = ns.MarkerColor(colorKey)
		local style = styled and ns.MarkerStyle() or "default"
		glow:SetShown(not styled or glowShown())
		glow:SetVertexColor(color[1], color[2], color[3], 0.9)
		glow:SetSize(w * GLOW_SCALE, h * GLOW_SCALE)
		local used = 0
		local thickness = styled and sizeSetting("borderSize", ns.BORDER_SIZE) or THICKNESS
		if style == "squares" then
			local size = sizeSetting("squareSize", ns.SQUARE_SIZE)
			for _, corner in ipairs(CORNERS) do
				used = used + 1
				local t = poolTexture(box, pool, used, color)
				t:SetSize(size, size)
				t:SetPoint(corner, box, corner)
			end
		elseif style == "brackets" then
			-- Two arms from each corner, one along each edge.
			for _, corner in ipairs(CORNERS) do
				for _, horizontal in ipairs({ true, false }) do
					used = used + 1
					local t = poolTexture(box, pool, used, color)
					if horizontal then t:SetSize(BRACKET, thickness) else t:SetSize(thickness, BRACKET) end
					t:SetPoint(corner, box, corner)
				end
			end
		elseif style == "slits" then
			for _, edge in ipairs(EDGES) do
				used = used + 1
				local t = poolTexture(box, pool, used, color)
				if edge == "TOP" or edge == "BOTTOM" then t:SetSize(SLIT, thickness) else t:SetSize(thickness, SLIT) end
				t:SetPoint(edge, box, edge)
			end
		else
			local edgeSolid = style == "thin" or (style == "default" and solid)
			used = layoutEdge(box, pool, used, color, true, w, "TOPLEFT", edgeSolid, thickness)
			used = layoutEdge(box, pool, used, color, true, w, "BOTTOMLEFT", edgeSolid, thickness)
			used = layoutEdge(box, pool, used, color, false, h, "TOPLEFT", edgeSolid, thickness)
			used = layoutEdge(box, pool, used, color, false, h, "TOPRIGHT", edgeSolid, thickness)
		end
		for i = used + 1, #pool do pool[i]:Hide() end
	end
	box:SetScript("OnSizeChanged", layout)
	layout()
	redraws[#redraws + 1] = layout

	return box
end

-- Both corner markers return the small corner frame (which Baganator places
-- as a corner widget); the outline hangs off it but covers the whole slot.
-- Turning the icons off hides only the icon, never that frame, so the
-- outline stays.

local function trackIcon(icon)
	local function apply() icon:SetShown(iconsShown()) end
	apply()
	redraws[#redraws + 1] = apply
end

-- Protect marker: an X in the corner plus an outline (solid = whitelist).
function ns.CreateProtectMarker(parent, anchorTo, solid)
	local xFrame = CreateFrame("Frame", nil, parent)
	xFrame:SetSize(16, 16)
	xFrame:SetPoint("TOPLEFT", anchorTo, "TOPLEFT")
	xFrame:SetFrameLevel(anchorTo:GetFrameLevel() + 3)
	local x = xFrame:CreateTexture(nil, "OVERLAY", nil, 7)
	x:SetAllPoints()
	x:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
	trackIcon(x)
	ns.CreateOutline(xFrame, anchorTo, solid and "whitelist" or "protectOnce", solid, true)
	return xFrame
end

-- Sell marker: a gold coin in the corner plus an outline (solid = blacklist).
function ns.CreateSellMarker(parent, anchorTo, solid)
	local coinFrame = CreateFrame("Frame", nil, parent)
	coinFrame:SetSize(14, 14)
	coinFrame:SetPoint("TOPLEFT", anchorTo, "TOPLEFT", 1, -1)
	coinFrame:SetFrameLevel(anchorTo:GetFrameLevel() + 3)
	local coin = coinFrame:CreateTexture(nil, "OVERLAY", nil, 7)
	coin:SetAllPoints()
	coin:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
	trackIcon(coin)
	ns.CreateOutline(coinFrame, anchorTo, solid and "blacklist" or "sellOnce", solid, true)
	return coinFrame
end

-- Bank marker: the banker icon in the corner plus an outline (solid = bank list).
function ns.CreateBankMarker(parent, anchorTo, solid)
	local iconFrame = CreateFrame("Frame", nil, parent)
	iconFrame:SetSize(15, 15)
	iconFrame:SetPoint("TOPLEFT", anchorTo, "TOPLEFT", 1, -1)
	iconFrame:SetFrameLevel(anchorTo:GetFrameLevel() + 3)
	local icon = iconFrame:CreateTexture(nil, "OVERLAY", nil, 7)
	icon:SetAllPoints()
	icon:SetTexture("Interface\\Minimap\\Tracking\\Banker")
	trackIcon(icon)
	ns.CreateOutline(iconFrame, anchorTo, solid and "bankList" or "bankOnce", solid, true)
	return iconFrame
end
