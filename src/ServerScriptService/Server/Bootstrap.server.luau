--!strict
-- Single server entry point: loads every ModuleScript in Services/, orders by Deps, runs Init then Start.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logger = require(Shared.Util.Logger)
local Lifecycle = require(Shared.Util.Lifecycle)
local Test = require(Shared.Util.Test)
local Net = require(Shared.Net.Server)
local Config = require(Shared.Config)

local log = Logger.new("Boot")
log:info("TASK FORCE ECHO server booting")

local errors = Config.validateAll()
for _, e in errors do
	log:warn("config: %s", e)
end

if RunService:IsStudio() then
	local tests = ServerStorage:FindFirstChild("Tests")
	if tests then
		local passed, failed = Test.runAll(tests)
		log:info("unit tests: %d passed, %d failed", passed, failed)
	end
end

Net.init()

local modules: { [string]: any } = {}
for _, child in script.Parent.Services:GetChildren() do
	if child:IsA("ModuleScript") then
		local ok, mod = pcall(require, child)
		if ok then
			mod.Name = child.Name
			modules[child.Name] = mod
		else
			log:error("could not load service %s: %s", child.Name, tostring(mod))
		end
	end
end

local order, err = Lifecycle.run(modules, log)
if not order then
	log:error("boot failed: %s", tostring(err))
	return
end

game:BindToClose(function()
	Lifecycle.destroy(modules, order)
end)

log:info("boot complete: %d services, %d players", #order, #Players:GetPlayers())
