--!nonstrict
local env = (getgenv and getgenv()) or _G
local loaded = rawget(env, "__NECTAR_MODULES")

local data
if loaded and loaded.data then
	data = loaded.data
else
	data = require(script.Parent:WaitForChild("data"))
end

local mod = { data = data }
local actives = data.actives

local find = {
	players = game:GetService("Players");
	player = game:GetService("Players").LocalPlayer;
	prerender = game:GetService("RunService").PreRender;
	contextactionservice = game:GetService("ContextActionService");
}

local movement = {}
local savedCollide = {}
local move, noCollision
local moveState
local noclipEnabled = false

function movement.conAF(...)
	local a = {...}
	local interval = 1 / a[2]
	local accumulated = 0

	return a[1]:Connect(function(delta)
		accumulated += delta
		if accumulated < interval then
			return
		end
		local elapsed = accumulated
		accumulated %= interval

		a[3](elapsed)
	end)
end

function movement.jump(...)
	local a = {...}
	local character = find.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false
	end

	if a[1] then
		humanoid.Jump = true
		humanoid:ChangeState(Enum.HumanoidStateType.None)
		task.wait(.01)
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		--print(1)
	else
		humanoid.Jump = false
		humanoid:ChangeState(Enum.HumanoidStateType.None)
		--print(2)
	end
end

function movement.control(...)
	local a = {...}
	local character = find.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local function block(...)
		return Enum.ContextActionResult.Sink
	end

	if a[1] == true then
		find.contextactionservice:BindActionAtPriority("NectarMovementControl", block, false, Enum.ContextActionPriority.High.Value + 1, Enum.PlayerActions.CharacterForward,
			Enum.PlayerActions.CharacterBackward, Enum.PlayerActions.CharacterLeft, Enum.PlayerActions.CharacterRight, Enum.PlayerActions.CharacterJump)
		if humanoid then
			humanoid.Jump = false; humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		end
	else
		find.contextactionservice:UnbindAction("NectarMovementControl")
		if humanoid then
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		end
	end
end

function movement.noClip(...)
	local enabled = (...) == true

	noclipEnabled = enabled

	if noCollision then
		noCollision:Disconnect()
		noCollision = nil
	end

	local function update()
		local character = find.player.Character
		if not character then
			return
		end

		for _, part in ipairs(character:GetDescendants()) do
			if not part:IsA("BasePart") then
				continue
			end

			if part:FindFirstAncestorOfClass("Accessory")
				or part:FindFirstAncestorOfClass("Tool") then
				continue
			end

			if enabled then
				if savedCollide[part] == nil then
					savedCollide[part] = part.CanCollide
				end
				part.CanCollide = false
			else
				local orig = savedCollide[part]
				if orig ~= nil then
					part.CanCollide = orig
				end
			end
		end
	end

	update()

	if enabled then
		noCollision = find.prerender:Connect(update)
	else
		table.clear(savedCollide)
	end
end

function movement.getHive(...)
	local character = find.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local honeycombs = workspace:FindFirstChild("Honeycombs")
	
	if not humanoid or not honeycombs then
		return nil
	end
	
	for _, hive in ipairs(honeycombs:GetChildren()) do
		local owner = hive:FindFirstChild("Owner")
		if owner then
			local value = owner.Value
			if value == find.player.Name or value == find.player then
				local spawnPos = hive:FindFirstChild("SpawnPos")
				if spawnPos then
					if spawnPos:IsA("BasePart") then
						return spawnPos.Position
					elseif spawnPos:IsA("CFrameValue") then
						return spawnPos.Value.Position
					elseif spawnPos:IsA("Attachment") then
						return spawnPos.WorldPosition
					elseif spawnPos:IsA("Vector3Value") then
						return spawnPos.Value
					end
				end
			end
		end
	end
	
	return nil
end

function movement.findActivateButton()
	local pg = find.player.PlayerGui
	local sg = pg:FindFirstChild("ScreenGui")
	if sg then
		local b = sg:FindFirstChild("ActivateButton")
		if b then
			return b
		end
	end
	for _, gui in ipairs(pg:GetChildren()) do
		if gui:IsA("ScreenGui") or gui:IsA("Folder") then
			local b = gui:FindFirstChild("ActivateButton", true)
			if b then
				return b
			end
		end
	end
	return nil
end

local function finishMove(success, callback)
	if move then
		move:Disconnect()
		move = nil
	end

	local state = moveState
	moveState = nil
	movement.noClip(false)
	actives["move"] = false

	if state and state.humanoid and state.humanoid.Parent then
		for _, stateInfo in ipairs(state.enabledStates) do
			state.humanoid:SetStateEnabled(stateInfo.state, stateInfo.enabled)
		end
		state.humanoid.PlatformStand = state.platformStand
		if state.humanoid.Health > 0 then
			state.humanoid:ChangeState(success and Enum.HumanoidStateType.Running or Enum.HumanoidStateType.GettingUp)
		end
	end

	if success and callback then
		task.spawn(callback)
	end
end

function movement.stop()
	finishMove(false)
end

