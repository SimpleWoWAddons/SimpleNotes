local _, ns = ...

local LIST_WIDTH = 200
local ROW_HEIGHT = 24
local EYE_ICON = "Interface\\Icons\\INV_Misc_Note_01" -- marks notes that are on screen

local overview      -- the window
local selectedId    -- note shown on the right

---------------------------------------------------------------------------
-- List rows
---------------------------------------------------------------------------
local function InitRow(row, note)
	if not row.label then
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row.selected = row:CreateTexture(nil, "BACKGROUND")
		row.selected:SetAllPoints()
		row.selected:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
		row.selected:SetBlendMode("ADD")
		row.selected:SetVertexColor(1, 0.82, 0)

		row.swatch = row:CreateTexture(nil, "ARTWORK")
		row.swatch:SetSize(4, ROW_HEIGHT - 8)
		row.swatch:SetPoint("LEFT", 4, 0)

		row.eye = row:CreateTexture(nil, "ARTWORK")
		row.eye:SetSize(14, 14)
		row.eye:SetPoint("RIGHT", -4, 0)
		row.eye:SetTexture(EYE_ICON)

		row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		row.label:SetPoint("LEFT", row.swatch, "RIGHT", 6, 0)
		row.label:SetPoint("RIGHT", row.eye, "LEFT", -4, 0)
		row.label:SetJustifyH("LEFT")
		row.label:SetWordWrap(false)

		row:SetScript("OnClick", function(self) ns.SelectNote(self.noteId) end)
		row:SetScript("OnDoubleClick", function(self)
			local n = ns.GetNote(self.noteId)
			if n then ns.SetNoteShown(n.id, not n.shown) end
		end)
		row:SetScript("OnEnter", function(self)
			local n = ns.GetNote(self.noteId)
			if not n then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(ns.NoteTitle(n), 1, 1, 1)
			GameTooltip:AddLine(n.shown and "On screen" or "Hidden", 0.7, 0.7, 0.7)
			GameTooltip:AddLine("Edited " .. date("%Y-%m-%d %H:%M", n.modified or 0), 0.7, 0.7, 0.7)
			GameTooltip:AddLine("Double-click to show or hide it.", 0.5, 0.8, 1, true)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
	end

	row.noteId = note.id
	row.label:SetText(ns.NoteTitle(note))
	local c = ns.GetColor(note.color)
	row.swatch:SetColorTexture(c.border[1], c.border[2], c.border[3], 1)
	row.eye:SetShown(note.shown)
	row.label:SetFontObject(note.shown and "GameFontHighlight" or "GameFontDisable")
	row.selected:SetShown(note.id == selectedId)
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function Button(parent, text, width)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 24)
	b:SetText(text)
	return b
end

