-- Settings: the same page of switches in two places, built by one function:
--   * its own movable window (/av). Closing it just closes it; it never goes
--     through Blizzard's settings panel, whose close reopens the game menu.
--   * Blizzard's Options > AddOns > AutoVendor.
-- Each page re-reads the settings when shown and after any change, so the two
-- never disagree. Layout idea borrowed from Shady Business (MIT).

local _, ns = ...

local ICON = "Interface\\Icons\\INV_Misc_Coin_01"
local ROW_SPACING = 30
local WIDTH = 640
local LISTS_WIDTH = WIDTH - 40

-- Huntard owns ammo buying; this switch just flips Huntard's own setting.
-- Only on a hunter: Huntard switches itself off on other classes.
local function huntardAmmo()
	local H = _G.Huntard
	return H and H.active and H.db and H.db.ammoRestock
end

local function setting(key)
	return {
		get = function() return AutoVendorDB.settings[key] end,
		set = function(on) AutoVendorDB.settings[key] = on end,
	}
end

local OPTIONS = {
	{ label = "Sell gray items at vendors", option = setting("sellGrays"),
		help = "Sells every gray item when you open a vendor. Whitelisted items are never sold." },
	{ label = "Sell blacklisted and Alt+clicked items", option = setting("sellMarked"),
		help = "Sells everything on your blacklist (below), and anything you Alt+left-clicked in your bags "
			.. "(gold coin, that stack only), along with the grays when you open a vendor, whatever its quality." },
	{ label = "Put bank-listed items in the bank", option = setting("bankMarked"),
		help = "When you open your bank, moves everything on your bank list (Shift+Alt+left-click) and every "
			.. "stack you marked with Shift+Alt+right-click (that stack only) into the bank. "
			.. "Bank-marked items are never sold or suggested for deletion." },
	{ label = "Repair gear at vendors", option = setting("repair"),
		help = "Repairs all your gear with your own gold (never guild funds) when the vendor can repair." },
	{ label = "Suggest what to delete (from the slider below)", option = setting("bagSpace"),
		help = "Names the least valuable item when your bags fill up, and outlines it in pink. Never deletes anything.",
		after = function() if ns.RescanBagSpace then ns.RescanBagSpace() end end },
	{ label = "Always suggest grey and white items before gear", option = setting("lowQualityFirst"),
		help = "Every grey and white item (weapons and armour included) is suggested before any green or better "
			.. "item, even when the grey or white stack is worth more. Food, drink, potions, reagents and ammo "
			.. "still come last.",
		after = function() if ns.RescanBagSpace then ns.RescanBagSpace() end end },
	{ label = "Suggest deletes and tidy stacks from:", option = setting("suggestAt"),
		help = "How full your normal bags must be (quivers and profession bags don't count) before AutoVendor "
			.. "outlines the cheapest item in pink and shows the Delete button (while your bags are open), and "
			.. "starts combining stacks and moving things into special bags. All the way left = always; all the "
			.. "way right = only when full. Tidying waits until you've stopped moving things, never runs while "
			.. "a vendor, bank, trade or mail window is open or in combat, and leaves alone any item you split "
			.. "by hand in the last 2 minutes.",
		slider = {
			min = 0, max = 100, step = 10, leftText = "Always", rightText = "Only when full",
			describe = function(v)
				if v <= 0 then return "Always" elseif v >= 100 then return "Only when full" end
				return v .. "% full"
			end,
		},
		after = function() if ns.RescanBagSpace then ns.RescanBagSpace() end end },
	{ label = "Show a Delete button beside your bags", option = setting("deleteButton"),
		help = "While an item is outlined in pink, a Delete button (the trash can) sits beside your open bags, with the "
			.. "pink item's icon next to it: hover the icon for the item's tooltip. Each click deletes "
			.. "the pink item and the next cheapest lights up, so you can keep clicking until you have the space. "
			.. "Rare and better items ask first. With a vendor open it becomes a Sell button that sells the pink item instead. "
			.. "The menu on the right picks where on the bag window it sits.",
		choice = { option = setting("deletePosition"), default = "lefttop",
			items = function() return ns.DELETE_POSITIONS end,
			title = "Delete button position",
			help = "Which edge of your bag window the Delete button sits on, and where along it." } },
	{ label = "Buy back whitelisted items sold by mistake", option = setting("guardSales"),
		help = "If you sell a whitelisted item to a vendor by hand, it's bought straight back. "
			.. "Take it off the whitelist first to sell it on purpose." },
	{ label = "Take whitelisted items out of trades", option = setting("guardTrades"),
		help = "If you put a whitelisted item in the trade window, it's taken straight back out. "
			.. "Take it off the whitelist first to trade it on purpose." },
	{ label = "Combine partial stacks (from the slider above)", option = setting("mergeStacks"),
		help = "Once your normal bags are as full as the slider says, merges partial stacks of the same item (including into a "
			.. "partial stack in your quiver or a profession bag) when that frees a slot." },
	{ label = "Move items into special bags (from the slider above)", option = setting("moveToSpecialBags"),
		help = "Once your normal bags are as full as the slider says, moves ammo into your quiver or ammo pouch, leather into a "
			.. "leatherworking bag, herbs into an herb bag and so on, if there's a free slot there." },
	{ label = "Buy ammo at vendors (Huntard)",
		option = {
			get = function() return huntardAmmo().enabled end,
			set = function(on) huntardAmmo().enabled = on end,
		},
		help = "Huntard's ammo refill. The same switch as in Huntard's own settings.",
		shown = function() return huntardAmmo() ~= nil end },
}

