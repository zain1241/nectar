--!nonstrict
local env = (getgenv and getgenv()) or _G
local loaded = rawget(env, "__NECTAR_MODULES")

local data
if loaded and loaded.data then
	data = loaded.data
else
	data = require(script.Parent:WaitForChild("data"))
end

local find = {
	player = game:GetService("Players").LocalPlayer;
	replicatedstorage = game:GetService("ReplicatedStorage");
}

local actives = data.actives
local toys = {}

local INTERVAL = 3661

local timerStart = tick()

local function fire(name)
	local events = find.replicatedstorage:FindFirstChild("Events")
	local toy = events and events:FindFirstChild("ToyEvent")
	if not toy or not toy:IsA("RemoteEvent") then
		warn("ToyEvent RemoteEvent not found:", name)
		return false
	end

	local ok, err = pcall(toy.FireServer, toy, name)
	if not ok then
		warn("fireServer failed:", name, err)
		return false
	end
	return true
end

local function fireBoosters()
	local succeeded = false
	for _, name in ipairs({ "Field Booster", "Blue Field Booster", "Red Field Booster" }) do
		if fire(name) then
			succeeded = true
		end
	end
	return succeeded
end

task.spawn(function()
	while true do
		task.wait(1)

		local elapsed = tick() - timerStart
		if elapsed >= INTERVAL then
			local attempted = false

			if actives["wealth"] then
				attempted = true
				if fire("Wealth Clock") then
					print("wealth clock fired")
				end
			end

			if actives["boosters"] then
				fireBoosters()
				attempted = true
			end
			
			if attempted then
				timerStart = tick()
			end
		end
	end
end)

function toys.wealthClock(state)
	if state ~= nil then
		actives["wealth"] = state and true or false
	end
	return actives["wealth"]
end

function toys.boosters(state)
	if state ~= nil then
		actives["boosters"] = state and true or false
	end
	return actives["boosters"]
end

return toys
