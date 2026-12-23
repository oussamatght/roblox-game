--!strict
-- Phase E15: tester tools on the client. Only for players the server marks "Tester" (Studio, or Balance.adminIds);
-- the server re-checks every command, so this is convenience, not security.
-- E46: every other player ("PublicTester", Config/PublicTest) gets the same TEST button / F8 with the vehicles and
-- weapons tabs only (no chat commands).
--   * TEST button under the minimap and the F8 key open the Test panel (Screens/TestPanel)
--   * chat commands (Logic/TestCommands; TextChatService here, legacy chat via the server): /test /car /tank /heli /plane /vehicle <id> /weapon <id> /allweapons
--     /money [n] /xp [n] /heal /god /goto <zone|place> /mission <id> /skip /day /night /zombies [n] /clear /help
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local TestCommands = require(Shared.Logic.TestCommands)

local TP = {}
TP.Deps = { "UIController", "HUDController" }
local ui, hud: any

function TP:Init(all)
	ui, hud = all.UIController, all.HUDController
end

local function openPanel(word: string?)
	if word == "help" or word == "commands" then
		hud.toast(Loc.t("test.help.short"), Theme.Color.Amber)
	end
	ui.open("TestPanel")
end

-- TextChatService places: one TextChatCommand per word. Legacy-chat places: the server reads Player.Chatted
-- (AdminService) and bumps the "TestPanelOpen" attribute for /test and /help, so both chat systems work.
local commandsMade = false
local function makeChatCommands()
	if commandsMade or TextChatService.ChatVersion ~= Enum.ChatVersion.TextChatService then
		return
	end
	commandsMade = true
	local folder = Instance.new("Folder")
	folder.Name = "EchoTestCommands"
	local function add(word: string, fn: (string) -> ())
		local c = Instance.new("TextChatCommand")
		c.Name = "EchoTest_" .. word
		c.PrimaryAlias = "/" .. word
		c.Triggered:Connect(function(_src: TextSource, text: string)
			fn(text)
		end)
		c.Parent = folder
	end
	for word in TestCommands.PANEL do
		add(word, function()
			openPanel(word)
		end)
	end
	for word in TestCommands.WORDS do
		add(word, function(text: string)
			local cmd, x, y = TestCommands.parse(text)
			if cmd then
				Net.fire("Admin", cmd, x, y)
			end
		end)
	end
	folder.Parent = TextChatService
end

function TP:Start()
	local me = Players.LocalPlayer
	local gui: ScreenGui? = nil
	local function apply()
		local tester = me:GetAttribute("Tester") == true
		local on = tester or me:GetAttribute("PublicTester") == true
		if on and not gui then
			local g = Instance.new("ScreenGui")
			g.Name, g.ResetOnSpawn, g.DisplayOrder = "TestButton", false, 4
			g.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
			local b = Instance.new("TextButton")
			b.Name = "Test"
			b.Position, b.Size = UDim2.fromOffset(16, 208), UDim2.fromOffset(156, 30)
			b.BackgroundColor3, b.BackgroundTransparency = Theme.Color.Black, 0.25
			b.TextColor3, b.Font, b.TextSize = Theme.Color.Amber, Theme.font(true), 15
			b.Text = Loc.t("test.button")
			local corner = Instance.new("UICorner")
			corner.Parent = b
			local stroke = Instance.new("UIStroke")
			stroke.Color, stroke.Thickness = Theme.Color.Amber, 1
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Parent = b
			b.Activated:Connect(function()
				if ui.current() == "TestPanel" then
					ui.close()
				else
					ui.open("TestPanel")
				end
			end)
			b.Parent = g
			g.Parent = me:WaitForChild("PlayerGui")
			gui = g
			ContextActionService:BindAction("EchoTestPanel", function(_, state)
				if state == Enum.UserInputState.Begin then
					if ui.current() == "TestPanel" then
						ui.close()
					else
						ui.open("TestPanel")
					end
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.KeyCode.F8)
			if tester then
				makeChatCommands()
			end
		elseif not on and gui then
			gui:Destroy()
			gui = nil
			ContextActionService:UnbindAction("EchoTestPanel")
		end
	end
	me:GetAttributeChangedSignal("Tester"):Connect(apply)
	me:GetAttributeChangedSignal("PublicTester"):Connect(apply)
	me:GetAttributeChangedSignal("TestPanelOpen"):Connect(function()
		if gui then
			openPanel(me:GetAttribute("TestPanelWord") :: string?)
		end
	end)
	apply()
	Loc.Changed:Connect(function()
		if gui then
			local b = gui:FindFirstChild("Test") :: TextButton?
			if b then
				b.Text = Loc.t("test.button")
			end
		end
	end)
end

return TP
