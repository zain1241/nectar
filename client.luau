--!nonstrict
-- Nectar Client Loader — optimized

local env = (getgenv and getgenv()) or _G

local loaded = rawget(env, "__NECTAR_MODULES")
local data, farming, menu, convert, movement, utils, toys

if loaded and loaded.data and loaded.farming and loaded.menu and loaded.convert and loaded.movement and loaded.utils and loaded.toys then
	data, farming, menu, convert, movement, utils, toys = loaded.data, loaded.farming, loaded.menu, loaded.convert, loaded.movement, loaded.utils, loaded.toys
else
	local moduleRoot = script.Parent
	data = require(moduleRoot:WaitForChild("data"))
	farming = require(moduleRoot:WaitForChild("farming"))
	menu = require(moduleRoot:WaitForChild("menu"))
	convert = require(moduleRoot:WaitForChild("convert"))
	movement = require(moduleRoot:WaitForChild("movement"))
	utils = require(moduleRoot:WaitForChild("utils"))
	toys = require(moduleRoot:WaitForChild("toys"))
end

assert(type(data) == "table" and type(data.actives) == "table", "client: data not loaded")
assert(type(farming) == "table", "client: farming not loaded")
assert(type(menu) == "table" and type(menu.client_menu) == "function", "client: menu.client_menu not loaded")
assert(type(convert) == "table", "client: convert not loaded")
assert(type(movement) == "table", "client: movement not loaded")
assert(type(utils) == "table", "client: utils not loaded")
assert(type(toys) == "table", "client: toys not loaded")
if type(convert.setFarmingModule) == "function" then
	convert.setFarmingModule(farming)
else
	convert.farming = farming
end

-- Cached services
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")
local LocalPlayer = Players.LocalPlayer

-- Cached functions
local jsonEncode = HttpService.JSONEncode
local jsonDecode = HttpService.JSONDecode
local writefile = writefile
local readfile = readfile
local isfile = isfile
local random = math.random
local task_wait = task.wait
local task_spawn = task.spawn
local pcall = pcall

local CONFIG_FILE = "Nectar_config.json"

local actives = data.actives

local function saveConfig()
	if type(writefile) ~= "function" then return end

	local saveActives = {}
	for key, value in pairs(actives) do
		if key ~= "script_name" and key ~= "position_script" then
			saveActives[key] = value
		end
	end

	local ok, encoded = pcall(jsonEncode, HttpService, { actives = saveActives })
	if not ok then
		warn("failed to encode config:", encoded)
		return
	end

	local written, writeError = pcall(writefile, CONFIG_FILE, encoded)
	if not written then
		warn("failed to write config:", writeError)
	end
end

local function loadConfig()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
	local existsOk, exists = pcall(isfile, CONFIG_FILE)
	if not existsOk then
		warn("failed to check config file:", exists)
		return
	end
	if not exists then return end

	local ok, content = pcall(readfile, CONFIG_FILE)
	if not ok then
		warn("failed to read config:", content)
		return
	end
	if type(content) ~= "string" or content == "" then return end

	local ok2, decoded = pcall(jsonDecode, HttpService, content)
	if not ok2 or type(decoded) ~= "table" then
		warn("failed to decode config:", decoded)
		return
	end

	local saved = decoded.actives
	if type(saved) == "table" then
		for key, value in pairs(saved) do
			local default = actives[key]
			local isPriorityTable = (key == "token_priorities" or key == "drops_priorities")
				and type(value) == "table"
			local validType = default ~= nil and type(value) == type(default)
			local validNumber = type(value) ~= "number" or value == value
			if key ~= "script_name" and key ~= "position_script"
				and (validType or isPriorityTable) and validNumber then
				actives[key] = value
			end
		end
	end
end

loadConfig()
env.__NECTAR_SAVE = saveConfig

local mod = {
	data = data,
	farming = farming,
	menu = menu,
	convert = convert,
	movement = movement,
	utils = utils,
	toys = toys,
	save = saveConfig,
}

local WALKSPEED_KEY = "walkspeed"

local function characterAdded(character)
	local humanoid = character:WaitForChild("Humanoid")
	if not character:WaitForChild("HumanoidRootPart") then return end
	local speed = tonumber(actives[WALKSPEED_KEY])
	if speed then
		humanoid.WalkSpeed = math.clamp(speed, 1, 120)
	end
end

local ok, err = xpcall(menu.client_menu, debug.traceback)
if not ok then
	warn("er create menu:\n" .. tostring(err))
end

local playerCharacter = LocalPlayer.Character
if playerCharacter then
	task_spawn(characterAdded, playerCharacter)
end

local workerId = (tonumber(env.__NECTAR_CLIENT_WORKER_ID) or 0) + 1
env.__NECTAR_CLIENT_WORKER_ID = workerId

local previousCharacterConnection = env.__NECTAR_CHARACTER_ADDED_CONN
if previousCharacterConnection then
	pcall(function() previousCharacterConnection:Disconnect() end)
end
env.__NECTAR_CHARACTER_ADDED_CONN = LocalPlayer.CharacterAdded:Connect(characterAdded)

local prevConn = env.__NECTAR_ANTI_AFK_CONN
if prevConn then
	pcall(function() prevConn:Disconnect() end)
	env.__NECTAR_ANTI_AFK_CONN = nil
end

local ANTI_AFK_KEY = "anti_afk"
local JIGGLE_KEYS = { Enum.KeyCode.LeftShift, Enum.KeyCode.LeftControl, Enum.KeyCode.Tab }
local JIGGLE_N = #JIGGLE_KEYS
local LEFT_SHIFT = Enum.KeyCode.LeftShift
local emptyVec = Vector2.new()

local function jiggle()
	local dx = random(-3, 3)
	local dy = random(-3, 3)
	VirtualUser:SendMouseMoveEvent(dx, dy, true, game)
	task_wait(0.05)
	VirtualUser:SendMouseMoveEvent(-dx, -dy, true, game)
	task_wait(0.05)

	local key = JIGGLE_KEYS[random(JIGGLE_N)]
	VirtualUser:SendKeyEvent(true, key, false, game)
	task_wait(0.05)
	VirtualUser:SendKeyEvent(false, key, false, game)
end

env.__NECTAR_ANTI_AFK_CONN = LocalPlayer.Idled:Connect(function()
	if actives[ANTI_AFK_KEY] ~= true then return end

	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(emptyVec)
	end)
	task_wait(0.1)

	pcall(function()
		VirtualUser:SendMouseMoveEvent(random(-5, 5), random(-5, 5), true, game)
	end)
	task_wait(0.1)

	pcall(function()
		VirtualUser:SendKeyEvent(true, LEFT_SHIFT, false, game)
		task_wait(0.05)
		VirtualUser:SendKeyEvent(false, LEFT_SHIFT, false, game)
	end)
end)

task_spawn(function()
	while LocalPlayer.Parent and env.__NECTAR_CLIENT_WORKER_ID == workerId do
		task_wait(45)
		if LocalPlayer.Parent and env.__NECTAR_CLIENT_WORKER_ID == workerId
			and actives[ANTI_AFK_KEY] == true then
			pcall(jiggle)
		end
	end
end)

if type(writefile) == "function" then
	task_spawn(function()
		while LocalPlayer.Parent and env.__NECTAR_CLIENT_WORKER_ID == workerId do
			task_wait(10)
			if env.__NECTAR_CLIENT_WORKER_ID ~= workerId then
				break
			end
			saveConfig()
		end
	end)
end

return mod
