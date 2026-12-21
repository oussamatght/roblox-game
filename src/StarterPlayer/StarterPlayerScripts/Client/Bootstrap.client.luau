--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logger = require(Shared.Util.Logger)
local Lifecycle = require(Shared.Util.Lifecycle)
local Net = require(Shared.Net.Client)

local log = Logger.new("ClientBoot")
log:info("client booting")

local modules: { [string]: any } = {}
for _, child in script.Parent.Controllers:GetChildren() do
	if child:IsA("ModuleScript") then
		local ok, mod = pcall(require, child)
		if ok then
			mod.Name = child.Name
			modules[child.Name] = mod
		else
			log:error("could not load controller %s: %s", child.Name, tostring(mod))
		end
	end
end

local Registry = require(script.Parent.ControllerRegistry)
for name, mod in modules do
	Registry[name] = mod
end

local order, err = Lifecycle.run(modules, log)
if not order then
	log:error("client boot failed: %s", tostring(err))
	return
end
Net.fire("ClientReady")
log:info("client boot complete: %d controllers", #order)