-- ---------------------------------------------------------------------------
-- Marker look: its own window (the settings page is already tall), opened
-- from a button on the page. A section per mark -- a column per action
-- (protect, vendor, bank), permanent on top, one-time below -- each with its
-- colour, style, glow and size, and a sample slot drawn by the same code as
-- the bag markers. Under them, the delete suggestion's colour. The corner
-- icons are always shown. See Markers.lua.
-- ---------------------------------------------------------------------------

local COLORS_HEIGHT = 44 -- the page's "Bag markers" row
local CELL_W, CELL_H = 200, 160
local MARKERS_W = 3 * CELL_W + 40
local MARKERS_H = 2 * CELL_H + 130

local SAMPLE_ITEM = { protect = 6948, sell = 25, bank = 2589 } -- Hearthstone, Worn Shortsword, Linen Cloth
local SAMPLE_CREATE = {
	protect = function(...) return ns.CreateProtectMarker(...) end,
	sell = function(...) return ns.CreateSellMarker(...) end,
	bank = function(...) return ns.CreateBankMarker(...) end,
}

local STYLE_HELP = {
	solid = "A solid outline around the slot.",
	dotted = "A dotted outline around the slot.",
	brackets = "An L in each corner of the slot.",
	slits = "A short line in the middle of each edge of the slot.",
	squares = "A small square in each corner of the slot, no outline.",
}

local markerWindow
local syncs = {} -- every control in the marker window re-reads through these

local function syncMarkers()
	for _, f in ipairs(syncs) do f() end
end

