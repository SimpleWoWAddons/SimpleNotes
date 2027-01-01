local _, ns = ...

local frames = {}  -- note id -> frame currently showing that note
local spare = {}   -- released frames, reused for new notes

local BACKDROP = {
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
	tile = true, tileSize = 16, edgeSize = 16,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local LOCK_ICON = "Interface\\PetBattles\\PetBattle-LockIcon"

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function SavePosition(f)
	local note = ns.GetNote(f.noteId)
	if not note then return end
	-- Store against the screen centre so it survives resolution/scale changes.
	local cx, cy = f:GetCenter()
	local ux, uy = UIParent:GetCenter()
	local scale = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
	note.point = { "CENTER", math.floor(cx * scale - ux + 0.5), math.floor(cy * scale - uy + 0.5) }
	note.width = math.floor(f:GetWidth() + 0.5)
	note.height = math.floor(f:GetHeight() + 0.5)
	f:ClearAllPoints()
	f:SetPoint(unpack(note.point))
end

local function ShowTooltip(owner, text, sub)
	GameTooltip:SetOwner(owner, "ANCHOR_TOP")
	GameTooltip:SetText(text, 1, 1, 1)
	if sub then GameTooltip:AddLine(sub, nil, nil, nil, true) end
	GameTooltip:Show()
end

local function HeaderButton(parent, size)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)
	b:SetScript("OnLeave", GameTooltip_Hide)
	return b
end

local function OpenMenu(f)
	local id = f.noteId
	MenuUtil.CreateContextMenu(f, function(_, root)
		local note = ns.GetNote(id)
		if not note then return end
		root:CreateTitle(ns.NoteTitle(note))
		root:CreateButton("Rename", function() f:StartRename() end)
		root:CreateCheckbox("Locked",
			function() return note.locked end,
			function() ns.SetNoteLocked(id, not note.locked) end)
		local colors = root:CreateButton("Colour")
		for _, c in ipairs(ns.colors) do
			colors:CreateRadio(c.name,
				function() return note.color == c.key end,
				function() ns.SetNoteColor(id, c.key) end)
		end
		root:CreateDivider()
		root:CreateButton("Hide note", function() ns.SetNoteShown(id, false) end)
		root:CreateButton("Open overview", function() ns.ShowOverview(id) end)
		root:CreateButton("|cffff4040Delete note|r", function() ns.ConfirmDelete(id) end)
	end)
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------
local noteMethods = {}

function noteMethods:UpdateLock()
	local note = ns.GetNote(self.noteId)
	local locked = note and note.locked
	self.lock.icon:SetDesaturated(not locked)
	self.lock.icon:SetAlpha(locked and 1 or 0.35)
	self.grip:SetShown(not locked)
end

function noteMethods:UpdateColor()
	local note = ns.GetNote(self.noteId)
	local c = ns.GetColor(note and note.color)
	self:SetBackdropColor(c.bg[1], c.bg[2], c.bg[3], ns.db.opacity)
	self:SetBackdropBorderColor(c.border[1], c.border[2], c.border[3], 1)
	self.headerBg:SetColorTexture(c.border[1], c.border[2], c.border[3], 0.18)
end

function noteMethods:UpdateTitle()
	local note = ns.GetNote(self.noteId)
	if note then self.title:SetText(ns.NoteTitle(note)) end
end

function noteMethods:Load()
	local note = ns.GetNote(self.noteId)
	if not note then return end
	ns.GetHistory(note)
	self:SetSize(note.width or ns.db.defaultWidth, note.height or ns.db.defaultHeight)
	self:ClearAllPoints()
	self:SetPoint(unpack(note.point or { "CENTER", 0, 0 }))
	self.loading = true
	self.body:SetText(note.text or "")
	self.loading = false
	self:UpdateTitle()
	self:UpdateColor()
	self:UpdateLock()
end

function noteMethods:StartRename()
	local note = ns.GetNote(self.noteId)
	if not note then return end
	self.title:Hide()
	self.titleEdit.original = note.title or "" -- Ctrl+Z while renaming goes back to this
	self.titleEdit:SetText(note.title or "")
	self.titleEdit:Show()
	self.titleEdit:SetFocus()
	self.titleEdit:HighlightText()
end

local function FinishRename(edit)
	local f = edit:GetParent():GetParent()
	local note = ns.GetNote(f.noteId)
	if note and edit:IsShown() then
		note.title = strtrim(edit:GetText())
		ns.NoteEdited(f.noteId, f)
	end
	edit:Hide()
	f.title:Show()
	f:UpdateTitle()