function movement.move(...)
	local a = {...}

	local function placeField(field)
		local cfr; local siz
		if not field then
			return nil
		end
		
		if typeof(field) == "string" then
			local zones = workspace:FindFirstChild("FlowerZones")
			field = zones and zones:FindFirstChild(field)
		end
		
		if not field then
			return nil
		end
		
		if field:IsA("BasePart") then
			cfr, siz = field.CFrame, field.Size
		elseif field:IsA("Model") then
			cfr, siz = field:GetBoundingBox()
		else
			warn("field is not BasePart/Model")
			return
		end
		
		local h = .4; local marginX = math.min(6, siz.X * .15)
		local x = siz.X / 2 - marginX; local spotX = 0
		
		local position = string.lower(mod.data.actives["position_field"] or "center")
		if position == "left" then 
			spotX = -x * 0.6
		elseif position == "right" then
			spotX = x * 0.6
		end
		
		local l = Vector3.new(spotX, siz.Y / 2 + h + 2, 0)
		return cfr:PointToWorldSpace(l)
	end
	
	local function fly(target, speed, callback)
		if typeof(target) ~= "Vector3" then
			return false
		end

		movement.stop()
		local character = find.player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not humanoid or not root or humanoid.Health <= 0 then
			return false
		end

		local stateTypes = {
			Enum.HumanoidStateType.Landed,
			Enum.HumanoidStateType.Running,
			Enum.HumanoidStateType.RunningNoPhysics,
			Enum.HumanoidStateType.Climbing,
			Enum.HumanoidStateType.Swimming,
		}
		local enabledStates = {}
		for _, stateType in ipairs(stateTypes) do
			enabledStates[#enabledStates + 1] = {
				state = stateType,
				enabled = humanoid:GetStateEnabled(stateType),
			}
		end
		moveState = {
			humanoid = humanoid,
			platformStand = humanoid.PlatformStand,
			enabledStates = enabledStates,
		}

		local startRoot = root.CFrame.Rotation
		local flySpeed = math.clamp(tonumber(speed) or 40, 1, 120)
		if (root.Position - target).Magnitude <= 2 then
			finishMove(true, callback)
			return true
		end

		movement.noClip(true)
		humanoid.PlatformStand = true
		for _, stateType in ipairs(stateTypes) do
			humanoid:SetStateEnabled(stateType, false)
		end
		
		move = find.prerender:Connect(function(dt)
			if find.player.Character ~= character or not root.Parent or not humanoid.Parent or humanoid.Health <= 0 then
				finishMove(false)
				return
			end

			if humanoid:GetState() ~= Enum.HumanoidStateType.Freefall then
				humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			end
			
			local dir = target - root.Position
			local dist = dir.Magnitude
			if dist <= 2 then
				finishMove(true, callback)
				return
			elseif actives["auto_farm"] ~= true then
				finishMove(false)
				return
			end
			
			local step = math.min(flySpeed * dt, dist)
			local newPos = root.Position + dir.Unit * step
			root.CFrame = CFrame.new(newPos) * startRoot
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end)
		actives["move"] = true
		return true
	end
	
	if a[1] == "go_to_field" then
		local zones = workspace:FindFirstChild("FlowerZones")
		if not zones or actives["auto_farm"] ~= true then
			return false
		end
		local targetField = a[3]
		if typeof(targetField) == "string" then
			targetField = zones:FindFirstChild(targetField)
		end
		if not targetField or targetField.Parent ~= zones then
			return false
		end
		local position = placeField(targetField)
		return fly(position, a[2], a[4])
		
	elseif a[1] == "hive" then
		
		local target = a[3]
		if typeof(target) ~= "Vector3" then
			return false
		end
		
		local character = find.player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		
		if not humanoid or not root then
			return false
		end
		
		--humanoid:MoveTo(root.Position)
		--humanoid:Move(Vector3.zero, false)
		actives["move"] = true
		actives["convert"] = false
		
		local hivePos = movement.getHive()
		
		if not hivePos then
			if not actives["auto_hive"] then
				actives["move"] = false
				return false
			end
			
			if a[5] == nil then
				actives["move"] = false
				return false
			end
			
			local events = game:GetService("ReplicatedStorage"):FindFirstChild("Events")
			local claimHive = events and events:FindFirstChild("ClaimHive")
			
			if not claimHive then
				actives["move"] = false
				return false
			end
			
			local ok, err = pcall(function()
				claimHive:FireServer(a[5])
			end)
			
			if not ok then
				actives["move"] = false
				return false
			end
			
			local start = tick()
			while tick() - start < 3 do
				hivePos = movement.getHive()
				
				if hivePos then
					break
				end
				
				task.wait(.1)
			end
			
			if not hivePos then
				actives["move"] = false
				return false
			end
		end
		
		target = hivePos

		return fly(target, a[2], a[4])
		--
	elseif a[1] == "move" then
		local target = a[3]
		if typeof(target) ~= "Vector3" then
			return false
		end
		
		local character = find.player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		
		if not humanoid or not root then
			return false
		end
		
		return fly(target, a[2], a[4])
	end
	
	return false
	--
end

return movement
