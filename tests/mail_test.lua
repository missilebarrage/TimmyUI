-- Mail > Open All skips mail from players.

local function Inbox(w)
	w.inbox = {
		{ sender = "Stormwind Auction House", money = 5000 },
		{ sender = "Grakkar", items = 2, canReply = true },
		{ sender = "Thaddeus Webb", items = 1 },
		{ sender = "Velyndra", items = 1, cod = 300, canReply = true },
		{ sender = "Game Master", items = 1, gm = true },
		{ sender = "Tim", money = 100, canReply = true }, -- an alt of yours is a player too
	}
end

local function OpenAll(w)
	w.env.OpenAllMail:Click()
end

test("mail: on by default; Open All takes only from the game's mail", function()
	local w, ns = load()
	eq(ns.db.mailSkipPlayers, true)
	ok(ns.Mail.IsHooked(), "Blizzard's button found")
	Inbox(w)
	OpenAll(w)
	same(w.taken, { "Stormwind Auction House", "Thaddeus Webb" }, "auction house and NPC mail")
	ok(w.printed[#w.printed]:find("Open All left 3 mail from players unopened", 1, true), "chat says so")
end)

test("mail: switched off, Open All follows Blizzard's own rules", function()
	local w = load(nil, { mailSkipPlayers = false })
	Inbox(w)
	local count = #w.printed
	OpenAll(w)
	same(w.taken, { "Stormwind Auction House", "Grakkar", "Thaddeus Webb", "Tim" }, "not GM or cash-on-delivery mail")
	eq(#w.printed, count, "nothing said")
end)

test("mail: nothing said when no player mail is left, nor when the mailbox closes after", function()
	local w = load()
	w.inbox = { { sender = "Stormwind Auction House", money = 5000 }, { sender = "Thaddeus Webb", items = 1 } }
	local count = #w.printed
	OpenAll(w)
	same(w.taken, { "Stormwind Auction House", "Thaddeus Webb" })
	eq(#w.printed, count)
	Inbox(w)
	OpenAll(w)
	count = #w.printed
	w.env.OpenAllMail:StopOpening() -- the mailbox closes (OnHide)
	eq(#w.printed, count, "said once per run")
end)

test("mail: the mailbox's addon loading later is fine", function()
	local w, ns = load({ mailLater = true })
	ok(not ns.Mail.IsHooked(), "not there yet")
	w:LoadMailbox()
	ok(ns.Mail.IsHooked())
	Inbox(w)
	OpenAll(w)
	same(w.taken, { "Stormwind Auction House", "Thaddeus Webb" })
end)

test("mail: the Open All button's tooltip says what it leaves, while on", function()
	local w, ns = load()
	w:Hover(w.env.OpenAllMail)
	local calls = {}
	for _, call in ipairs(w.tooltip) do
		calls[#calls + 1] = call[1]
	end
	same(calls, { "SetOwner", "SetText", "AddLine", "Show" })
	ok(w.tooltip[3][2]:find("Mail from players is left for you", 1, true))
	ns.Set("mailSkipPlayers", false)
	w:Hover(nil)
	w.tooltip = {}
	w:Hover(w.env.OpenAllMail)
	same(w.tooltip, {}, "no tooltip while off")
end)

test("mail: the Mail page has the switch", function()
	local w, ns = load()
	local setting = Option(w, "mail", "mailSkipPlayers")
	eq(setting.kind, "toggle")
	setting:SetValue(false)
	eq(ns.db.mailSkipPlayers, false)
end)