end

local frameCount = 0
local function CreateNoteFrame()
	frameCount = frameCount + 1
	local f = CreateFrame("Frame", "SimpleNotesNote" .. frameCount, UIParent, "BackdropTemplate")
	Mixin(f, noteMethods)
	f:SetBackdrop(BACKDROP)
	f:SetFrameStrata("MEDIUM")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:SetResizable(true)
	f:SetResizeBounds(ns.MIN_W, ns.MIN_H, ns.MAX_W, ns.MAX_H)
	f:EnableMouse(true)

	-- Header: drag to move, double-click to rename, right-click for the menu.
	local header = CreateFrame("Button", nil, f)
	header:SetPoint("TOPLEFT", 6, -6)
	header:SetPoint("TOPRIGHT", -6, -6)
	header:SetHeight(20)
	header:RegisterForDrag("LeftButton")
	header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	f.header = header

	f.headerBg = header:CreateTexture(nil, "BACKGROUND")
	f.headerBg:SetAllPoints()

	header:SetScript("OnDragStart", function()
		local note = ns.GetNote(f.noteId)
		if note and not note.locked then f:StartMoving() end
	end)
	header:SetScript("OnDragStop", function()
		f:StopMovingOrSizing()
		SavePosition(f)
	end)
	header:SetScript("OnClick", function(_, button)
		if button == "RightButton" then OpenMenu(f) end
	end)
	header:SetScript("OnDoubleClick", function(_, button)
		if button == "LeftButton" then f:StartRename() end
	end)

	-- Header buttons, right to left: delete, hide, lock.
	local close = CreateFrame("Button", nil, header, "UIPanelCloseButtonNoScripts")
	close:SetSize(22, 22)
	close:SetPoint("RIGHT", 3, 0)
	close:SetScript("OnClick", function() ns.ConfirmDelete(f.noteId) end)
	close:SetScript("OnEnter", function(self) ShowTooltip(self, "Delete note") end)
	close:SetScript("OnLeave", GameTooltip_Hide)

	local hide = HeaderButton(header, 18)
	hide:SetPoint("RIGHT", close, "LEFT", 1, 0)
	hide:SetNormalTexture("Interface\\Buttons\\UI-Panel-HideButton-Up")
	hide:SetPushedTexture("Interface\\Buttons\\UI-Panel-HideButton-Down")
	hide:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
	hide:SetScript("OnClick", function() ns.SetNoteShown(f.noteId, false) end)
	hide:SetScript("OnEnter", function(self)
		ShowTooltip(self, "Hide note", "It stays in the overview (/sn), where you can show it again.")
	end)

	local lock = HeaderButton(header, 14)
	lock:SetPoint("RIGHT", hide, "LEFT", -3, 0)
	lock.icon = lock:CreateTexture(nil, "ARTWORK")
	lock.icon:SetAllPoints()
	lock.icon:SetTexture(LOCK_ICON)
	lock:SetScript("OnClick", function()
		local note = ns.GetNote(f.noteId)
		if note then ns.SetNoteLocked(f.noteId, not note.locked) end
	end)
	lock:SetScript("OnEnter", function(self)
		local note = ns.GetNote(f.noteId)
		ShowTooltip(self, note and note.locked and "Unlock note" or "Lock note",
			"A locked note can't be moved or resized.")
	end)
	f.lock = lock

	local title = header:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	title:SetPoint("LEFT", 4, 0)
	title:SetPoint("RIGHT", lock, "LEFT", -4, 0)
	title:SetJustifyH("LEFT")
	title:SetWordWrap(false)
	f.title = title

	local titleEdit = CreateFrame("EditBox", nil, header)
	titleEdit:SetPoint("LEFT", 4, 0)
	titleEdit:SetPoint("RIGHT", lock, "LEFT", -4, 0)
	titleEdit:SetHeight(18)
	titleEdit:SetFontObject("GameFontNormal")
	titleEdit:SetAutoFocus(false)
	titleEdit:SetMaxLetters(60)
	titleEdit:Hide()
	titleEdit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	titleEdit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	titleEdit:SetScript("OnEditFocusLost", FinishRename)
	-- The rename only reaches the note when it finishes, so undo here just
	-- restores the title from before the rename started.
	titleEdit:SetScript("OnKeyDown", function(self, key)
		if key == "Z" and IsControlKeyDown() and self.original then
			self:SetText(self.original)
			self:SetCursorPosition(#self.original)
		end
	end)
	f.titleEdit = titleEdit

	-- Body: multi-line scrolling edit box with a scroll bar that shows when needed.
	local scrollBar = CreateFrame("EventFrame", nil, f, "MinimalScrollBar")
	scrollBar:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -2, -6)
	scrollBar:SetPoint("BOTTOMRIGHT", -10, 18)

	local body = CreateFrame("Frame", nil, f, "ScrollingEditBoxTemplate")
	body:SetFontObject(ns.font)
	body:SetTextInsets(2, 2, 2, 2)
	body:SetDefaultText("Type your note here...")
	f.fontSize = ns.db.fontSize
	f.body = body

	local scrollBox = body:GetScrollBox()
	ScrollUtil.RegisterScrollBoxWithScrollBar(scrollBox, scrollBar)
	local withBar = {
		CreateAnchor("TOPLEFT", header, "BOTTOMLEFT", 4, -4),
		CreateAnchor("BOTTOMRIGHT", scrollBar, "BOTTOMLEFT", -4, 0),
	}
	local withoutBar = {
		withBar[1],
		CreateAnchor("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 16),
	}
	ScrollUtil.AddManagedScrollBarVisibilityBehavior(scrollBox, scrollBar, withBar, withoutBar)
	body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 4, -4)
	body:SetPoint("BOTTOMRIGHT", -10, 16)

	body:RegisterCallback("OnTextChanged", function(_, _, userChanged)
		if f.loading or not userChanged then return end
		local note = ns.GetNote(f.noteId)
		if not note then return end
		note.text = body:GetInputText()
		ns.NoteEdited(f.noteId, f)
	end, f)
	body:RegisterCallback("OnKeyDown", function(_, _, key)
		ns.HandleUndoKey(f.noteId, key, body, "text")
	end, f)

	-- Resize grip, bottom right.
	local grip = CreateFrame("Button", nil, f)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -4, 4)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then f:StartSizing("BOTTOMRIGHT") end
	end)
	grip:SetScript("OnMouseUp", function()
		f:StopMovingOrSizing()
		SavePosition(f)
	end)
	f.grip = grip

	return f
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------
-- focus: put the cursor in the body straight away (new notes).
function ns.ShowNote(id, focus)
	local note = ns.GetNote(id)
	if not note then return end
	local f = frames[id]
	if not f then
		f = table.remove(spare) or CreateNoteFrame()
		f.noteId = id
		frames[id] = f
	end
	f:Load()
	f:Show()
	f:Raise()
	if focus then f.body:SetFocus() end
