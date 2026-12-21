--!strict
-- Phase E33 party client: keeps the party the server sends (PartyState), shows invites and the rejoin offer, sends
-- Roblox friend invites that carry the party (launch data "party:<id>"), and closes the menus when the party
-- launches. The lobby itself is Screens/Party. Everything here is intent; PartyService decides.
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Loc = require(Shared.Localization)
local Config = require(Shared.Config)
local Net = require(Shared.Net.Client)
local C = require(Shared.UI.Components)
local Signal = require(Shared.Util.Signal)

local PC = {}
PC.Deps = { "UIController", "MainMenuController", "HUDController" }
PC.Changed = Signal.new() -- (state | nil)
PC.state = nil :: any

local ui, menu, hud: any

function PC:Init(all)
	ui, menu, hud = all.UIController, all.MainMenuController, all.HUDController
end

local function screensGui(): Instance
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	return pg:FindFirstChild("Screens") or pg
end

-- Roblox's own friend-invite window; the invite carries the party so the friend is offered it on arrival
function PC.inviteFriends(): boolean
	local me = Players.LocalPlayer
	local okCan, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, me)
	if not okCan or not can then
		hud.toast(Loc.t("party.invite.unavailable"))
		return false
	end
	local ok = pcall(function()
		local opts = Instance.new("ExperienceInviteOptions")
		local st = PC.state
		if st then
			opts.LaunchData = "party:" .. tostring(st.id)
		end
		opts.PromptMessage = Loc.t("party.invite.message")
		SocialService:PromptGameInvite(me, opts)
	end)
	return ok
end

function PC.isLeader(): boolean
	return PC.state ~= nil and PC.state.leader == Players.LocalPlayer.UserId
end

function PC:Start()
	Net.on("PartyState", function(st: any)
		PC.state = st
		PC.Changed:Fire(st)
	end)
	Net.on("PartyInvited", function(partyId: number, fromName: string, mode: string)
		local modal: Frame
		modal = C.modal(
			screensGui(),
			Loc.t("party.title"),
			Loc.t("party.invited", { name = fromName, mode = Loc.t("party.mode." .. mode) }),
			{
				{
					text = Loc.t("squad.accept"),
					onClick = function()
						task.spawn(function()
							local ok, why = Net.invoke("PartyRespond", partyId, true)
							if ok then
								ui.open("Party")
							else
								hud.toast(Loc.t("party.err." .. tostring(why)))
							end
						end)
					end,
				},
				{
					text = Loc.t("party.decline"),
					onClick = function()
						task.spawn(Net.invoke, "PartyRespond", partyId, false)
					end,
				},
			}
		)
		task.delay(Config.get("Party").inviteTimeout - 5, function()
			if modal.Parent then
				modal:Destroy()
			end
		end)
	end)
	Net.on("PartyRejoinOffer", function()
		C.modal(screensGui(), Loc.t("party.title"), Loc.t("party.rejoin.offer"), {
			{
				text = Loc.t("party.rejoin"),
				onClick = function()
					task.spawn(function()
						local ok = Net.invoke("PartyRejoin")
						if not ok then
							hud.toast(Loc.t("party.rejoin.failed"))
						end
					end)
				end,
			},
			{ text = Loc.t("common.close"), onClick = function() end },
		})
	end)
	Net.on("PartyLaunched", function()
		-- the squad is going in: close the lobby and the main menu
		if ui.current() then
			ui.close()
		end
		if menu.isOpen() then
			menu.hide()
		end
	end)
	task.spawn(function()
		PC.state = Net.invoke("PartyGet")
		PC.Changed:Fire(PC.state)
	end)
end

return PC