local function BuildWindow()
	local f = CreateFrame("Frame", "TikalsNotesOverview", UIParent, "BasicFrameTemplateWithInset")
	f:SetSize(700, 440)
	f:SetPoint("CENTER", 0, 40)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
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

	-- Header: per-character toggle + count
	local perChar = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	perChar:SetSize(26, 26)
	perChar:SetPoint("TOPLEFT", 14, -30)
	perChar.Text:SetText("Separate notes per character")
	perChar.Text:SetFontObject("GameFontHighlight")
	perChar:SetScript("OnClick", function(self) ns.SetPerCharacter(self:GetChecked()) end)
	perChar:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Separate notes per character", 1, 1, 1)
		GameTooltip:AddLine("On: every character has its own notes. Off: all characters share the account notes. Both sets are kept, so switching loses nothing.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	perChar:SetScript("OnLeave", GameTooltip_Hide)

	local poolLabel = f:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	poolLabel:SetPoint("TOPRIGHT", -18, -38)

	-- Left: list of notes
	local listInset = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
	listInset:SetPoint("TOPLEFT", 12, -60)
	listInset:SetPoint("BOTTOMLEFT", 12, 44)
	listInset:SetWidth(LIST_WIDTH)

	local scrollBox = CreateFrame("Frame", nil, listInset, "WowScrollBoxList")
	scrollBox:SetPoint("TOPLEFT", 4, -4)
	scrollBox:SetPoint("BOTTOMRIGHT", -18, 4)
	local scrollBar = CreateFrame("EventFrame", nil, listInset, "MinimalScrollBar")
	scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, -2)
	scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 2)

	local view = CreateScrollBoxListLinearView()
	view:SetElementExtent(ROW_HEIGHT)
	view:SetElementInitializer("Button", InitRow)
	ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)
	f.scrollBox = scrollBox

	local emptyList = listInset:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	emptyList:SetPoint("TOP", 0, -20)
	emptyList:SetWidth(LIST_WIDTH - 20)
	emptyList:SetText("No notes yet.\nClick \"New note\" to make one.")

	-- Right: editor for the selected note
	local right = CreateFrame("Frame", nil, f)
	right:SetPoint("TOPLEFT", listInset, "TOPRIGHT", 12, 0)
	right:SetPoint("BOTTOMRIGHT", -14, 44)

	local titleLabel = right:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	titleLabel:SetPoint("TOPLEFT", 0, 0)
	titleLabel:SetText("Title")

	local titleBox = CreateFrame("EditBox", nil, right, "InputBoxTemplate")
	titleBox:SetPoint("TOPLEFT", 6, -14)
	titleBox:SetPoint("TOPRIGHT", -2, -14)
	titleBox:SetHeight(22)
	titleBox:SetAutoFocus(false)
	titleBox:SetMaxLetters(60)
	titleBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	titleBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	titleBox:SetScript("OnTextChanged", function(self, userInput)
		if not userInput or f.loading then return end
		local note = ns.GetNote(selectedId)
		if not note then return end
		note.title = strtrim(self:GetText())
		ns.NoteEdited(selectedId, f)
	end)
	titleBox:SetScript("OnKeyDown", function(self, key)
		ns.HandleUndoKey(selectedId, key, self, "title")
	end)

	local bodyInset = CreateFrame("Frame", nil, right, "InsetFrameTemplate")
	bodyInset:SetPoint("TOPLEFT", 0, -42)
	bodyInset:SetPoint("BOTTOMRIGHT", 0, 0)

	local bodyBar = CreateFrame("EventFrame", nil, bodyInset, "MinimalScrollBar")
	bodyBar:SetPoint("TOPRIGHT", -6, -6)
	bodyBar:SetPoint("BOTTOMRIGHT", -6, 6)

	local body = CreateFrame("Frame", nil, bodyInset, "ScrollingEditBoxTemplate")
	body:SetPoint("TOPLEFT", 6, -6)
	body:SetPoint("BOTTOMRIGHT", bodyBar, "BOTTOMLEFT", -4, 0)
	body:SetFontObject(ns.font)
	body:SetTextInsets(2, 2, 2, 2)
	body:SetDefaultText("Type your note here...")
	ScrollUtil.RegisterScrollBoxWithScrollBar(body:GetScrollBox(), bodyBar)
	body:RegisterCallback("OnTextChanged", function(_, _, userChanged)
		if not userChanged or f.loading then return end
		local note = ns.GetNote(selectedId)
		if not note then return end
		note.text = body:GetInputText()
		ns.NoteEdited(selectedId, f)
	end, f)
	body:RegisterCallback("OnKeyDown", function(_, _, key)
		ns.HandleUndoKey(selectedId, key, body, "text")
	end, f)
	f.fontSize = ns.db.fontSize

	local emptyRight = f:CreateFontString(nil, "ARTWORK", "GameFontDisableLarge")
	emptyRight:SetPoint("CENTER", right, "CENTER")
	emptyRight:SetText("Select a note on the left")

	-- Footer
	local new = Button(f, "New note", 120)
	new:SetPoint("BOTTOMLEFT", 18, 14)
	new:SetScript("OnClick", function()
		local note = ns.CreateNote()
		ns.SelectNote(note.id)
		body:SetFocus()
	end)

	local close = Button(f, CLOSE, 90)
	close:SetPoint("BOTTOMRIGHT", -18, 14)
	close:SetScript("OnClick", function() f:Hide() end)

	local options = Button(f, "Options", 90)
	options:SetPoint("RIGHT", close, "LEFT", -8, 0)
	options:SetScript("OnClick", function() ns.ToggleOptions() end)

	local delete = Button(f, DELETE, 90)
	delete:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 0, -30)
	delete:SetScript("OnClick", function() ns.ConfirmDelete(selectedId) end)

	local showHide = Button(f, "Show on screen", 140)
	showHide:SetPoint("LEFT", delete, "RIGHT", 8, 0)
	showHide:SetScript("OnClick", function()
		local note = ns.GetNote(selectedId)
		if note then ns.SetNoteShown(note.id, not note.shown) end
	end)

	-- Fill the editor from the selected note.
	function f:LoadSelected()
		local note = ns.GetNote(selectedId)
		if note then ns.GetHistory(note) end
		self.loading = true
		titleBox:SetText(note and note.title or "")
		body:SetText(note and note.text or "")
		self.loading = false
		titleBox:SetShown(note ~= nil)
		titleLabel:SetShown(note ~= nil)
		bodyInset:SetShown(note ~= nil)
		emptyRight:SetShown(note == nil and ns.CountNotes() > 0)
		delete:SetEnabled(note ~= nil)
		showHide:SetEnabled(note ~= nil)
		showHide:SetText(note and note.shown and "Hide from screen" or "Show on screen")
	end

	function f:Refresh()
		local list = ns.SortedNotes()
		local provider = CreateDataProvider(list)
		scrollBox:SetDataProvider(provider, ScrollBoxConstants.RetainScrollPosition)
		emptyList:SetShown(#list == 0)
		perChar:SetChecked(ns.db.perCharacter)
		poolLabel:SetText(ns.db.perCharacter
			and ("Notes of " .. UnitName("player"))
			or "Account notes")
		if f.fontSize ~= ns.db.fontSize then
			f.fontSize = ns.db.fontSize
			body:SetFontObject(ns.font)
		end
	end

	-- Only the list and the show/hide button; leaves the editor (and its cursor) alone.
	function f:RefreshList()
		self:Refresh()
		local note = ns.GetNote(selectedId)
		showHide:SetText(note and note.shown and "Hide from screen" or "Show on screen")
	end

	f:SetScript("OnShow", function(self)
		ns.RefreshOverview(selectedId)
	end)
	f:SetScript("OnHide", function()
		titleBox:ClearFocus()
		body:ClearFocus()
	end)

	return f
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------
function ns.SelectNote(id)
	selectedId = ns.GetNote(id) and id or nil
	if not overview then return end
	overview:Refresh()
	overview:LoadSelected()
end

-- Rebuild the list after notes were added, removed, shown or hidden.
-- selectId (optional) picks a note; otherwise the selection is kept if it
-- still exists, or falls back to the newest note.
function ns.RefreshOverview(selectId)
	if not (overview and overview:IsShown()) then
		if selectId then selectedId = selectId end
		return
	end
	local id = selectId or selectedId
	if not ns.GetNote(id) then
		local first = ns.SortedNotes()[1]
		id = first and first.id
	end
	ns.SelectNote(id)
end

-- A note's text or title changed somewhere.
function ns.SyncOverview(id, source)
	if not (overview and overview:IsShown()) then return end
	if id == selectedId and source ~= overview then
		overview:LoadSelected()
	end
	overview:RefreshList()
end

function ns.ShowOverview(id)
	overview = overview or BuildWindow()
	if id then selectedId = id end
	if overview:IsShown() then
		ns.RefreshOverview(id)
	else
		overview:Show()
	end
	overview:Raise()
end

function ns.ToggleOverview()
	if overview and overview:IsShown() then
		overview:Hide()
	else
		ns.ShowOverview()
	end
end
