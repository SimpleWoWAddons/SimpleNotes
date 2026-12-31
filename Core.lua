local ADDON, ns = ...

---------------------------------------------------------------------------
-- Saved variables
--   SimpleNotesDB      = { settings = {...}, notes = {...}, nextId = n }  (account)
--   SimpleNotesCharDB  = { notes = {...}, nextId = n }                    (this character)
-- Notes are keyed by id. Which pool is used depends on settings.perCharacter;
-- both pools are always kept, so switching never loses anything.
---------------------------------------------------------------------------
ns.defaults = {
	perCharacter = false,   -- each character has its own notes
	confirmDelete = true,   -- ask before deleting a note
	defaultColor = "yellow",
	defaultWidth = 220,
	defaultHeight = 180,
	fontSize = 12,
	opacity = 0.95,
}

ns.MIN_W, ns.MIN_H, ns.MAX_W, ns.MAX_H = 140, 100, 600, 600

-- Background / border tints. Kept dark so the white text stays readable.
ns.colors = {
	{ key = "yellow", name = "Yellow", bg = { 0.42, 0.36, 0.10 }, border = { 1.00, 0.82, 0.00 } },
	{ key = "blue",   name = "Blue",   bg = { 0.10, 0.20, 0.42 }, border = { 0.40, 0.65, 1.00 } },
	{ key = "green",  name = "Green",  bg = { 0.10, 0.32, 0.12 }, border = { 0.40, 0.90, 0.40 } },
	{ key = "pink",   name = "Pink",   bg = { 0.42, 0.14, 0.30 }, border = { 1.00, 0.50, 0.80 } },
	{ key = "purple", name = "Purple", bg = { 0.26, 0.14, 0.42 }, border = { 0.70, 0.50, 1.00 } },
	{ key = "grey",   name = "Grey",   bg = { 0.25, 0.25, 0.25 }, border = { 0.75, 0.75, 0.75 } },
	{ key = "dark",   name = "Dark",   bg = { 0.04, 0.04, 0.04 }, border = { 0.50, 0.50, 0.50 } },
}

function ns.GetColor(key)
	for _, c in ipairs(ns.colors) do
		if c.key == key then return c end
	end
	return ns.colors[1]
end

local function CopyDefaults(src, dst)
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then dst[k] = {} end
			CopyDefaults(v, dst[k])
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
	return dst
end
ns.CopyDefaults = CopyDefaults

local function InitPool(pool)
	pool.notes = pool.notes or {}
	pool.nextId = pool.nextId or 1
	return pool
end

local function RefreshWindow()
	if ns.optionsFrame and ns.optionsFrame:IsShown() then ns.optionsFrame:Refresh() end
end
ns.RefreshWindow = RefreshWindow

function ns.ResetAll()
	-- Settings only: notes are never touched by a reset, and the
	-- per-character choice is kept so the notes on screen don't swap.
	local perCharacter = ns.db.perCharacter
	wipe(ns.db)
	CopyDefaults(ns.defaults, ns.db)
	ns.db.perCharacter = perCharacter
	ns.Apply()
end

---------------------------------------------------------------------------
-- Notes
---------------------------------------------------------------------------
function ns.Pool()
	return ns.db.perCharacter and SimpleNotesCharDB or SimpleNotesDB
end

function ns.GetNote(id)
	return id and ns.Pool().notes[id]
end

