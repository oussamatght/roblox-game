--!strict
-- Squad UX: ping (middle mouse / Z / D-pad up, or long-press on touch via the Ping button), quick chat (F1-F6 /
-- D-pad left-right cycle), invite prompts (modal) and ping markers. Teammate markers: SquadHUDController.
local Players = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)

local S = {}
S.Deps = { "HUDController", "InputController" }
local hud, input: any
local squad: { leader: number, members: { number } }? = nil
local CHATS = { "need_ammo", "need_medic", "cover_me", "enemy_spotted", "moving_out", "thanks" }
local PING_COLORS =
	{ enemy = Theme.Color.Red, loot = Theme.Color.Amber, danger = Theme.Color.Red, go = Theme.Color.Green }
local chatIndex = 1

function S:Init(all)
	hud, input = all.HUDController, all.InputController
end

function S.members(): { number }
	return squad and squad.members or {}
end

function S.invite(userId: number)
	Net.fire("SquadInvite", userId)
end

local function aimPoint(): (Vector3?, string)
	local cam = Workspace.CurrentCamera
	if not cam then
		return nil, "go"
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { Players.LocalPlayer.Character :: Instance }
	local hit = Workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 500, params)
	if not hit then
		return nil, "go"
	end
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	if model and model:GetAttribute("EntityId") then
		return hit.Position, "enemy"
	elseif model and model:HasTag("LootContainer") then
		return hit.Position, "loot"
	end
	return hit.Position, "go"
end

local function showPing(fromId: number, pos: Vector3, kind: string, life: number)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size, p.Position = Vector3.new(1, 1, 1), pos + Vector3.new(0, 2, 0)
	local g = Instance.new("BillboardGui")
	g.Size, g.AlwaysOnTop, g.LightInfluence = UDim2.fromOffset(140, 40), true, 0
	local who = Players:GetPlayerByUserId(fromId)
	local t = C.label(g, "▼ " .. Loc.t("ping." .. kind) .. (who and ("\n" .. who.DisplayName) or ""), {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = PING_COLORS[kind] or Theme.Color.Amber,
		TextSize = 14,
	})
	t.TextStrokeTransparency = 0.3
	g.Parent = p
	p.Parent = Workspace
	task.delay(life, function()
		p:Destroy()
	end)
end

function S:Start()
	local player = Players.LocalPlayer
	local function ping()
		local pos, kind = aimPoint()
		if pos then
			Net.fire("PingMark", pos, kind)
		end
	end
	-- keyboard/gamepad ping comes through InputController (Config.Controls "Ping"); middle mouse + the touch button here
	ContextActionService:BindAction("EchoPing", function(_, state)
		if state == Enum.UserInputState.Begin then
			ping()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.UserInputType.MouseButton3)
	ContextActionService:SetTitle("EchoPing", "◎")
	ContextActionService:SetPosition("EchoPing", UDim2.new(1, -200, 1, -200))
	-- gamepad quick chat: each R3 press cycles the message; it sends 1.2 s after the last press
	local chatSeq = 0
	input.ActionBegan:Connect(function(action: string)
		if action == "Ping" then
			ping()
		elseif action == "QuickChat" and input.device() == "gamepad" then
			chatIndex = chatIndex % #CHATS + 1
			chatSeq += 1
			local mine = chatSeq
			hud.toast("▶ " .. Loc.t("qc." .. CHATS[chatIndex]))
			task.delay(1.2, function()
				if chatSeq == mine then
					Net.fire("QuickChat", CHATS[chatIndex])
				end
			end)
		end
	end)
	ContextActionService:BindAction(
		"EchoQuickChat",
		function(_, state, inp)
			if state ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			local fkeys = {
				Enum.KeyCode.F1,
				Enum.KeyCode.F2,
				Enum.KeyCode.F3,
				Enum.KeyCode.F4,
				Enum.KeyCode.F5,
				Enum.KeyCode.F6,
			}
			local i = table.find(fkeys, inp.KeyCode)
			if i then
				Net.fire("QuickChat", CHATS[i])
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.KeyCode.F1,
		Enum.KeyCode.F2,
		Enum.KeyCode.F3,
		Enum.KeyCode.F4,
		Enum.KeyCode.F5,
		Enum.KeyCode.F6
	)
	Net.on("PingShow", showPing)
	Net.on("SquadState", function(s)
		squad = s
		-- Phase E9: teammate nameplates moved to SquadHUDController (world markers with health and status)
		for _, p in Players:GetPlayers() do
			local head = p.Character and p.Character:FindFirstChild("Head")
			local tag = head and head:FindFirstChild("SquadTag")
			if tag then
				tag:Destroy()
			end
		end
	end)
	Net.on("SquadInvited", function(fromId: number, name: string)
		local gui = player:WaitForChild("PlayerGui"):FindFirstChild("Screens")
			or player:WaitForChild("PlayerGui")
		local modal: Frame
		modal = C.modal(gui, Loc.t("squad.title"), Loc.t("squad.invite", { name = name }), {
			{
				text = Loc.t("squad.accept"),
				onClick = function()
					Net.fire("SquadRespond", fromId, true)
				end,
			},
			{
				text = Loc.t("common.close"),
				onClick = function()
					Net.fire("SquadRespond", fromId, false)
				end,
			},
		})
		task.delay(25, function()
			if modal.Parent then
				modal:Destroy()
			end
		end)
	end)
end

return S