end

function ns.HideNote(id)
	ns.ReleaseNoteFrame(id)
end

function ns.ReleaseNoteFrame(id)
	local f = frames[id]
	if not f then return end
	f.body:ClearFocus()
	f.titleEdit:Hide()
	f.title:Show()
	f:Hide()
	f.noteId = nil
	frames[id] = nil
	spare[#spare + 1] = f
end

function ns.ReleaseAllNoteFrames()
	for id in pairs(frames) do ns.ReleaseNoteFrame(id) end
end

-- Show/hide frames to match the current pool and re-apply look settings.
function ns.ApplyNotes()
	local notes = ns.Pool().notes
	for id in pairs(frames) do
		if not (notes[id] and notes[id].shown) then ns.ReleaseNoteFrame(id) end
	end
	for id, note in pairs(notes) do
		if note.shown then
			if frames[id] then
				local f = frames[id]
				f:UpdateColor()
				if f.fontSize ~= ns.db.fontSize then
					f.fontSize = ns.db.fontSize
					f.body:SetFontObject(ns.font) -- re-measures the line height
				end
			else
				ns.ShowNote(id)
			end
		end
	end
end

-- Push changed text/title to the sticky frame, unless it made the change.
function ns.SyncNote(id, source)
	local f = frames[id]
	if not f then return end
	f:UpdateTitle()
	if f ~= source then
		local note = ns.GetNote(id)
		f.loading = true
		f.body:SetText(note.text or "")
		f.loading = false
	end
end

function ns.SetNoteLocked(id, locked)
	local note = ns.GetNote(id)
	if not note then return end
	note.locked = locked
	if frames[id] then frames[id]:UpdateLock() end
end

function ns.SetNoteColor(id, color)
	local note = ns.GetNote(id)
	if not note then return end
	note.color = color
	if frames[id] then frames[id]:UpdateColor() end
end

function ns.IsNoteFrameShown(id)
	return frames[id] ~= nil
end