-- The note's title, or else its first few words.
function ns.NoteTitle(note)
	local title = note.title and strtrim(note.title) or ""
	if title ~= "" then return title end
	local words = {}
	for word in (note.text or ""):gmatch("%S+") do
		words[#words + 1] = word
		if #words == 5 then break end
	end
	if #words == 0 then return "Untitled note" end
	local s = table.concat(words, " ")
	if #s > 40 then s = s:sub(1, 37) .. "..." end
	return s
end

function ns.SortedNotes()
	local list = {}
	for _, note in pairs(ns.Pool().notes) do list[#list + 1] = note end
	table.sort(list, function(a, b)
		if a.modified ~= b.modified then return (a.modified or 0) > (b.modified or 0) end
		return a.id > b.id
	end)
	return list
end

function ns.CountNotes()
	local n = 0
	for _ in pairs(ns.Pool().notes) do n = n + 1 end
	return n
end

-- New notes cascade a little from the centre so they don't stack exactly.
local cascade = 0
function ns.CreateNote(title, show)
	local pool = ns.Pool()
	local id = pool.nextId
	pool.nextId = id + 1
	cascade = (cascade + 1) % 8
	local now = time()
	local note = {
		id = id,
		title = title or "",
		text = "",
		shown = show ~= false,
		locked = false,
		color = ns.db.defaultColor,
		width = ns.db.defaultWidth,
		height = ns.db.defaultHeight,
		point = { "CENTER", -150 + cascade * 24, 120 - cascade * 24 },
		created = now,
		modified = now,
	}
	pool.notes[id] = note
	if note.shown then ns.ShowNote(id, true) end
	ns.RefreshOverview(id)
	return note
end

function ns.DeleteNote(id)
	local pool = ns.Pool()
	if not pool.notes[id] then return end
	ns.ReleaseNoteFrame(id)
	pool.notes[id] = nil
	ns.RefreshOverview()
	RefreshWindow()
end

-- Called whenever a note's text/title changes; source is the frame that
-- made the change so it doesn't get its own text pushed back at it.
function ns.NoteEdited(id, source)
	local note = ns.GetNote(id)
	if not note then return end
	note.modified = time()
	ns.SyncNote(id, source)
	ns.SyncOverview(id, source)
end

function ns.SetNoteShown(id, shown)
	local note = ns.GetNote(id)
	if not note then return end
	note.shown = shown
	if shown then ns.ShowNote(id) else ns.HideNote(id) end
	ns.RefreshOverview()
	RefreshWindow()
end

function ns.SetAllShown(shown)
	for id in pairs(ns.Pool().notes) do
		ns.Pool().notes[id].shown = shown
	end
	ns.Apply()
	ns.RefreshOverview()
	RefreshWindow()
end

function ns.AnyShown()
	for _, note in pairs(ns.Pool().notes) do
		if note.shown then return true end
	end
	return false
end

function ns.SetPerCharacter(on)
	ns.ReleaseAllNoteFrames()
	ns.db.perCharacter = on and true or false
	ns.Apply()
	ns.RefreshOverview()
	RefreshWindow()
end

---------------------------------------------------------------------------
-- Delete confirmation
---------------------------------------------------------------------------
StaticPopupDialogs["SIMPLENOTES_DELETE"] = {
	text = "Delete note \"%s\"?\nThis cannot be undone.",
	button1 = YES,
	button2 = NO,
	OnAccept = function(_, data) ns.DeleteNote(data) end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	showAlert = true,
	preferredIndex = 3,
}

function ns.ConfirmDelete(id)
	local note = ns.GetNote(id)
	if not note then return end
	if not ns.db.confirmDelete then
		ns.DeleteNote(id)
		return
	end
	StaticPopup_Show("SIMPLENOTES_DELETE", ns.NoteTitle(note), nil, id)
end

---------------------------------------------------------------------------
-- Init & slash command
---------------------------------------------------------------------------
function ns.Print(msg)
	print("|cff66bbffSimpleNotes|r: " .. msg)
end

-- Font object shared by every note body, so the size option updates them all.
ns.font = CreateFont("SimpleNotesFont")
ns.font:CopyFontObject(GameFontHighlight)

function ns.Apply()
	local path, _, flags = GameFontHighlight:GetFont()
	ns.font:SetFont(path, ns.db.fontSize, flags or "")
	ns.ApplyNotes()
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		SimpleNotesDB = InitPool(SimpleNotesDB or {})
		SimpleNotesCharDB = InitPool(SimpleNotesCharDB or {})
		SimpleNotesDB.settings = SimpleNotesDB.settings or {}
		ns.db = CopyDefaults(ns.defaults, SimpleNotesDB.settings)
		self:UnregisterEvent("ADDON_LOADED")
	elseif event == "PLAYER_LOGIN" then
		ns.Apply()
		ns.CreateOptions()
	end
end)

SLASH_SIMPLENOTES1 = "/sn"
SLASH_SIMPLENOTES2 = "/simplenotes"
SlashCmdList.SIMPLENOTES = function(msg)
	msg = strtrim(msg or "")
	local cmd, rest = msg:match("^(%S*)%s*(.-)$")
	cmd = (cmd or ""):lower()
	if cmd == "" or cmd == "list" or cmd == "overview" then
		ns.ToggleOverview()
	elseif cmd == "new" or cmd == "add" then
		ns.CreateNote(rest ~= "" and rest or nil)
	elseif cmd == "show" then
		ns.SetAllShown(true)
	elseif cmd == "hide" then
		ns.SetAllShown(false)
	elseif cmd == "options" or cmd == "config" then
		ns.ToggleOptions()
	elseif cmd == "reset" then
		ns.ResetAll()
		RefreshWindow()
		ns.Print("Settings reset (your notes were kept).")
	else
		ns.Print("Commands: /sn (overview), /sn new [title], /sn show, /sn hide, /sn options, /sn reset")
	end
end
