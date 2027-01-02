local _, ns = ...

local controls = {}

local function DB() return ns.db end

local function RefreshControls()
	for _, control in ipairs(controls) do control:Refresh() end
end

local function Changed()
	ns.Apply()
	RefreshControls()
end

local function Round(value, step)
	return math.floor(value / step + 0.5) * step
end

local function SetControlEnabled(control, enabled)
	control:SetEnabled(enabled)
	control:SetAlpha(enabled and 1 or 0.4)
end

---------------------------------------------------------------------------
-- Widgets (same look as TikalsCastBars / TikalsTooltip)
---------------------------------------------------------------------------
local function Label(parent, text, x, y, template)
	local fs = parent:CreateFontString(nil, "ARTWORK", template or "GameFontNormal")
	fs:SetPoint("TOPLEFT", x, y)
	fs:SetText(text)
	return fs
end

-- isEnabled (optional): greys the control out when it doesn't apply.
-- onClick (optional): replaces the default "store and apply".
local function Checkbox(parent, text, key, x, y, isEnabled, onClick)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetSize(26, 26)
	cb:SetPoint("TOPLEFT", x, y)
	cb.Text:SetText(text)
	cb.Text:SetFontObject("GameFontHighlight")
	cb:SetScript("OnClick", function(self)
		if onClick then
			onClick(self:GetChecked())
		else
			DB()[key] = self:GetChecked()
			Changed()
		end
	end)
	cb.Refresh = function()
		cb:SetChecked(DB()[key])
		SetControlEnabled(cb, not isEnabled or isEnabled())
	end
	controls[#controls + 1] = cb
	return cb
end

local sliderCount = 0
local function Slider(parent, text, key, min, max, step, fmt, x, y, isEnabled)
	sliderCount = sliderCount + 1
	local s = CreateFrame("Slider", "TikalsNotesOptionsSlider" .. sliderCount, parent, "UISliderTemplateWithLabels")
	s:SetPoint("TOPLEFT", x + 24, y)
	s:SetSize(142, 17)
	s:SetMinMaxValues(min, max)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	s.Low:SetText(min)
	s.High:SetText(max)

	local function UpdateText(value)
		s.Text:SetFormattedText("%s: " .. fmt, text, value)
	end

	s:SetScript("OnValueChanged", function(_, value, userInput)
		value = Round(value, step)
		UpdateText(value)
		if not userInput then return end
		DB()[key] = value
		ns.Apply()
	end)

	-- - / + buttons step by one unit (ten with Shift held).
	local function StepButton(label, direction, point, relPoint, offsetX)
		local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
		b:SetSize(20, 20)
		b:SetPoint(point, s, relPoint, offsetX, 0)
		b:SetText(label)
		b:SetScript("OnClick", function()
			local amount = step * (IsShiftKeyDown() and 10 or 1)
			local value = Round(DB()[key] + direction * amount, step)
			value = math.max(min, math.min(max, value))
			DB()[key] = value
			s:SetValue(value)
			ns.Apply()
		end)
		return b
	end
	local minus = StepButton("-", -1, "RIGHT", "LEFT", -4)
	local plus = StepButton("+", 1, "LEFT", "RIGHT", 4)

	s.Refresh = function()
		s:SetValue(DB()[key])
		UpdateText(DB()[key])
		local enabled = not isEnabled or isEnabled()
		SetControlEnabled(s, enabled)
		SetControlEnabled(minus, enabled)
		SetControlEnabled(plus, enabled)
	end
	controls[#controls + 1] = s
	return s
end

-- options: list of { name = , value = }.
local function Dropdown(parent, text, key, options, x, y, isEnabled)
	local label = Label(parent, text, x, y, "GameFontNormalSmall")
	local dd = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	dd:SetPoint("TOPLEFT", x, y - 14)
	dd:SetWidth(190)
	dd:SetupMenu(function(_, root)
		for _, opt in ipairs(options) do
			root:CreateRadio(opt.name,
				function() return DB()[key] == opt.value end,
				function()
					DB()[key] = opt.value
					Changed()
				end)
		end
	end)
	dd.Refresh = function()
		dd:GenerateMenu()
		local enabled = not isEnabled or isEnabled()
		SetControlEnabled(dd, enabled)
		label:SetAlpha(enabled and 1 or 0.4)
	end
	controls[#controls + 1] = dd
	return dd
end

local function PanelButton(parent, text, width, x, y, onClick)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 24)
	b:SetPoint("TOPLEFT", x, y)
	b:SetText(text)
	b:SetScript("OnClick", onClick)
	return b
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local COL1, COL2 = 18, 250
local TOP = -76

local function ColorOptions()
	local list = {}
	for _, c in ipairs(ns.colors) do list[#list + 1] = { name = c.name, value = c.key } end
	return list
end

local function BuildWindow()
	local f = CreateFrame("Frame", "TikalsNotesOptions", UIParent, "BasicFrameTemplateWithInset")
	f:SetWidth(480)
	f:SetPoint("CENTER", 0, 40)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:Hide()
	tinsert(UISpecialFrames, f:GetName()) -- close with Escape

	local title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	title:SetPoint("TOP", 0, -5)
	title:SetText("TikalsNotes")

	-- Header: show / hide every note
	local showAll = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	showAll:SetSize(26, 26)
	showAll:SetPoint("TOPLEFT", COL1, -33)
	showAll.Text:SetText("Show notes on screen")
	showAll.Text:SetFontObject("GameFontHighlight")
	showAll:SetScript("OnClick", function(self) ns.SetAllShown(self:GetChecked()) end)

	local bottom = 0 -- lowest y used, to size the window

	-- Column 1: notes
	local y = TOP
	Label(f, "Notes", COL1, y); y = y - 20
	Checkbox(f, "Separate notes per character", "perCharacter", COL1, y, nil, ns.SetPerCharacter); y = y - 26
	Checkbox(f, "Ask before deleting", "confirmDelete", COL1, y); y = y - 34
	Dropdown(f, "Colour of new notes", "defaultColor", ColorOptions(), COL1, y); y = y - 56
	PanelButton(f, "Open notes overview", 170, COL1, y, function() ns.ShowOverview() end); y = y - 30
	PanelButton(f, "New note", 170, COL1, y, function() ns.CreateNote() end); y = y - 34
	local note = Label(f, "With separate notes on, each character\nhas its own notes. The shared account\nnotes are kept and come back when\nyou switch it off.", COL1, y, "GameFontDisableSmall")
	note:SetJustifyH("LEFT")
	y = y - 56
	bottom = math.min(bottom, y)

	-- Column 2: appearance
	y = TOP
	Label(f, "Appearance", COL2, y); y = y - 34
	Slider(f, "Font size", "fontSize", 8, 24, 1, "%d", COL2, y); y = y - 46
	Slider(f, "Opacity", "opacity", 0.3, 1, 0.05, "%.2f", COL2, y); y = y - 46
	Slider(f, "New note width", "defaultWidth", ns.MIN_W, ns.MAX_W, 10, "%d", COL2, y); y = y - 46
	Slider(f, "New note height", "defaultHeight", ns.MIN_H, ns.MAX_H, 10, "%d", COL2, y); y = y - 34
	local tip = Label(f, "Drag a note by its title bar, resize it\nwith the corner grip, double-click the\ntitle to rename it and right-click it\nfor colour, lock and more.", COL2, y, "GameFontDisableSmall")
	tip:SetJustifyH("LEFT")
	y = y - 56
	bottom = math.min(bottom, y)

	-- Footer buttons
	local reset = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	reset:SetSize(140, 24)
	reset:SetPoint("BOTTOMLEFT", 18, 14)
	reset:SetText("Reset all")
	reset:SetScript("OnClick", function()
		ns.ResetAll()
		RefreshControls()
	end)
	reset:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Reset all settings", 1, 1, 1)
		GameTooltip:AddLine("Your notes are not touched.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	reset:SetScript("OnLeave", GameTooltip_Hide)

	local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	close:SetSize(90, 24)
	close:SetPoint("BOTTOMRIGHT", -18, 14)
	close:SetText(CLOSE)
	close:SetScript("OnClick", function() f:Hide() end)

	f:SetHeight(-bottom + 52)

	function f:Refresh()
		showAll:SetChecked(ns.AnyShown())
		RefreshControls()
	end

	f:SetScript("OnShow", f.Refresh)

	return f
end

function ns.ToggleOptions()
	ns.optionsFrame = ns.optionsFrame or BuildWindow()
	ns.optionsFrame:SetShown(not ns.optionsFrame:IsShown())
end

---------------------------------------------------------------------------
-- Entry in Game Menu > Options > AddOns
---------------------------------------------------------------------------
function ns.CreateOptions()
	if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end

	local panel = CreateFrame("Frame")
	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("TikalsNotes")
	local desc = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	desc:SetText("Sticky notes you can drag around, type in and hide.\nType /tn for the notes overview, or /tn new to make a note.")
	desc:SetJustifyH("LEFT")

	local function CloseSettings()
		if SettingsPanel and SettingsPanel:IsShown() then SettingsPanel:Close(true) end
	end

	local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	open:SetSize(200, 26)
	open:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -16)
	open:SetText("Open TikalsNotes")
	open:SetScript("OnClick", function()
		CloseSettings()
		if not (ns.optionsFrame and ns.optionsFrame:IsShown()) then ns.ToggleOptions() end
	end)

	local overview = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	overview:SetSize(200, 26)
	overview:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -8)
	overview:SetText("Open notes overview")
	overview:SetScript("OnClick", function()
		CloseSettings()
		ns.ShowOverview()
	end)

	local category = Settings.RegisterCanvasLayoutCategory(panel, "TikalsNotes")
	Settings.RegisterAddOnCategory(category)
end
