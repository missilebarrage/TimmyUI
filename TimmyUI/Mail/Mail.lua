-- Mail > Open All skips mail from players: the inbox's Open All button takes gold and items only
-- from mail the game sent (the auction house, NPCs, the postmaster); mail from players stays
-- unopened, for you to open yourself. When a run leaves some, chat says how many. Off until
-- switched on (/timmy > Mail).
--
-- Open All asks its button, mail by mail, whether to skip a mail (ShouldSkipCurrentMail:
-- Blizzard skips GM and cash-on-delivery mail). TimmyUI adds "sent by a player" to that answer:
-- the game lets you reply only to mail from players (GetInboxHeaderInfo's canReply), which is
-- what decides whether the mail's Reply button works. Everything else about Open All (its
-- pacing, full bags, failed items) stays Blizzard's.
local _, ns = ...
local L = ns.L

local Mail = {}
ns.Mail = Mail

local hooked = false
local running = false

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function Header(index, field)
	local ok, value = pcall(function()
		return (select(field, GetInboxHeaderInfo(index)))
	end)
	if not ok or Secret(value) then
		return nil
	end
	return value
end

-- True if inbox mail `index` came from a player (it can be replied to).
function Mail.FromPlayer(index)
	return Header(index, 12) == true
end

-- Mail from players that still holds gold or items.
local function LeftForYou()
	local count = 0
	for index = 1, GetInboxNumItems() do
		if Mail.FromPlayer(index) and ((Header(index, 5) or 0) > 0 or (Header(index, 8) or 0) > 0) then
			count = count + 1
		end
	end
	return count
end

local function ShowHint(button)
	if not ns.db.mailSkipPlayers then
		return
	end
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	GameTooltip:SetText(L.MAIL_HINT_TITLE)
	GameTooltip:AddLine(L.MAIL_HINT, 1, 1, 1, true)
	GameTooltip:Show()
end

local function Hook()
	local button = OpenAllMail
	if hooked or not button or type(button.ShouldSkipCurrentMail) ~= "function" then
		return
	end
	hooked = true
	local original = button.ShouldSkipCurrentMail
	-- The one change to Blizzard's button: its skip check, wrapped (mail isn't protected, so the
	-- taint this carries into Open All is harmless).
	-- luacheck: push ignore 122
	button.ShouldSkipCurrentMail = function(self)
		if original(self) then
			return true
		end
		return ns.db.mailSkipPlayers and Mail.FromPlayer(self.mailIndex) or false
	end
	-- luacheck: pop
	if type(button.StartOpening) == "function" then
		hooksecurefunc(button, "StartOpening", function()
			running = true
		end)
	end
	if type(button.StopOpening) == "function" then
		-- Also runs as the mailbox closes: only a run that started says anything.
		hooksecurefunc(button, "StopOpening", function()
			if not running then
				return
			end
			running = false
			local left = ns.db.mailSkipPlayers and LeftForYou() or 0
			if left > 0 then
				ns.Print(L.MAIL_LEFT:format(left))
			end
		end)
	end
	button:HookScript("OnEnter", ShowHint)
	button:HookScript("OnLeave", GameTooltip_Hide)
end

function Mail.IsHooked()
	return hooked
end

function Mail.Init()
	Hook()
	if not hooked then
		-- The mailbox's addon loads later on some clients.
		ns.RegisterEvent("ADDON_LOADED", function(name)
			if name == "Blizzard_MailFrame" then
				Hook()
			end
		end)
	end
end