local function boxTooltip(frame, title, text)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(title, 1, 1, 1)
		GameTooltip:AddLine(text, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Blizzard's colour picker: the newer call where there is one, else the old fields.
local function pickColor(key)
	local start = ns.MarkerColor(key)
	local r0, g0, b0 = start[1], start[2], start[3]
	local function apply()
		local r, g, b = ColorPickerFrame:GetColorRGB()
		ns.SetMarkerColor(key, r, g, b)
		syncMarkers()
	end
	local function cancel()
		ns.SetMarkerColor(key, r0, g0, b0)
		syncMarkers()
	end
	if ColorPickerFrame.SetupColorPickerAndShow then
		ColorPickerFrame:SetupColorPickerAndShow({
			r = r0, g = g0, b = b0, hasOpacity = false,
			swatchFunc = apply, cancelFunc = cancel,
		})
	else
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame.func = apply
		ColorPickerFrame.cancelFunc = cancel
		ColorPickerFrame.previousValues = { r0, g0, b0 }
		ColorPickerFrame:SetColorRGB(r0, g0, b0)
		ColorPickerFrame:Hide() -- re-show so it picks up the new values
		ShowUIPanel(ColorPickerFrame)
	end
end

-- A colour swatch with its label: click = picker, right-click = default.
local function buildSwatch(parent, key, text, x, y)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(20, 20)
	b:SetPoint("TOPLEFT", x, y)
	local border = b:CreateTexture(nil, "BACKGROUND")
	border:SetAllPoints()
	border:SetColorTexture(0.8, 0.8, 0.8, 1)
	local fill = b:CreateTexture(nil, "ARTWORK")
	fill:SetPoint("TOPLEFT", 2, -2)
	fill:SetPoint("BOTTOMRIGHT", -2, 2)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	local label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("LEFT", b, "RIGHT", 6, 0)
	label:SetText(text)
	b:SetHitRectInsets(0, -(label:GetStringWidth() + 6), 0, 0)
	boxTooltip(b, text, "Click to choose the colour. Right-click to put it back to the default.")
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function(_, mouseButton)
		if mouseButton == "RightButton" then
			ns.SetMarkerColor(key, nil)
			syncMarkers()
		else
			pickColor(key)
		end
	end)
	syncs[#syncs + 1] = function() fill:SetColorTexture(unpack(ns.MarkerColor(key))) end
end

-- The size slider: outline thickness, or square size with the Squares style.
local function buildSizeSlider(parent, key, x, y, width)
	local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("TOPLEFT", x, y)
	local valueText = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	valueText:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + width, y)

	local slider = CreateFrame("Slider", nil, parent)
	slider:SetOrientation("HORIZONTAL")
	slider:SetPoint("TOPLEFT", x + 4, y - 20)
	slider:SetSize(width - 8, 16)
	slider:SetObeyStepOnDrag(true)
	slider:SetValueStep(1)
	slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	slider:EnableMouseWheel(true)
	local track = slider:CreateTexture(nil, "BACKGROUND")
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	track:SetHeight(4)
	track:SetColorTexture(0.4, 0.4, 0.4, 0.9)

	local syncing = false
	local function field()
		local squares = ns.MarkerLook(key).style == "squares"
		return squares and "squareSize" or "borderSize", squares and ns.SQUARE_SIZE or ns.BORDER_SIZE, squares
	end
	syncs[#syncs + 1] = function()
		local name, spec, squares = field()
		local value = ns.MarkerLook(key)[name]
		syncing = true
		slider:SetMinMaxValues(spec.min, spec.max)
		slider:SetValue(value)
		syncing = false
		label:SetText(squares and "Square size" or "Line thickness")
		valueText:SetText(value .. " px")
	end
	slider:SetScript("OnValueChanged", function(_, value)
		if syncing then return end
		local name = field()
		value = math.floor(value + 0.5)
		if value == ns.MarkerLook(key)[name] then return end
		ns.SetMarkerLook(key, name, value)
		valueText:SetText(value .. " px")
	end)
	slider:SetScript("OnMouseWheel", function(self, delta) self:SetValue(self:GetValue() + delta) end)
	boxTooltip(slider, "Size", "How thick the lines are, or with the Squares style how big the squares are.")
end

-- One mark's section.
local function buildSection(parent, mark, x, y)
	local header = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	header:SetPoint("TOPLEFT", x, y)
	header:SetText(mark.label)
	local how = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	how:SetPoint("TOPLEFT", x, y - 15)
	how:SetText(mark.how)

	buildSwatch(parent, mark.key, "Colour", x, y - 34)

	local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	dropdown:SetWidth(120)
	dropdown:SetPoint("TOPLEFT", x - 2, y - 72)
	dropdown:SetupMenu(function(_, root)
		for _, s in ipairs(ns.MARKER_STYLES) do
			root:CreateRadio(s.label, function() return ns.MarkerLook(mark.key).style == s.key end, function()
				ns.SetMarkerLook(mark.key, "style", s.key)
				syncMarkers()
			end, s.key)
		end
	end)
	local lines = {}
	for _, s in ipairs(ns.MARKER_STYLES) do lines[#lines + 1] = s.label .. ": " .. STYLE_HELP[s.key] end
	dropdown:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(mark.label .. " style", 1, 1, 1)
		for _, line in ipairs(lines) do GameTooltip:AddLine(line, nil, nil, nil, true) end
		GameTooltip:Show()
	end)
	dropdown:HookScript("OnLeave", function() GameTooltip:Hide() end)
	syncs[#syncs + 1] = function() if dropdown.GenerateMenu then dropdown:GenerateMenu() end end

	local glow = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	glow:SetPoint("TOPLEFT", x + 124, y - 70)
	glow.Text:SetText("Glow")
	glow.Text:SetFontObject("GameFontHighlight")
	glow:SetScript("OnClick", function(self)
		ns.SetMarkerLook(mark.key, "glow", self:GetChecked() and true or false)
		syncMarkers()
	end)
	boxTooltip(glow, "Glow", "A soft glow in the mark's colour behind the item.")
	syncs[#syncs + 1] = function() glow:SetChecked(ns.MarkerLook(mark.key).glow) end

	buildSizeSlider(parent, mark.key, x, y - 108, CELL_W - 30)

	-- The sample, drawn by the same code as the bag markers.
	local getItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
	local slot = CreateFrame("Frame", nil, parent)
	slot:SetSize(37, 37)
	slot:SetPoint("TOPLEFT", x + CELL_W - 67, y - 26)
	local icon = slot:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetTexture(select(5, getItemInfoInstant(SAMPLE_ITEM[mark.kind])) or "Interface\\Icons\\INV_Misc_QuestionMark")
	SAMPLE_CREATE[mark.kind](slot, slot, mark.solid)
	slot:EnableMouse(true)
	boxTooltip(slot, "Sample: " .. mark.label, mark.how .. " in your bags.")

	local reset = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	reset:SetSize(60, 18)
	reset:SetPoint("TOPLEFT", x + CELL_W - 78, y - 1)
	reset:SetText("Reset")
	reset:SetNormalFontObject("GameFontHighlightSmall")
	reset:SetScript("OnClick", function()
		ns.ResetMarkerLook(mark.key)
		ns.SetMarkerColor(mark.key, nil)
		syncMarkers()
	end)
	boxTooltip(reset, "Reset " .. mark.label, "Puts this mark's colour, style, glow and size back to the default.")
end

local function createMarkerWindow()
	markerWindow = CreateFrame("Frame", "AutoVendorMarkers", UIParent, "ButtonFrameTemplate")
	markerWindow:SetSize(MARKERS_W, MARKERS_H)
	markerWindow:SetTitle("AutoVendor: marker look")
	markerWindow:SetPortraitToAsset(ICON)
	markerWindow:SetPoint("CENTER", 0, 40)
	markerWindow:SetFrameStrata("DIALOG")
	markerWindow:SetToplevel(true)
	markerWindow:SetClampedToScreen(true)
	markerWindow:SetMovable(true)
	markerWindow:EnableMouse(true)
	markerWindow:RegisterForDrag("LeftButton")
	markerWindow:SetScript("OnDragStart", markerWindow.StartMoving)
	markerWindow:SetScript("OnDragStop", markerWindow.StopMovingOrSizing)
	table.insert(UISpecialFrames, "AutoVendorMarkers") -- Escape closes it
	markerWindow:Hide()

	local page = CreateFrame("Frame", nil, markerWindow.Inset)
	page:SetAllPoints()
	local x0, y0 = 14, -10
	for i, mark in ipairs(ns.MARKER_KINDS) do
		local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
		buildSection(page, mark, x0 + col * CELL_W, y0 - row * CELL_H)
	end
	-- Dividers between the sections.
	for col = 1, 2 do
		local line = page:CreateTexture(nil, "BACKGROUND")
		line:SetColorTexture(1, 1, 1, 0.12)
		line:SetSize(1, 2 * CELL_H - 16)
		line:SetPoint("TOPLEFT", x0 + col * CELL_W - 12, y0)
	end
	local divider = page:CreateTexture(nil, "BACKGROUND")
	divider:SetColorTexture(1, 1, 1, 0.12)
	divider:SetSize(3 * CELL_W - 12, 1)
	divider:SetPoint("TOPLEFT", x0, y0 - CELL_H + 10)

	local bottomY = y0 - 2 * CELL_H
	local suggestLabel = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	suggestLabel:SetPoint("TOPLEFT", x0, bottomY)
	suggestLabel:SetText("Delete suggestion")
	buildSwatch(page, "suggest", "Colour", x0 + 140, bottomY + 3)

	local resetAll = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
	resetAll:SetSize(110, 22)
	resetAll:SetPoint("TOPRIGHT", page, "TOPRIGHT", -14, bottomY + 4)
	resetAll:SetText("Reset all")
	resetAll:SetScript("OnClick", function()
		for _, c in ipairs(ns.MARKER_COLORS) do ns.SetMarkerColor(c.key, nil) end
		for _, mark in ipairs(ns.MARKER_KINDS) do ns.ResetMarkerLook(mark.key) end
		syncMarkers()
	end)

	markerWindow:SetScript("OnShow", syncMarkers)
end

function ns.ShowMarkerLook()
	if not AutoVendorDB then return end
	if not markerWindow then createMarkerWindow() end
	markerWindow:SetShown(not markerWindow:IsShown())
end

-- The settings page's row: a header and the button that opens the window.
local function buildColors(container, x, y)
	local header = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	header:SetPoint("TOPLEFT", x, y - 4)
	header:SetText("Bag markers")
	local button = CreateFrame("Button", nil, container, "UIPanelButtonTemplate")
	button:SetSize(170, 22)
	button:SetPoint("LEFT", header, "RIGHT", 12, 0)
	button:SetText("Customise markers...")
	button:SetScript("OnClick", ns.ShowMarkerLook)
	local sub = container:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	sub:SetPoint("LEFT", button, "RIGHT", 10, 0)
	sub:SetText("colour, style, glow and size for each mark")
end

local pages = {}
local window

local function visibleOptions()
	local list = {}
	for _, o in ipairs(OPTIONS) do
		if not o.shown or o.shown() then list[#list + 1] = o end
	end
	return list
end

local function sync(page)
	for o, box in pairs(page.boxes) do box:SetChecked(o.option.get() and true or false) end
	for _, s in ipairs(page.sliders) do s() end
end

local function syncVisible()
	for _, page in ipairs(pages) do
		if page:IsVisible() then sync(page) end
	end
end

-- Rows an option takes on the page: a slider (label + bar) takes two.
local function rowsOf(o) return o.slider and 2 or 1 end
local function totalRows()
	local n = 0
	for _, o in ipairs(visibleOptions()) do n = n + rowsOf(o) end
	return n
end

local function addTooltip(frame, o)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(o.label, 1, 1, 1)
		GameTooltip:AddLine(o.help, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- A plain slider (no template: template availability varies between clients).
local function buildSlider(container, o, x, y, width)
	local spec = o.slider
	local label = container:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("TOPLEFT", x + 6, y - 4)
	label:SetText(o.label)
	local valueText = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	valueText:SetPoint("TOPRIGHT", container, "TOPLEFT", x + width, y - 4)

	local slider = CreateFrame("Slider", nil, container)
	slider:SetOrientation("HORIZONTAL")
	slider:SetPoint("TOPLEFT", x + 10, y - 26)
	slider:SetSize(width - 14, 16)
	slider:SetMinMaxValues(spec.min, spec.max)
	slider:SetValueStep(spec.step)
	slider:SetObeyStepOnDrag(true)
	slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	slider:EnableMouseWheel(true)
	local track = slider:CreateTexture(nil, "BACKGROUND")
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	track:SetHeight(4)
	track:SetColorTexture(0.4, 0.4, 0.4, 0.9)
	local left = container:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	left:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 0, -1)
	left:SetText(spec.leftText)
	local right = container:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	right:SetPoint("TOPRIGHT", slider, "BOTTOMRIGHT", 0, -1)
	right:SetText(spec.rightText)

	local syncing = false
	local function syncSlider()
		local value = o.option.get()
		syncing = true
		slider:SetValue(value)
		syncing = false
		valueText:SetText(spec.describe(value))
	end
	slider:SetScript("OnValueChanged", function(_, value)
		if syncing then return end
		value = math.floor(value / spec.step + 0.5) * spec.step
		if value == o.option.get() then return end
		o.option.set(value)
		valueText:SetText(spec.describe(value))
		if o.after then o.after() end
	end)
	slider:SetScript("OnMouseWheel", function(self, delta)
		self:SetValue(self:GetValue() + delta * spec.step)
	end)
	addTooltip(slider, o)
	container.sliders[#container.sliders + 1] = syncSlider
end

-- A menu on a switch's row (the Delete button's position).
local function buildChoice(container, c, x, y)
	local dropdown = CreateFrame("DropdownButton", nil, container, "WowStyle1DropdownTemplate")
	dropdown:SetWidth(160)
	dropdown:SetPoint("TOPLEFT", x, y - 2)
	dropdown:SetupMenu(function(_, root)
		for _, item in ipairs(c.items() or {}) do
			root:CreateRadio(item.label, function() return (c.option.get() or c.default) == item.key end, function()
				c.option.set(item.key)
				syncVisible()
			end, item.key)
		end
	end)
	dropdown:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(c.title, 1, 1, 1)
		GameTooltip:AddLine(c.help, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	dropdown:HookScript("OnLeave", function() GameTooltip:Hide() end)
	-- Other page (the /av window or Options > AddOns) shows the change too.
	container.sliders[#container.sliders + 1] = function()
		if dropdown.GenerateMenu then dropdown:GenerateMenu() end
	end
end

local function buildPage(container, x, y)
	container.boxes = {}
	container.sliders = {}
	local row = 0
	for _, o in ipairs(visibleOptions()) do
		local rowY = y - row * ROW_SPACING
		if o.slider then
			buildSlider(container, o, x, rowY, LISTS_WIDTH + 6)
		else
			local box = CreateFrame("CheckButton", nil, container, "UICheckButtonTemplate")
			box:SetPoint("TOPLEFT", x, rowY)
			box.Text:SetText(o.label)
			box.Text:SetFontObject("GameFontHighlight")
			box:SetScript("OnClick", function(self)
				o.option.set(self:GetChecked() and true or false)
				if o.after then o.after() end
				syncVisible()
			end)
			addTooltip(box, o)
			container.boxes[o] = box
			if o.choice then buildChoice(container, o.choice, x + 330, rowY) end
		end
		row = row + rowsOf(o)
	end
	local colorsY = y - row * ROW_SPACING - 12
	buildColors(container, x + 6, colorsY)
	ns.BuildLists(container, x + 6, colorsY - COLORS_HEIGHT, LISTS_WIDTH)
	container:HookScript("OnShow", sync)
	pages[#pages + 1] = container
end

-- Blizzard's standard window style (portrait, title bar, inset).
local function createWindow()
	window = CreateFrame("Frame", "AutoVendorSettings", UIParent, "ButtonFrameTemplate")
	window:SetSize(WIDTH, 120 + totalRows() * ROW_SPACING + COLORS_HEIGHT + ns.LISTS_HEIGHT)
	window:SetTitle("AutoVendor")
	window:SetPortraitToAsset(ICON)
	window:SetPoint("CENTER")
	window:SetFrameStrata("HIGH")
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", window.StopMovingOrSizing)
	table.insert(UISpecialFrames, "AutoVendorSettings") -- Escape closes it
	window:Hide()
	local page = CreateFrame("Frame", nil, window.Inset)
	page:SetAllPoints()
	buildPage(page, 8, -8)
	local version = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	version:SetPoint("BOTTOMLEFT", 12, 8)
	local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
	version:SetText("AutoVendor " .. (getMeta and getMeta("AutoVendor", "Version") or ""))
end

function ns.ShowSettings()
	if not AutoVendorDB then return end
	if not window then createWindow() end
	window:SetShown(not window:IsShown())
end

-- The page in Blizzard's Options > AddOns. Blizzard sizes and shows the canvas.
local function registerBlizzardPage()
	if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
	local canvas = CreateFrame("Frame", nil, UIParent)
	canvas:Hide()
	local title = canvas:CreateFontString(nil, "OVERLAY", "GameFontHighlightHuge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("AutoVendor")
	buildPage(canvas, 12, -52)
	Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(canvas, "AutoVendor"))
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", registerBlizzardPage)
