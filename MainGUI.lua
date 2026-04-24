local Players = game:GetService("Players")
local player = Players.LocalPlayer
local playerGui = player.PlayerGui
local RunService = game:GetService("RunService")

local gameData = {
	money = 1000,
	level = 1,
	xp = 0,
	xpNeeded = 100,
	planes = {},
	pilots = 0,
	stewards = 0,
	pilotNames = {},
	stewardNames = {},
	flightRunning = false,
	flightTimer = 0,
	currentRouteIncome = nil,
	totalFlights = 0,
	nextMaintenanceAt = math.random(3,8),
	lastLoginDay = 0,
	achievements = {},
	dailyMissions = {},
	dailyMissionDate = 0,
	upgrades = {},
}

local dataLoaded = false

local MAX_PLANES_PER_LEVEL = function(lvl) return lvl end

local MAINTENANCE_TYPES = {
	{name="Engine Failure",  duration=900,  cost=400, icon="⚙️"},
	{name="Broken Window",   duration=1500, cost=600, icon="🪟"},
	{name="AC System Fault", duration=900,  cost=350, icon="❄️"},
	{name="Blocked Toilets", duration=600,  cost=150, icon="🚽"},
}

local PLANES = {
	{name="Boeing 737", price=500,  passengers=10, needPilots=2, needStewards=1, earnings=400,  icon="✈",  sellPrice=300},
	{name="Boeing 787", price=1000, passengers=15, needPilots=2, needStewards=2, earnings=800,  icon="🛩",  sellPrice=600},
	{name="Boeing 747", price=1500, passengers=20, needPilots=3, needStewards=4, earnings=1500, icon="🛫", sellPrice=900},
}

local ROUTES = {
	{from="Tel Aviv", to="London",   duration=60,  income=2000, icon="🇬🇧", minLevel=1},
	{from="Tel Aviv", to="New York", duration=90,  income=3500, icon="🇺🇸", minLevel=3},
	{from="Tel Aviv", to="Dubai",    duration=30,  income=1200, icon="🇦🇪", minLevel=1},
	{from="Tel Aviv", to="Paris",    duration=55,  income=1800, icon="🇫🇷", minLevel=2},
	{from="Tel Aviv", to="Tokyo",    duration=120, income=5000, icon="🇯🇵", minLevel=5},
}

local UPGRADES = {
	{id="income_boost",  name="Income Boost",   desc="+10% income per flight", price=2000, icon="💹", maxLevel=5},
	{id="faster_repair", name="Faster Repairs", desc="-20% repair time",        price=1500, icon="🔧", maxLevel=3},
	{id="xp_boost",      name="XP Boost",       desc="+50% XP per flight",      price=1800, icon="⭐", maxLevel=3},
}

local ACHIEVEMENTS = {
	{id="first_flight", name="First Flight",    desc="Complete your first flight", icon="🛫", reward=200,  check=function() return gameData.totalFlights >= 1 end},
	{id="flights_10",   name="Frequent Flyer",  desc="Complete 10 flights",        icon="✈",  reward=500,  check=function() return gameData.totalFlights >= 10 end},
	{id="flights_50",   name="Sky Captain",     desc="Complete 50 flights",        icon="👨‍✈️",reward=2000, check=function() return gameData.totalFlights >= 50 end},
	{id="rich",         name="Millionaire",     desc="Have $1,000,000",            icon="💰", reward=5000, check=function() return gameData.money >= 1000000 end},
	{id="fleet_3",      name="Small Fleet",     desc="Own 3 planes",               icon="🛩",  reward=1000, check=function() return #gameData.planes >= 3 end},
	{id="level_5",      name="Rising Star",     desc="Reach level 5",              icon="⭐", reward=1500, check=function() return gameData.level >= 5 end},
	{id="level_10",     name="Aviation Expert", desc="Reach level 10",             icon="🏆", reward=5000, check=function() return gameData.level >= 10 end},
	{id="staff_5",      name="Full Crew",       desc="Hire 5 staff members",       icon="🧳", reward=800,  check=function() return (gameData.pilots+gameData.stewards) >= 5 end},
}

local MISSION_POOL = {
	{id="fly3",    desc="Complete 3 flights",       target=3,   reward=600,  icon="✈"},
	{id="fly5",    desc="Complete 5 flights",       target=5,   reward=1000, icon="🛫"},
	{id="earn500", desc="Earn $500 in one flight",  target=500, reward=800,  icon="💰"},
	{id="fly10",   desc="Complete 10 flights",      target=10,  reward=2000, icon="🏆"},
}

local DAILY_BONUS = 500

local function formatMoney(n)
	local s = tostring(math.floor(n))
	local result = ""
	local len = #s
	for i = 1, len do
		result = result .. s:sub(i,i)
		local remaining = len - i
		if remaining > 0 and remaining % 3 == 0 then
			result = result .. ","
		end
	end
	return result
end

local function getUpgradeLevel(id)
	return gameData.upgrades[id] or 0
end

-- REMOTE EVENTS לשמירה
local remotes = game:GetService("ReplicatedStorage"):WaitForChild("AirlineRemotes", 10)
local saveRemote, loadRemote
if remotes then
	saveRemote = remotes:WaitForChild("SaveData", 5)
	loadRemote = remotes:WaitForChild("LoadData", 5)
end

local function saveData()
	if not saveRemote then return end
	local saveTable = {
		money = gameData.money,
		level = gameData.level,
		xp = gameData.xp,
		xpNeeded = gameData.xpNeeded,
		planes = gameData.planes,
		pilots = gameData.pilots,
		stewards = gameData.stewards,
		pilotNames = gameData.pilotNames,
		stewardNames = gameData.stewardNames,
		totalFlights = gameData.totalFlights,
		nextMaintenanceAt = gameData.nextMaintenanceAt,
		lastLoginDay = gameData.lastLoginDay,
		achievements = gameData.achievements,
		dailyMissions = gameData.dailyMissions,
		dailyMissionDate = gameData.dailyMissionDate,
		upgrades = gameData.upgrades,
	}
	saveRemote:FireServer(saveTable)
end

local function loadData()
	if not loadRemote then return end
	local data = loadRemote:InvokeServer()
	if data then
		for k,v in pairs(data) do
			gameData[k] = v
		end
	end
	dataLoaded = true
end

local ok, err = pcall(loadData)
if not ok then
	warn("Load failed: "..tostring(err))
	dataLoaded = true
end

local autoSaveTimer = 0

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AirlineFullGUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- BOTTOM BAR
local bottomBar = Instance.new("Frame")
bottomBar.Size = UDim2.new(0,340,0,68)
bottomBar.Position = UDim2.new(0.5,-170,1,-80)
bottomBar.BackgroundColor3 = Color3.fromRGB(238,244,255)
bottomBar.BorderSizePixel = 0
bottomBar.ZIndex = 10
bottomBar.Parent = screenGui
Instance.new("UICorner",bottomBar).CornerRadius = UDim.new(0,34)

local moneyCircle = Instance.new("Frame")
moneyCircle.Size = UDim2.new(0,52,0,52)
moneyCircle.Position = UDim2.new(0,8,0.5,-26)
moneyCircle.BackgroundColor3 = Color3.fromRGB(45,155,225)
moneyCircle.BorderSizePixel = 0
moneyCircle.ZIndex = 11
moneyCircle.Parent = bottomBar
Instance.new("UICorner",moneyCircle).CornerRadius = UDim.new(1,0)

local moneyIcon = Instance.new("TextLabel")
moneyIcon.Size = UDim2.new(1,0,1,0)
moneyIcon.BackgroundTransparency = 1
moneyIcon.Text = "$"
moneyIcon.TextColor3 = Color3.new(1,1,1)
moneyIcon.Font = Enum.Font.GothamBold
moneyIcon.TextSize = 24
moneyIcon.ZIndex = 12
moneyIcon.Parent = moneyCircle

local moneyLbl = Instance.new("TextLabel")
moneyLbl.Size = UDim2.new(0,160,1,0)
moneyLbl.Position = UDim2.new(0,66,0,0)
moneyLbl.BackgroundTransparency = 1
moneyLbl.Text = "$1,000"
moneyLbl.TextColor3 = Color3.fromRGB(25,25,25)
moneyLbl.Font = Enum.Font.GothamBold
moneyLbl.TextSize = 22
moneyLbl.TextXAlignment = Enum.TextXAlignment.Left
moneyLbl.ZIndex = 11
moneyLbl.Parent = bottomBar

local function makeRoundBtn(parent,icon,xPos,size)
	size = size or 52
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0,size,0,size)
	btn.Position = UDim2.new(0,xPos,0.5,-(size/2))
	btn.BackgroundColor3 = Color3.fromRGB(45,155,225)
	btn.BorderSizePixel = 0
	btn.Text = icon
	btn.TextColor3 = Color3.new(1,1,1)
	btn.TextScaled = true
	btn.Font = Enum.Font.GothamBold
	btn.ZIndex = 11
	btn.Parent = parent
	Instance.new("UICorner",btn).CornerRadius = UDim.new(1,0)
	return btn
end

local trophyBtn = makeRoundBtn(bottomBar,"🏆",230)
local planeBtn  = makeRoundBtn(bottomBar,"✈️",286)

-- SIDEBAR
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0,62,0,380)
sidebar.Position = UDim2.new(0,10,0.5,-190)
sidebar.BackgroundColor3 = Color3.fromRGB(45,155,225)
sidebar.BorderSizePixel = 0
sidebar.ZIndex = 10
sidebar.Parent = screenGui
Instance.new("UICorner",sidebar).CornerRadius = UDim.new(0,31)

local sideIcons = {"❓","⚙️","🛫","🎁","🧳","🗺️"}
local sideBtns = {}
for i,icon in ipairs(sideIcons) do
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0,52,0,52)
	btn.Position = UDim2.new(0.5,-26,0,8+(i-1)*58)
	btn.BackgroundColor3 = Color3.fromRGB(45,155,225)
	btn.BorderSizePixel = 0
	btn.Text = icon
	btn.TextColor3 = Color3.new(1,1,1)
	btn.TextScaled = true
	btn.Font = Enum.Font.GothamBold
	btn.ZIndex = 11
	btn.Parent = sidebar
	Instance.new("UICorner",btn).CornerRadius = UDim.new(1,0)
	sideBtns[i] = btn
end

-- TOP INFO
local topInfo = Instance.new("Frame")
topInfo.Size = UDim2.new(0,260,0,70)
topInfo.Position = UDim2.new(0,84,0,10)
topInfo.BackgroundColor3 = Color3.fromRGB(45,155,225)
topInfo.BorderSizePixel = 0
topInfo.ZIndex = 10
topInfo.Parent = screenGui
Instance.new("UICorner",topInfo).CornerRadius = UDim.new(0,16)

local levelLbl = Instance.new("TextLabel")
levelLbl.Size = UDim2.new(1,0,0,24)
levelLbl.Position = UDim2.new(0,0,0,6)
levelLbl.BackgroundTransparency = 1
levelLbl.Text = "⭐ Level 1"
levelLbl.TextColor3 = Color3.new(1,1,1)
levelLbl.Font = Enum.Font.GothamBold
levelLbl.TextSize = 15
levelLbl.ZIndex = 11
levelLbl.Parent = topInfo

local xpLbl = Instance.new("TextLabel")
xpLbl.Size = UDim2.new(1,-20,0,14)
xpLbl.Position = UDim2.new(0,10,0,30)
xpLbl.BackgroundTransparency = 1
xpLbl.Text = "XP: 0 / 100"
xpLbl.TextColor3 = Color3.fromRGB(200,235,255)
xpLbl.Font = Enum.Font.Gotham
xpLbl.TextSize = 12
xpLbl.TextXAlignment = Enum.TextXAlignment.Left
xpLbl.ZIndex = 11
xpLbl.Parent = topInfo

local xpBarBg = Instance.new("Frame")
xpBarBg.Size = UDim2.new(1,-20,0,8)
xpBarBg.Position = UDim2.new(0,10,0,48)
xpBarBg.BackgroundColor3 = Color3.fromRGB(20,80,160)
xpBarBg.BorderSizePixel = 0
xpBarBg.ZIndex = 11
xpBarBg.Parent = topInfo
Instance.new("UICorner",xpBarBg).CornerRadius = UDim.new(0,4)

local xpBarFill = Instance.new("Frame")
xpBarFill.Size = UDim2.new(0,0,1,0)
xpBarFill.BackgroundColor3 = Color3.fromRGB(255,220,50)
xpBarFill.BorderSizePixel = 0
xpBarFill.ZIndex = 12
xpBarFill.Parent = xpBarBg
Instance.new("UICorner",xpBarFill).CornerRadius = UDim.new(0,4)

-- LOG BOX
local logBox = Instance.new("Frame")
logBox.Size = UDim2.new(0,240,0,100)
logBox.Position = UDim2.new(0,84,0,90)
logBox.BackgroundColor3 = Color3.fromRGB(238,244,255)
logBox.BorderSizePixel = 0
logBox.ZIndex = 10
logBox.Parent = screenGui
Instance.new("UICorner",logBox).CornerRadius = UDim.new(0,14)

local logLbl = Instance.new("TextLabel")
logLbl.Size = UDim2.new(1,-10,1,-10)
logLbl.Position = UDim2.new(0,6,0,6)
logLbl.BackgroundTransparency = 1
logLbl.Text = "Welcome!\nBuy a plane to get started."
logLbl.TextColor3 = Color3.fromRGB(60,80,130)
logLbl.Font = Enum.Font.Gotham
logLbl.TextSize = 12
logLbl.TextWrapped = true
logLbl.TextYAlignment = Enum.TextYAlignment.Top
logLbl.TextXAlignment = Enum.TextXAlignment.Left
logLbl.ZIndex = 11
logLbl.Parent = logBox

local logLines = {"Welcome!","Buy a plane to get started."}
local function addLog(msg)
	table.insert(logLines,msg)
	if #logLines > 5 then table.remove(logLines,1) end
	logLbl.Text = table.concat(logLines,"\n")
end

-- MONEY POP-UP
local function showMoneyPop(amount)
	local pop = Instance.new("TextLabel")
	pop.Size = UDim2.new(0,130,0,30)
	pop.Position = UDim2.new(0.5,-65,0.6,0)
	pop.BackgroundTransparency = 1
	pop.Text = "+$"..formatMoney(amount)
	pop.TextColor3 = Color3.fromRGB(80,220,80)
	pop.Font = Enum.Font.GothamBold
	pop.TextSize = 22
	pop.ZIndex = 60
	pop.Parent = screenGui
	local start = tick()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local e = tick()-start
		if e > 1.2 then pop:Destroy() conn:Disconnect() return end
		pop.Position = UDim2.new(0.5,-65,0.6-e*0.15,0)
		pop.TextTransparency = math.clamp(e-0.5,0,1)
	end)
end

-- ACHIEVEMENT POPUP
local function showAchievementPop(ach)
	local pop = Instance.new("Frame")
	pop.Size = UDim2.new(0,300,0,70)
	pop.Position = UDim2.new(0.5,-150,0,80)
	pop.BackgroundColor3 = Color3.fromRGB(30,30,50)
	pop.BorderSizePixel = 0
	pop.ZIndex = 60
	pop.Parent = screenGui
	Instance.new("UICorner",pop).CornerRadius = UDim.new(0,14)

	local ico = Instance.new("TextLabel")
	ico.Size = UDim2.new(0,50,1,0)
	ico.BackgroundTransparency = 1
	ico.Text = ach.icon
	ico.TextScaled = true
	ico.ZIndex = 61
	ico.Parent = pop

	local t1 = Instance.new("TextLabel")
	t1.Size = UDim2.new(0,220,0,28)
	t1.Position = UDim2.new(0,56,0,8)
	t1.BackgroundTransparency = 1
	t1.Text = "🏆 Achievement Unlocked!"
	t1.TextColor3 = Color3.fromRGB(255,220,50)
	t1.Font = Enum.Font.GothamBold
	t1.TextSize = 13
	t1.TextXAlignment = Enum.TextXAlignment.Left
	t1.ZIndex = 61
	t1.Parent = pop

	local t2 = Instance.new("TextLabel")
	t2.Size = UDim2.new(0,220,0,22)
	t2.Position = UDim2.new(0,56,0,36)
	t2.BackgroundTransparency = 1
	t2.Text = ach.name.." • +$"..formatMoney(ach.reward)
	t2.TextColor3 = Color3.new(1,1,1)
	t2.Font = Enum.Font.Gotham
	t2.TextSize = 13
	t2.TextXAlignment = Enum.TextXAlignment.Left
	t2.ZIndex = 61
	t2.Parent = pop

	task.delay(3,function() if pop and pop.Parent then pop:Destroy() end end)
end

local function updateDisplay()
	moneyLbl.Text = "$"..formatMoney(gameData.money)
	local maxPlanes = MAX_PLANES_PER_LEVEL(gameData.level)
	levelLbl.Text = "⭐ Level "..gameData.level.."  |  Planes: "..#gameData.planes.."/"..maxPlanes
	xpLbl.Text = "XP: "..gameData.xp.." / "..gameData.xpNeeded
	local pct = math.min(1, gameData.xp / gameData.xpNeeded)
	xpBarFill.Size = UDim2.new(pct,0,1,0)
end

local function checkAchievements()
	for _,ach in ipairs(ACHIEVEMENTS) do
		if not gameData.achievements[ach.id] and ach.check() then
			gameData.achievements[ach.id] = true
			gameData.money = gameData.money + ach.reward
			showAchievementPop(ach)
			showMoneyPop(ach.reward)
			addLog("Achievement: "..ach.name.."!")
			updateDisplay()
		end
	end
end

-- MAKE PANEL
local function makePanel(title,w,h)
	local panel = Instance.new("Frame")
	panel.Size = UDim2.new(0,w,0,h)
	panel.Position = UDim2.new(0.5,-w/2,0.5,-h/2)
	panel.BackgroundColor3 = Color3.fromRGB(238,244,255)
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.ZIndex = 20
	panel.Parent = screenGui
	Instance.new("UICorner",panel).CornerRadius = UDim.new(0,16)

	local top = Instance.new("Frame")
	top.Size = UDim2.new(1,0,0,50)
	top.BackgroundColor3 = Color3.fromRGB(45,155,225)
	top.BorderSizePixel = 0
	top.ZIndex = 21
	top.Parent = panel
	Instance.new("UICorner",top).CornerRadius = UDim.new(0,16)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1,-60,1,0)
	titleLbl.Position = UDim2.new(0,14,0,0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = title
	titleLbl.TextColor3 = Color3.new(1,1,1)
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 18
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.ZIndex = 22
	titleLbl.Parent = top

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0,36,0,36)
	closeBtn.Position = UDim2.new(1,-44,0.5,-18)
	closeBtn.BackgroundColor3 = Color3.fromRGB(220,60,60)
	closeBtn.BorderSizePixel = 0
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.new(1,1,1)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 16
	closeBtn.ZIndex = 23
	closeBtn.Parent = top
	Instance.new("UICorner",closeBtn).CornerRadius = UDim.new(1,0)
	closeBtn.MouseButton1Click:Connect(function() panel.Visible = false end)
	return panel
end

-- DAILY BONUS PANEL
local dailyPanel = Instance.new("Frame")
dailyPanel.Size = UDim2.new(0,300,0,220)
dailyPanel.Position = UDim2.new(0.5,-150,0.5,-110)
dailyPanel.BackgroundColor3 = Color3.fromRGB(238,244,255)
dailyPanel.BorderSizePixel = 0
dailyPanel.Visible = false
dailyPanel.ZIndex = 50
dailyPanel.Parent = screenGui
Instance.new("UICorner",dailyPanel).CornerRadius = UDim.new(0,16)

local dailyTop = Instance.new("Frame")
dailyTop.Size = UDim2.new(1,0,0,50)
dailyTop.BackgroundColor3 = Color3.fromRGB(220,160,0)
dailyTop.BorderSizePixel = 0
dailyTop.ZIndex = 51
dailyTop.Parent = dailyPanel
Instance.new("UICorner",dailyTop).CornerRadius = UDim.new(0,16)

local dailyTitle = Instance.new("TextLabel")
dailyTitle.Size = UDim2.new(1,0,1,0)
dailyTitle.BackgroundTransparency = 1
dailyTitle.Text = "🎁  Daily Bonus!"
dailyTitle.TextColor3 = Color3.fromRGB(60,40,0)
dailyTitle.Font = Enum.Font.GothamBold
dailyTitle.TextSize = 20
dailyTitle.ZIndex = 52
dailyTitle.Parent = dailyTop

local dailyIcon = Instance.new("TextLabel")
dailyIcon.Size = UDim2.new(1,0,0,60)
dailyIcon.Position = UDim2.new(0,0,0,56)
dailyIcon.BackgroundTransparency = 1
dailyIcon.Text = "💰"
dailyIcon.TextScaled = true
dailyIcon.ZIndex = 51
dailyIcon.Parent = dailyPanel

local dailyMsg = Instance.new("TextLabel")
dailyMsg.Size = UDim2.new(1,-20,0,40)
dailyMsg.Position = UDim2.new(0,10,0,118)
dailyMsg.BackgroundTransparency = 1
dailyMsg.Text = "You received $"..formatMoney(DAILY_BONUS).." daily bonus!\nCome back tomorrow for more."
dailyMsg.TextColor3 = Color3.fromRGB(40,60,120)
dailyMsg.Font = Enum.Font.GothamBold
dailyMsg.TextSize = 14
dailyMsg.TextWrapped = true
dailyMsg.ZIndex = 51
dailyMsg.Parent = dailyPanel

local dailyClaimBtn = Instance.new("TextButton")
dailyClaimBtn.Size = UDim2.new(1,-20,0,40)
dailyClaimBtn.Position = UDim2.new(0,10,1,-50)
dailyClaimBtn.BackgroundColor3 = Color3.fromRGB(220,160,0)
dailyClaimBtn.BorderSizePixel = 0
dailyClaimBtn.Text = "✅  Collect $"..formatMoney(DAILY_BONUS)
dailyClaimBtn.TextColor3 = Color3.fromRGB(60,40,0)
dailyClaimBtn.Font = Enum.Font.GothamBold
dailyClaimBtn.TextSize = 16
dailyClaimBtn.ZIndex = 51
dailyClaimBtn.Parent = dailyPanel
Instance.new("UICorner",dailyClaimBtn).CornerRadius = UDim.new(0,10)

dailyClaimBtn.MouseButton1Click:Connect(function()
	gameData.money = gameData.money + DAILY_BONUS
	showMoneyPop(DAILY_BONUS)
	addLog("🎁 Daily bonus! +$"..formatMoney(DAILY_BONUS))
	updateDisplay()
	dailyPanel.Visible = false
	saveData()
end)

local function checkDailyBonus()
	local today = math.floor(os.time() / 86400)
	if today > (gameData.lastLoginDay or 0) then
		gameData.lastLoginDay = today
		task.delay(1.5, function()
			dailyPanel.Visible = true
		end)
	end
end

local function generateDailyMissions()
	local today = math.floor(os.time() / 86400)
	if gameData.dailyMissionDate == today then return end
	gameData.dailyMissionDate = today
	gameData.dailyMissions = {}
	local pool = {}
	for _,m in ipairs(MISSION_POOL) do table.insert(pool,m) end
	for i=1,math.min(3,#pool) do
		local idx = math.random(1,#pool)
		local m = pool[idx]
		table.insert(gameData.dailyMissions,{
			id=m.id,desc=m.desc,target=m.target,
			reward=m.reward,icon=m.icon,progress=0,done=false
		})
		table.remove(pool,idx)
	end
end

-- FLIGHT LOG PANEL
local flightLogPanel = makePanel("Flight Board",340,420)

local flightLogContent = Instance.new("ScrollingFrame")
flightLogContent.Size = UDim2.new(1,-20,1,-60)
flightLogContent.Position = UDim2.new(0,10,0,58)
flightLogContent.BackgroundTransparency = 1
flightLogContent.BorderSizePixel = 0
flightLogContent.ScrollBarThickness = 4
flightLogContent.ZIndex = 21
flightLogContent.Parent = flightLogPanel

local flightLogLayout = Instance.new("UIListLayout")
flightLogLayout.SortOrder = Enum.SortOrder.LayoutOrder
flightLogLayout.Padding = UDim.new(0,6)
flightLogLayout.Parent = flightLogContent

local noFlightsLbl = Instance.new("TextLabel")
noFlightsLbl.Size = UDim2.new(1,0,0,40)
noFlightsLbl.BackgroundTransparency = 1
noFlightsLbl.Text = "No flights yet. Send a flight to see it here!"
noFlightsLbl.TextColor3 = Color3.fromRGB(150,170,210)
noFlightsLbl.Font = Enum.Font.Gotham
noFlightsLbl.TextSize = 13
noFlightsLbl.TextWrapped = true
noFlightsLbl.ZIndex = 22
noFlightsLbl.Name = "NoFlights"
noFlightsLbl.Parent = flightLogContent

local flightLog = {}
local gameStartTime = tick()
local currentFlightEntry = nil

local function fmtTime(secs)
	local m = math.floor(secs/60)%60
	local s = math.floor(secs)%60
	return string.format("%02d:%02d",m,s)
end

local function updateNoFlightsLabel()
	local hasActive = false
	for _,e in ipairs(flightLog) do
		if e.card and e.card.Parent then hasActive=true break end
	end
	local nf = flightLogContent:FindFirstChild("NoFlights")
	if nf then nf.Visible = not hasActive end
end

local function addFlightToBoard(planeName,destination,duration,passengers,routeFrom)
	local nf = flightLogContent:FindFirstChild("NoFlights")
	if nf then nf.Visible = false end
	local elapsed = tick()-gameStartTime
	local routeText = (routeFrom or "Tel Aviv").." → "..destination

	local card = Instance.new("Frame")
	card.Size = UDim2.new(1,0,0,118)
	card.BackgroundColor3 = Color3.new(1,1,1)
	card.BorderSizePixel = 0
	card.LayoutOrder = #flightLog+1
	card.ZIndex = 22
	card.Parent = flightLogContent
	Instance.new("UICorner",card).CornerRadius = UDim.new(0,10)

	local statusBar = Instance.new("Frame")
	statusBar.Size = UDim2.new(1,0,0,5)
	statusBar.BackgroundColor3 = Color3.fromRGB(45,155,225)
	statusBar.BorderSizePixel = 0
	statusBar.ZIndex = 23
	statusBar.Parent = card
	Instance.new("UICorner",statusBar).CornerRadius = UDim.new(0,3)

	local flightLbl = Instance.new("TextLabel")
	flightLbl.Size = UDim2.new(0,200,0,20)
	flightLbl.Position = UDim2.new(0,10,0,10)
	flightLbl.BackgroundTransparency = 1
	flightLbl.Text = "✈  "..planeName
	flightLbl.TextColor3 = Color3.fromRGB(20,20,20)
	flightLbl.Font = Enum.Font.GothamBold
	flightLbl.TextSize = 13
	flightLbl.TextXAlignment = Enum.TextXAlignment.Left
	flightLbl.ZIndex = 23
	flightLbl.Parent = card

	local routeLbl = Instance.new("TextLabel")
	routeLbl.Size = UDim2.new(1,-20,0,18)
	routeLbl.Position = UDim2.new(0,10,0,30)
	routeLbl.BackgroundTransparency = 1
	routeLbl.Text = "🗺  "..routeText
	routeLbl.TextColor3 = Color3.fromRGB(45,155,225)
	routeLbl.Font = Enum.Font.GothamBold
	routeLbl.TextSize = 12
	routeLbl.TextXAlignment = Enum.TextXAlignment.Left
	routeLbl.ZIndex = 23
	routeLbl.Parent = card

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Size = UDim2.new(0,80,0,20)
	statusLbl.Position = UDim2.new(1,-88,0,12)
	statusLbl.BackgroundColor3 = Color3.fromRGB(45,155,225)
	statusLbl.BorderSizePixel = 0
	statusLbl.Text = "IN FLIGHT"
	statusLbl.TextColor3 = Color3.new(1,1,1)
	statusLbl.Font = Enum.Font.GothamBold
	statusLbl.TextSize = 10
	statusLbl.ZIndex = 23
	statusLbl.Name = "StatusLbl"
	statusLbl.Parent = card
	Instance.new("UICorner",statusLbl).CornerRadius = UDim.new(0,5)

	local deptLbl = Instance.new("TextLabel")
	deptLbl.Size = UDim2.new(0.5,0,0,18)
	deptLbl.Position = UDim2.new(0,10,0,52)
	deptLbl.BackgroundTransparency = 1
	deptLbl.Text = "🛫 Dep: "..fmtTime(elapsed)
	deptLbl.TextColor3 = Color3.fromRGB(80,100,160)
	deptLbl.Font = Enum.Font.Gotham
	deptLbl.TextSize = 12
	deptLbl.TextXAlignment = Enum.TextXAlignment.Left
	deptLbl.ZIndex = 23
	deptLbl.Parent = card

	local arrLbl = Instance.new("TextLabel")
	arrLbl.Size = UDim2.new(0.5,0,0,18)
	arrLbl.Position = UDim2.new(0.5,0,0,52)
	arrLbl.BackgroundTransparency = 1
	arrLbl.Text = "🛬 Arr: "..fmtTime(elapsed+duration)
	arrLbl.TextColor3 = Color3.fromRGB(80,100,160)
	arrLbl.Font = Enum.Font.Gotham
	arrLbl.TextSize = 12
	arrLbl.TextXAlignment = Enum.TextXAlignment.Left
	arrLbl.ZIndex = 23
	arrLbl.Parent = card

	local durLbl = Instance.new("TextLabel")
	durLbl.Size = UDim2.new(0.5,0,0,18)
	durLbl.Position = UDim2.new(0,10,0,72)
	durLbl.BackgroundTransparency = 1
	durLbl.Text = "⏱ "..duration.."s"
	durLbl.TextColor3 = Color3.fromRGB(100,130,180)
	durLbl.Font = Enum.Font.Gotham
	durLbl.TextSize = 12
	durLbl.TextXAlignment = Enum.TextXAlignment.Left
	durLbl.ZIndex = 23
	durLbl.Parent = card

	local pasLbl = Instance.new("TextLabel")
	pasLbl.Size = UDim2.new(0.5,0,0,18)
	pasLbl.Position = UDim2.new(0.5,0,0,72)
	pasLbl.BackgroundTransparency = 1
	pasLbl.Text = "👥 "..passengers.." pax"
	pasLbl.TextColor3 = Color3.fromRGB(100,130,180)
	pasLbl.Font = Enum.Font.Gotham
	pasLbl.TextSize = 12
	pasLbl.TextXAlignment = Enum.TextXAlignment.Left
	pasLbl.ZIndex = 23
	pasLbl.Parent = card

	local progBg = Instance.new("Frame")
	progBg.Size = UDim2.new(1,-20,0,6)
	progBg.Position = UDim2.new(0,10,0,96)
	progBg.BackgroundColor3 = Color3.fromRGB(210,225,248)
	progBg.BorderSizePixel = 0
	progBg.ZIndex = 23
	progBg.Parent = card
	Instance.new("UICorner",progBg).CornerRadius = UDim.new(0,3)

	local progFill = Instance.new("Frame")
	progFill.Size = UDim2.new(0,0,1,0)
	progFill.BackgroundColor3 = Color3.fromRGB(45,155,225)
	progFill.BorderSizePixel = 0
	progFill.ZIndex = 24
	progFill.Name = "ProgFill"
	progFill.Parent = progBg
	Instance.new("UICorner",progFill).CornerRadius = UDim.new(0,3)

	local entry = {
		card=card,statusLbl=statusLbl,statusBar=statusBar,
		progFill=progFill,startTime=tick(),duration=duration,landed=false,
	}
	table.insert(flightLog,entry)
	flightLogContent.CanvasSize = UDim2.new(0,0,0,#flightLog*124)
	return entry
end

-- MAINTENANCE PANEL
local maintPanel = makePanel("Maintenance Required",320,300)
maintPanel.ZIndex = 30

local maintDesc = Instance.new("TextLabel")
maintDesc.Size = UDim2.new(1,-20,0,60)
maintDesc.Position = UDim2.new(0,10,0,60)
maintDesc.BackgroundTransparency = 1
maintDesc.Text = ""
maintDesc.TextColor3 = Color3.fromRGB(40,60,120)
maintDesc.Font = Enum.Font.GothamBold
maintDesc.TextSize = 16
maintDesc.TextWrapped = true
maintDesc.ZIndex = 31
maintDesc.Parent = maintPanel

local maintInfo = Instance.new("TextLabel")
maintInfo.Size = UDim2.new(1,-20,0,40)
maintInfo.Position = UDim2.new(0,10,0,124)
maintInfo.BackgroundTransparency = 1
maintInfo.Text = ""
maintInfo.TextColor3 = Color3.fromRGB(100,130,180)
maintInfo.Font = Enum.Font.Gotham
maintInfo.TextSize = 14
maintInfo.TextWrapped = true
maintInfo.ZIndex = 31
maintInfo.Parent = maintPanel

local maintTimerLbl = Instance.new("TextLabel")
maintTimerLbl.Size = UDim2.new(1,-20,0,30)
maintTimerLbl.Position = UDim2.new(0,10,0,168)
maintTimerLbl.BackgroundTransparency = 1
maintTimerLbl.Text = ""
maintTimerLbl.TextColor3 = Color3.fromRGB(45,155,225)
maintTimerLbl.Font = Enum.Font.GothamBold
maintTimerLbl.TextSize = 18
maintTimerLbl.ZIndex = 31
maintTimerLbl.Parent = maintPanel

local maintPayBtn = Instance.new("TextButton")
maintPayBtn.Size = UDim2.new(1,-20,0,44)
maintPayBtn.Position = UDim2.new(0,10,1,-56)
maintPayBtn.BackgroundColor3 = Color3.fromRGB(45,155,225)
maintPayBtn.BorderSizePixel = 0
maintPayBtn.Text = "Pay & Fix Now"
maintPayBtn.TextColor3 = Color3.new(1,1,1)
maintPayBtn.Font = Enum.Font.GothamBold
maintPayBtn.TextSize = 16
maintPayBtn.ZIndex = 31
maintPayBtn.Parent = maintPanel
Instance.new("UICorner",maintPayBtn).CornerRadius = UDim.new(0,10)

local currentMaint = nil
local maintTimer = 0
local maintRunning = false

local function triggerMaintenance(planeName)
	local mType = MAINTENANCE_TYPES[math.random(1,#MAINTENANCE_TYPES)]
	local reducedDuration = math.floor(mType.duration*(1-getUpgradeLevel("faster_repair")*0.20))
	currentMaint = {plane=planeName,type={name=mType.name,duration=reducedDuration,cost=mType.cost,icon=mType.icon}}
	maintDesc.Text = mType.icon.." "..planeName.." needs maintenance!\n"..mType.name
	maintInfo.Text = "Cost: $"..mType.cost.."  |  Time: "..(reducedDuration/60).." min"
	maintTimerLbl.Text = "Plane grounded until fixed!"
	maintPayBtn.Text = "Pay $"..mType.cost.." & Start Repair"
	maintPayBtn.BackgroundColor3 = Color3.fromRGB(45,155,225)
	maintPanel.Visible = true
	addLog("Maintenance: "..mType.name.."!")
end

maintPayBtn.MouseButton1Click:Connect(function()
	if not currentMaint then return end
	if maintRunning then return end
	if gameData.money < currentMaint.type.cost then
		addLog("Not enough money for repair!")
		maintPayBtn.BackgroundColor3 = Color3.fromRGB(200,60,60)
		maintPayBtn.Text = "Not enough money!"
		task.delay(2,function()
			if currentMaint then
				maintPayBtn.BackgroundColor3 = Color3.fromRGB(45,155,225)
				maintPayBtn.Text = "Pay $"..currentMaint.type.cost.." & Start Repair"
			end
		end)
		return
	end
	gameData.money = gameData.money - currentMaint.type.cost
	maintRunning = true
	maintTimer = currentMaint.type.duration
	maintPayBtn.Text = "Repairing..."
	maintPayBtn.BackgroundColor3 = Color3.fromRGB(150,150,0)
	addLog("Repair started!")
	updateDisplay()
end)

-- ACHIEVEMENTS PANEL
local achPanel = makePanel("Achievements",320,460)

local function refreshAchPanel()
	for _,c in ipairs(achPanel:GetChildren()) do
		if c.Name=="AchCard" then c:Destroy() end
	end
	local yPos = 60
	for _,ach in ipairs(ACHIEVEMENTS) do
		local done = gameData.achievements[ach.id]==true
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1,-20,0,62)
		card.Position = UDim2.new(0,10,0,yPos)
		card.BackgroundColor3 = done and Color3.fromRGB(220,255,220) or Color3.new(1,1,1)
		card.BorderSizePixel = 0
		card.Name = "AchCard"
		card.ZIndex = 21
		card.Parent = achPanel
		Instance.new("UICorner",card).CornerRadius = UDim.new(0,12)

		local ico = Instance.new("TextLabel")
		ico.Size = UDim2.new(0,44,0,44)
		ico.Position = UDim2.new(0,8,0.5,-22)
		ico.BackgroundTransparency = 1
		ico.Text = ach.icon
		ico.TextScaled = true
		ico.ZIndex = 22
		ico.Parent = card

		local nameL = Instance.new("TextLabel")
		nameL.Size = UDim2.new(0,170,0,22)
		nameL.Position = UDim2.new(0,58,0,6)
		nameL.BackgroundTransparency = 1
		nameL.Text = ach.name
		nameL.TextColor3 = done and Color3.fromRGB(20,120,20) or Color3.fromRGB(20,20,20)
		nameL.Font = Enum.Font.GothamBold
		nameL.TextSize = 13
		nameL.TextXAlignment = Enum.TextXAlignment.Left
		nameL.ZIndex = 22
		nameL.Parent = card

		local descL = Instance.new("TextLabel")
		descL.Size = UDim2.new(0,170,0,18)
		descL.Position = UDim2.new(0,58,0,28)
		descL.BackgroundTransparency = 1
		descL.Text = ach.desc
		descL.TextColor3 = Color3.fromRGB(100,130,180)
		descL.Font = Enum.Font.Gotham
		descL.TextSize = 11
		descL.TextXAlignment = Enum.TextXAlignment.Left
		descL.ZIndex = 22
		descL.Parent = card

		local rewL = Instance.new("TextLabel")
		rewL.Size = UDim2.new(0,54,0,28)
		rewL.Position = UDim2.new(1,-62,0.5,-14)
		rewL.BackgroundColor3 = done and Color3.fromRGB(50,180,50) or Color3.fromRGB(45,155,225)
		rewL.BorderSizePixel = 0
		rewL.Text = done and "✓" or "$"..ach.reward
		rewL.TextColor3 = Color3.new(1,1,1)
		rewL.Font = Enum.Font.GothamBold
		rewL.TextSize = 13
		rewL.ZIndex = 22
		rewL.Parent = card
		Instance.new("UICorner",rewL).CornerRadius = UDim.new(0,8)

		yPos = yPos + 68
	end
	achPanel.Size = UDim2.new(0,320,0,math.max(460,yPos+10))
	achPanel.Position = UDim2.new(0.5,-160,0.5,-math.max(460,yPos+10)/2)
end

-- UPGRADES PANEL
local upgradePanel = makePanel("Upgrades",320,340)

local function refreshUpgradePanel()
	for _,c in ipairs(upgradePanel:GetChildren()) do
		if c.Name=="UpgCard" then c:Destroy() end
	end
	for i,upg in ipairs(UPGRADES) do
		local lvl = getUpgradeLevel(upg.id)
		local maxed = lvl >= upg.maxLevel
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1,-20,0,82)
		card.Position = UDim2.new(0,10,0,58+(i-1)*88)
		card.BackgroundColor3 = Color3.new(1,1,1)
		card.BorderSizePixel = 0
		card.Name = "UpgCard"
		card.ZIndex = 21
		card.Parent = upgradePanel
		Instance.new("UICorner",card).CornerRadius = UDim.new(0,12)

		local ico = Instance.new("TextLabel")
		ico.Size = UDim2.new(0,50,0,50)
		ico.Position = UDim2.new(0,10,0.5,-25)
		ico.BackgroundColor3 = Color3.fromRGB(220,235,255)
		ico.BorderSizePixel = 0
		ico.Text = upg.icon
		ico.TextScaled = true
		ico.ZIndex = 22
		ico.Parent = card
		Instance.new("UICorner",ico).CornerRadius = UDim.new(0,10)

		local nameL = Instance.new("TextLabel")
		nameL.Size = UDim2.new(0,155,0,22)
		nameL.Position = UDim2.new(0,68,0,8)
		nameL.BackgroundTransparency = 1
		nameL.Text = upg.name.." (Lv "..lvl.."/"..upg.maxLevel..")"
		nameL.TextColor3 = Color3.fromRGB(20,20,20)
		nameL.Font = Enum.Font.GothamBold
		nameL.TextSize = 13
		nameL.TextXAlignment = Enum.TextXAlignment.Left
		nameL.ZIndex = 22
		nameL.Parent = card

		local descL = Instance.new("TextLabel")
		descL.Size = UDim2.new(0,155,0,18)
		descL.Position = UDim2.new(0,68,0,30)
		descL.BackgroundTransparency = 1
		descL.Text = upg.desc
		descL.TextColor3 = Color3.fromRGB(100,140,200)
		descL.Font = Enum.Font.Gotham
		descL.TextSize = 11
		descL.TextXAlignment = Enum.TextXAlignment.Left
		descL.ZIndex = 22
		descL.Parent = card

		local buyBtn = Instance.new("TextButton")
		buyBtn.Size = UDim2.new(0,76,0,34)
		buyBtn.Position = UDim2.new(1,-84,0.5,-17)
		buyBtn.BackgroundColor3 = maxed and Color3.fromRGB(80,180,80) or Color3.fromRGB(45,155,225)
		buyBtn.BorderSizePixel = 0
		buyBtn.Text = maxed and "MAX" or "$"..upg.price*(lvl+1)
		buyBtn.TextColor3 = Color3.new(1,1,1)
		buyBtn.Font = Enum.Font.GothamBold
		buyBtn.TextSize = 13
		buyBtn.ZIndex = 22
		buyBtn.Parent = card
		Instance.new("UICorner",buyBtn).CornerRadius = UDim.new(0,8)

		if not maxed then
			local upgRef = upg
			buyBtn.MouseButton1Click:Connect(function()
				local cost = upgRef.price*(getUpgradeLevel(upgRef.id)+1)
				if gameData.money < cost then
					addLog("Need $"..cost.." for upgrade!")
					return
				end
				gameData.money = gameData.money - cost
				gameData.upgrades[upgRef.id] = (gameData.upgrades[upgRef.id] or 0)+1
				addLog("Upgraded "..upgRef.name.."!")
				updateDisplay()
				refreshUpgradePanel()
				saveData()
			end)
		end
	end
end

-- MISSIONS PANEL
local missionPanel = makePanel("Daily Missions",320,320)

local function refreshMissionPanel()
	for _,c in ipairs(missionPanel:GetChildren()) do
		if c.Name=="MissionCard" then c:Destroy() end
	end
	for i,mission in ipairs(gameData.dailyMissions or {}) do
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1,-20,0,72)
		card.Position = UDim2.new(0,10,0,58+(i-1)*78)
		card.BackgroundColor3 = mission.done and Color3.fromRGB(220,255,220) or Color3.new(1,1,1)
		card.BorderSizePixel = 0
		card.Name = "MissionCard"
		card.ZIndex = 21
		card.Parent = missionPanel
		Instance.new("UICorner",card).CornerRadius = UDim.new(0,12)

		local ico = Instance.new("TextLabel")
		ico.Size = UDim2.new(0,44,0,44)
		ico.Position = UDim2.new(0,8,0.5,-22)
		ico.BackgroundTransparency = 1
		ico.Text = mission.icon
		ico.TextScaled = true
		ico.ZIndex = 22
		ico.Parent = card

		local descL = Instance.new("TextLabel")
		descL.Size = UDim2.new(0,180,0,22)
		descL.Position = UDim2.new(0,58,0,6)
		descL.BackgroundTransparency = 1
		descL.Text = mission.desc
		descL.TextColor3 = Color3.fromRGB(20,20,20)
		descL.Font = Enum.Font.GothamBold
		descL.TextSize = 13
		descL.TextXAlignment = Enum.TextXAlignment.Left
		descL.ZIndex = 22
		descL.Parent = card

		local progL = Instance.new("TextLabel")
		progL.Size = UDim2.new(0,180,0,18)
		progL.Position = UDim2.new(0,58,0,28)
		progL.BackgroundTransparency = 1
		progL.Text = mission.done and "✅ Completed!" or (mission.progress.."/"..mission.target)
		progL.TextColor3 = mission.done and Color3.fromRGB(50,180,50) or Color3.fromRGB(100,140,200)
		progL.Font = Enum.Font.Gotham
		progL.TextSize = 12
		progL.TextXAlignment = Enum.TextXAlignment.Left
		progL.ZIndex = 22
		progL.Parent = card

		local rewL = Instance.new("TextLabel")
		rewL.Size = UDim2.new(0,60,0,28)
		rewL.Position = UDim2.new(1,-66,0.5,-14)
		rewL.BackgroundTransparency = 1
		rewL.Text = "$"..mission.reward
		rewL.TextColor3 = Color3.fromRGB(50,180,50)
		rewL.Font = Enum.Font.GothamBold
		rewL.TextSize = 14
		rewL.ZIndex = 22
		rewL.Parent = card

		local pb = Instance.new("Frame")
		pb.Size = UDim2.new(1,-20,0,5)
		pb.Position = UDim2.new(0,10,1,-8)
		pb.BackgroundColor3 = Color3.fromRGB(210,225,248)
		pb.BorderSizePixel = 0
		pb.ZIndex = 22
		pb.Parent = card
		Instance.new("UICorner",pb).CornerRadius = UDim.new(0,3)

		local pbf = Instance.new("Frame")
		pbf.Size = UDim2.new(math.min(1,mission.progress/math.max(1,mission.target)),0,1,0)
		pbf.BackgroundColor3 = Color3.fromRGB(50,180,50)
		pbf.BorderSizePixel = 0
		pbf.ZIndex = 23
		pbf.Parent = pb
		Instance.new("UICorner",pbf).CornerRadius = UDim.new(0,3)
	end
end

local function updateMissionProgress(flightIncome)
	local changed = false
	for _,mission in ipairs(gameData.dailyMissions or {}) do
		if not mission.done then
			if mission.id=="fly3" or mission.id=="fly5" or mission.id=="fly10" then
				mission.progress = mission.progress + 1
			elseif mission.id=="earn500" and flightIncome >= mission.target then
				mission.progress = mission.target
			end
			if mission.progress >= mission.target then
				mission.done = true
				gameData.money = gameData.money + mission.reward
				showMoneyPop(mission.reward)
				addLog("Mission done! +$"..mission.reward)
				changed = true
			end
		end
	end
	if changed then updateDisplay() refreshMissionPanel() end
end

-- STAFF PANEL
local staffPanel = makePanel("Recruitment",300,440)

local tabBg = Instance.new("Frame")
tabBg.Size = UDim2.new(1,-20,0,40)
tabBg.Position = UDim2.new(0,10,0,58)
tabBg.BackgroundColor3 = Color3.fromRGB(210,225,248)
tabBg.BorderSizePixel = 0
tabBg.ZIndex = 21
tabBg.Parent = staffPanel
Instance.new("UICorner",tabBg).CornerRadius = UDim.new(0,10)

local pilotTab = Instance.new("TextButton")
pilotTab.Size = UDim2.new(0.5,0,1,0)
pilotTab.BackgroundColor3 = Color3.fromRGB(45,155,225)
pilotTab.BorderSizePixel = 0
pilotTab.Text = "Pilots"
pilotTab.TextColor3 = Color3.new(1,1,1)
pilotTab.Font = Enum.Font.GothamBold
pilotTab.TextSize = 15
pilotTab.ZIndex = 22
pilotTab.Parent = tabBg
Instance.new("UICorner",pilotTab).CornerRadius = UDim.new(0,10)

local stewardTab = Instance.new("TextButton")
stewardTab.Size = UDim2.new(0.5,0,1,0)
stewardTab.Position = UDim2.new(0.5,0,0,0)
stewardTab.BackgroundColor3 = Color3.fromRGB(210,225,248)
stewardTab.BorderSizePixel = 0
stewardTab.Text = "Stewards"
stewardTab.TextColor3 = Color3.fromRGB(45,155,225)
stewardTab.Font = Enum.Font.GothamBold
stewardTab.TextSize = 15
stewardTab.ZIndex = 22
stewardTab.Parent = tabBg
Instance.new("UICorner",stewardTab).CornerRadius = UDim.new(0,10)

local staffContent = Instance.new("Frame")
staffContent.Size = UDim2.new(1,-20,0,260)
staffContent.Position = UDim2.new(0,10,0,106)
staffContent.BackgroundTransparency = 1
staffContent.ZIndex = 21
staffContent.Parent = staffPanel

local timerLbl = Instance.new("TextLabel")
timerLbl.Size = UDim2.new(1,-20,0,22)
timerLbl.Position = UDim2.new(0,10,0,372)
timerLbl.BackgroundTransparency = 1
timerLbl.Text = "New staff in: 30:00"
timerLbl.TextColor3 = Color3.fromRGB(100,140,200)
timerLbl.Font = Enum.Font.Gotham
timerLbl.TextSize = 13
timerLbl.ZIndex = 21
timerLbl.Parent = staffPanel

local rosterBtn = Instance.new("TextButton")
rosterBtn.Size = UDim2.new(1,-20,0,36)
rosterBtn.Position = UDim2.new(0,10,1,-86)
rosterBtn.BackgroundColor3 = Color3.fromRGB(100,180,255)
rosterBtn.BorderSizePixel = 0
rosterBtn.Text = "My Planes & Staff"
rosterBtn.TextColor3 = Color3.new(1,1,1)
rosterBtn.Font = Enum.Font.GothamBold
rosterBtn.TextSize = 14
rosterBtn.ZIndex = 22
rosterBtn.Parent = staffPanel
Instance.new("UICorner",rosterBtn).CornerRadius = UDim.new(0,10)

local sendFlightBtn = Instance.new("TextButton")
sendFlightBtn.Size = UDim2.new(1,-20,0,40)
sendFlightBtn.Position = UDim2.new(0,10,1,-44)
sendFlightBtn.BackgroundColor3 = Color3.fromRGB(45,155,225)
sendFlightBtn.BorderSizePixel = 0
sendFlightBtn.Text = "Send Flight"
sendFlightBtn.TextColor3 = Color3.new(1,1,1)
sendFlightBtn.Font = Enum.Font.GothamBold
sendFlightBtn.TextSize = 16
sendFlightBtn.ZIndex = 22
sendFlightBtn.Parent = staffPanel
Instance.new("UICorner",sendFlightBtn).CornerRadius = UDim.new(0,10)

local allPilotNames   = {"James Carter","Mike Wilson","Sarah Lee","Tom Brown","Chris Evans","Anna White"}
local allStewardNames = {"Emma Davis","Olivia Smith","Noah Jones","Liam White","Zoe Clark","Maya Green"}
local pilotCards,stewardCards = {},{}
local refreshTimer = 1800

local function pickRandom(list,count)
	local pool = {}
	for _,v in ipairs(list) do table.insert(pool,v) end
	local result = {}
	for i=1,math.min(count,#pool) do
		local idx = math.random(1,#pool)
		table.insert(result,pool[idx])
		table.remove(pool,idx)
	end
	return result
end

local function clearCards()
	for _,c in ipairs(pilotCards)   do if c and c.Parent then c:Destroy() end end
	for _,c in ipairs(stewardCards) do if c and c.Parent then c:Destroy() end end
	pilotCards={}
	stewardCards={}
end

local function makeStaffCard(parent,name,role,salary,yPos)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1,0,0,80)
	card.Position = UDim2.new(0,0,0,yPos)
	card.BackgroundColor3 = Color3.new(1,1,1)
	card.BorderSizePixel = 0
	card.ZIndex = 22
	card.Parent = parent
	Instance.new("UICorner",card).CornerRadius = UDim.new(0,12)

	local av = Instance.new("Frame")
	av.Size = UDim2.new(0,46,0,46)
	av.Position = UDim2.new(0,10,0.5,-23)
	av.BackgroundColor3 = Color3.fromRGB(45,155,225)
	av.BorderSizePixel = 0
	av.ZIndex = 23
	av.Parent = card
	Instance.new("UICorner",av).CornerRadius = UDim.new(1,0)

	local avIcon = Instance.new("TextLabel")
	avIcon.Size = UDim2.new(1,0,1,0)
	avIcon.BackgroundTransparency = 1
	avIcon.Text = role=="Pilot" and "👨‍✈️" or "🧳"
	avIcon.TextScaled = true
	avIcon.ZIndex = 24
	avIcon.Parent = av

	local nLbl = Instance.new("TextLabel")
	nLbl.Size = UDim2.new(0,130,0,22)
	nLbl.Position = UDim2.new(0,64,0,8)
	nLbl.BackgroundTransparency = 1
	nLbl.Text = name
	nLbl.TextColor3 = Color3.fromRGB(20,20,20)
	nLbl.Font = Enum.Font.GothamBold
	nLbl.TextSize = 15
	nLbl.TextXAlignment = Enum.TextXAlignment.Left
	nLbl.ZIndex = 23
	nLbl.Parent = card

	local rLbl = Instance.new("TextLabel")
	rLbl.Size = UDim2.new(0,130,0,18)
	rLbl.Position = UDim2.new(0,64,0,30)
	rLbl.BackgroundTransparency = 1
	rLbl.Text = role.." • $"..salary.."/flight"
	rLbl.TextColor3 = Color3.fromRGB(100,130,180)
	rLbl.Font = Enum.Font.Gotham
	rLbl.TextSize = 13
	rLbl.TextXAlignment = Enum.TextXAlignment.Left
	rLbl.ZIndex = 23
	rLbl.Parent = card

	local cardTimerLbl = Instance.new("TextLabel")
	cardTimerLbl.Size = UDim2.new(0,130,0,16)
	cardTimerLbl.Position = UDim2.new(0,64,0,50)
	cardTimerLbl.BackgroundTransparency = 1
	cardTimerLbl.Text = "New staff in: 30:00"
	cardTimerLbl.TextColor3 = Color3.fromRGB(150,170,210)
	cardTimerLbl.Font = Enum.Font.Gotham
	cardTimerLbl.TextSize = 11
	cardTimerLbl.TextXAlignment = Enum.TextXAlignment.Left
	cardTimerLbl.Name = "CardTimer"
	cardTimerLbl.ZIndex = 23
	cardTimerLbl.Parent = card

	local hireBtn = Instance.new("TextButton")
	hireBtn.Size = UDim2.new(0,60,0,32)
	hireBtn.Position = UDim2.new(1,-68,0.5,-16)
	hireBtn.BackgroundColor3 = Color3.fromRGB(45,155,225)
	hireBtn.BorderSizePixel = 0
	hireBtn.Text = "Hire"
	hireBtn.TextColor3 = Color3.new(1,1,1)
	hireBtn.Font = Enum.Font.GothamBold
	hireBtn.TextSize = 14
	hireBtn.ZIndex = 23
	hireBtn.Parent = card
	Instance.new("UICorner",hireBtn).CornerRadius = UDim.new(0,8)

	local hired = false
	hireBtn.MouseButton1Click:Connect(function()
		if hired then return end
		local cost = salary*5
		if gameData.money < cost then
			addLog("Not enough money! Need $"..cost)
			return
		end
		gameData.money = gameData.money - cost
		if role=="Pilot" then
			gameData.pilots = gameData.pilots+1
			table.insert(gameData.pilotNames,name)
			addLog("Hired pilot "..name.."!")
		else
			gameData.stewards = gameData.stewards+1
			table.insert(gameData.stewardNames,name)
			addLog("Hired steward "..name.."!")
		end
		hired = true
		hireBtn.Visible=false av.Visible=false nLbl.Visible=false
		rLbl.Visible=false cardTimerLbl.Visible=false
		card.BackgroundColor3 = Color3.fromRGB(230,238,255)

		local ec = Instance.new("Frame")
		ec.Size = UDim2.new(0,46,0,46)
		ec.Position = UDim2.new(0,10,0.5,-23)
		ec.BackgroundColor3 = Color3.fromRGB(200,215,240)
		ec.BorderSizePixel = 0
		ec.ZIndex = 23
		ec.Parent = card
		Instance.new("UICorner",ec).CornerRadius = UDim.new(1,0)

		local ck = Instance.new("TextLabel")
		ck.Size = UDim2.new(1,0,1,0)
		ck.BackgroundTransparency = 1
		ck.Text = "✓"
		ck.TextColor3 = Color3.fromRGB(120,160,220)
		ck.TextScaled = true
		ck.Font = Enum.Font.GothamBold
		ck.ZIndex = 24
		ck.Parent = ec

		local sl = Instance.new("TextLabel")
		sl.Size = UDim2.new(0,180,0,22)
		sl.Position = UDim2.new(0,64,0,14)
		sl.BackgroundTransparency = 1
		sl.Text = "New slot in:"
		sl.TextColor3 = Color3.fromRGB(120,150,200)
		sl.Font = Enum.Font.GothamBold
		sl.TextSize = 13
		sl.TextXAlignment = Enum.TextXAlignment.Left
		sl.ZIndex = 23
		sl.Parent = card

		local st = Instance.new("TextLabel")
		st.Size = UDim2.new(0,180,0,22)
		st.Position = UDim2.new(0,64,0,38)
		st.BackgroundTransparency = 1
		st.Text = "30:00"
		st.TextColor3 = Color3.fromRGB(45,155,225)
		st.Font = Enum.Font.GothamBold
		st.TextSize = 15
		st.TextXAlignment = Enum.TextXAlignment.Left
		st.Name = "SlotTimer"
		st.ZIndex = 23
		st.Parent = card

		checkAchievements()
		updateDisplay()
		saveData()
	end)
	return card
end

local function refreshStaff()
	clearCards()
	local pilots   = pickRandom(allPilotNames,3)
	local stewards = pickRandom(allStewardNames,3)
	for i,name in ipairs(pilots) do
		local c = makeStaffCard(staffContent,name,"Pilot",gameData.level,(i-1)*86)
		c.Visible = true
		table.insert(pilotCards,c)
	end
	for i,name in ipairs(stewards) do
		local c = makeStaffCard(staffContent,name,"Steward",gameData.level,(i-1)*86)
		c.Visible = false
		table.insert(stewardCards,c)
	end
	refreshTimer = 1800
end

local function showTab(tab)
	for _,c in ipairs(pilotCards)   do if c and c.Parent then c.Visible=tab=="pilots"   end end
	for _,c in ipairs(stewardCards) do if c and c.Parent then c.Visible=tab=="stewards" end end
	pilotTab.BackgroundColor3   = tab=="pilots"   and Color3.fromRGB(45,155,225) or Color3.fromRGB(210,225,248)
	pilotTab.TextColor3         = tab=="pilots"   and Color3.new(1,1,1) or Color3.fromRGB(45,155,225)
	stewardTab.BackgroundColor3 = tab=="stewards" and Color3.fromRGB(45,155,225) or Color3.fromRGB(210,225,248)
	stewardTab.TextColor3       = tab=="stewards" and Color3.new(1,1,1) or Color3.fromRGB(45,155,225)
end

pilotTab.MouseButton1Click:Connect(function()   showTab("pilots")   end)
stewardTab.MouseButton1Click:Connect(function() showTab("stewards") end)
refreshStaff()

-- ROSTER PANEL
local rosterPanel = Instance.new("Frame")
rosterPanel.Size = UDim2.new(0,300,0,300)
rosterPanel.Position = UDim2.new(0.5,-150,0.5,-150)
rosterPanel.BackgroundColor3 = Color3.fromRGB(238,244,255)
rosterPanel.BorderSizePixel = 0
rosterPanel.Visible = false
rosterPanel.ZIndex = 25
rosterPanel.Parent = screenGui
Instance.new("UICorner",rosterPanel).CornerRadius = UDim.new(0,16)

local rosterTop = Instance.new("Frame")
rosterTop.Size = UDim2.new(1,0,0,50)
rosterTop.BackgroundColor3 = Color3.fromRGB(45,155,225)
rosterTop.BorderSizePixel = 0
rosterTop.ZIndex = 26
rosterTop.Parent = rosterPanel
Instance.new("UICorner",rosterTop).CornerRadius = UDim.new(0,16)

local rosterTitle = Instance.new("TextLabel")
rosterTitle.Size = UDim2.new(1,-60,1,0)
rosterTitle.Position = UDim2.new(0,14,0,0)
rosterTitle.BackgroundTransparency = 1
rosterTitle.Text = "My Roster"
rosterTitle.TextColor3 = Color3.new(1,1,1)
rosterTitle.Font = Enum.Font.GothamBold
rosterTitle.TextSize = 18
rosterTitle.TextXAlignment = Enum.TextXAlignment.Left
rosterTitle.ZIndex = 27
rosterTitle.Parent = rosterTop

local rosterClose = Instance.new("TextButton")
rosterClose.Size = UDim2.new(0,36,0,36)
rosterClose.Position = UDim2.new(1,-44,0.5,-18)
rosterClose.BackgroundColor3 = Color3.fromRGB(220,60,60)
rosterClose.BorderSizePixel = 0
rosterClose.Text = "X"
rosterClose.TextColor3 = Color3.new(1,1,1)
rosterClose.Font = Enum.Font.GothamBold
rosterClose.TextSize = 16
rosterClose.ZIndex = 27
rosterClose.Parent = rosterTop
Instance.new("UICorner",rosterClose).CornerRadius = UDim.new(1,0)
rosterClose.MouseButton1Click:Connect(function() rosterPanel.Visible=false end)

local function updateRoster()
	for _,child in ipairs(rosterPanel:GetChildren()) do
		if child.Name=="RosterCard" then child:Destroy() end
	end
	local yPos = 58

	local function makeSection(text)
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1,-20,0,26)
		lbl.Position = UDim2.new(0,10,0,yPos)
		lbl.BackgroundTransparency = 1
		lbl.Text = text
		lbl.TextColor3 = Color3.fromRGB(45,155,225)
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 15
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Name = "RosterCard"
		lbl.ZIndex = 26
		lbl.Parent = rosterPanel
		yPos = yPos + 30
	end

	local function makeEmptyLbl(text)
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1,-20,0,22)
		lbl.Position = UDim2.new(0,14,0,yPos)
		lbl.BackgroundTransparency = 1
		lbl.Text = text
		lbl.TextColor3 = Color3.fromRGB(150,170,210)
		lbl.Font = Enum.Font.Gotham
		lbl.TextSize = 13
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Name = "RosterCard"
		lbl.ZIndex = 26
		lbl.Parent = rosterPanel
		yPos = yPos + 26
	end

	local function makeFireCard(name,role,listIndex)
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1,-20,0,54)
		card.Position = UDim2.new(0,10,0,yPos)
		card.BackgroundColor3 = Color3.new(1,1,1)
		card.BorderSizePixel = 0
		card.Name = "RosterCard"
		card.ZIndex = 26
		card.Parent = rosterPanel
		Instance.new("UICorner",card).CornerRadius = UDim.new(0,10)

		local av = Instance.new("Frame")
		av.Size = UDim2.new(0,38,0,38)
		av.Position = UDim2.new(0,8,0.5,-19)
		av.BackgroundColor3 = Color3.fromRGB(45,155,225)
		av.BorderSizePixel = 0
		av.ZIndex = 27
		av.Parent = card
		Instance.new("UICorner",av).CornerRadius = UDim.new(1,0)

		local avIcon = Instance.new("TextLabel")
		avIcon.Size = UDim2.new(1,0,1,0)
		avIcon.BackgroundTransparency = 1
		avIcon.Text = role=="Pilot" and "👨‍✈️" or "🧳"
		avIcon.TextScaled = true
		avIcon.ZIndex = 28
		avIcon.Parent = av

		local nLbl = Instance.new("TextLabel")
		nLbl.Size = UDim2.new(0,130,0,22)
		nLbl.Position = UDim2.new(0,52,0,6)
		nLbl.BackgroundTransparency = 1
		nLbl.Text = name
		nLbl.TextColor3 = Color3.fromRGB(20,20,20)
		nLbl.Font = Enum.Font.GothamBold
		nLbl.TextSize = 13
		nLbl.TextXAlignment = Enum.TextXAlignment.Left
		nLbl.ZIndex = 27
		nLbl.Parent = card

		local rLbl = Instance.new("TextLabel")
		rLbl.Size = UDim2.new(0,130,0,18)
		rLbl.Position = UDim2.new(0,52,0,28)
		rLbl.BackgroundTransparency = 1
		rLbl.Text = role
		rLbl.TextColor3 = Color3.fromRGB(100,130,180)
		rLbl.Font = Enum.Font.Gotham
		rLbl.TextSize = 12
		rLbl.TextXAlignment = Enum.TextXAlignment.Left
		rLbl.ZIndex = 27
		rLbl.Parent = card

		local fireBtn = Instance.new("TextButton")
		fireBtn.Size = UDim2.new(0,52,0,30)
		fireBtn.Position = UDim2.new(1,-60,0.5,-15)
		fireBtn.BackgroundColor3 = Color3.fromRGB(220,60,60)
		fireBtn.BorderSizePixel = 0
		fireBtn.Text = "Fire"
		fireBtn.TextColor3 = Color3.new(1,1,1)
		fireBtn.Font = Enum.Font.GothamBold
		fireBtn.TextSize = 13
		fireBtn.ZIndex = 27
		fireBtn.Parent = card
		Instance.new("UICorner",fireBtn).CornerRadius = UDim.new(0,8)

		fireBtn.MouseButton1Click:Connect(function()
			if role=="Pilot" then
				gameData.pilots = math.max(0,gameData.pilots-1)
				table.remove(gameData.pilotNames,listIndex)
				addLog("Fired pilot "..name)
			else
				gameData.stewards = math.max(0,gameData.stewards-1)
				table.remove(gameData.stewardNames,listIndex)
				addLog("Fired steward "..name)
			end
			updateDisplay()
			updateRoster()
			saveData()
		end)
		yPos = yPos + 60
	end

	makeSection("👨‍✈️  My Staff")
	if gameData.pilots==0 and gameData.stewards==0 then
		makeEmptyLbl("No staff hired yet")
	else
		for i=1,gameData.pilots do
			makeFireCard(gameData.pilotNames[i] or "Pilot "..i,"Pilot",i)
		end
		for i=1,gameData.stewards do
			makeFireCard(gameData.stewardNames[i] or "Steward "..i,"Steward",i)
		end
	end
	rosterPanel.Size = UDim2.new(0,300,0,math.max(300,yPos+20))
	rosterPanel.Position = UDim2.new(0.5,-150,0.5,-math.max(300,yPos+20)/2)
end

rosterBtn.MouseButton1Click:Connect(function()
	updateRoster()
	rosterPanel.Visible = not rosterPanel.Visible
end)

-- MY PLANES PANEL
local myPlanesPanel = makePanel("My Planes",340,420)

local function updateMyPlanesPanel()
	for _,child in ipairs(myPlanesPanel:GetChildren()) do
		if child.Name=="PlaneCard" then child:Destroy() end
	end
	local yPos = 62
	local planeCounts = {}
	local planeOrder = {}
	for _,p in ipairs(gameData.planes) do
		if not planeCounts[p.name] then
			planeCounts[p.name] = 0
			table.insert(planeOrder,p.name)
		end
		planeCounts[p.name] = planeCounts[p.name]+1
	end

	if #gameData.planes==0 then
		local emptyLbl = Instance.new("TextLabel")
		emptyLbl.Size = UDim2.new(1,-20,0,50)
		emptyLbl.Position = UDim2.new(0,10,0,yPos)
		emptyLbl.BackgroundTransparency = 1
		emptyLbl.Text = "No planes yet! Buy one below."
		emptyLbl.TextColor3 = Color3.fromRGB(150,170,210)
		emptyLbl.Font = Enum.Font.Gotham
		emptyLbl.TextSize = 13
		emptyLbl.TextWrapped = true
		emptyLbl.Name = "PlaneCard"
		emptyLbl.ZIndex = 21
		emptyLbl.Parent = myPlanesPanel
	else
		for _,pname in ipairs(planeOrder) do
			local count = planeCounts[pname]
			local pd = nil
			for _,pi in ipairs(PLANES) do
				if pi.name==pname then pd=pi break end
			end

			local card = Instance.new("Frame")
			card.Size = UDim2.new(1,-20,0,86)
			card.Position = UDim2.new(0,10,0,yPos)
			card.BackgroundColor3 = Color3.new(1,1,1)
			card.BorderSizePixel = 0
			card.Name = "PlaneCard"
			card.ZIndex = 21
			card.Parent = myPlanesPanel
			Instance.new("UICorner",card).CornerRadius = UDim.new(0,12)

			local iconBg = Instance.new("Frame")
			iconBg.Size = UDim2.new(0,58,0,58)
			iconBg.Position = UDim2.new(0,8,0.5,-29)
			iconBg.BackgroundColor3 = Color3.fromRGB(220,235,255)
			iconBg.BorderSizePixel = 0
			iconBg.ZIndex = 22
			iconBg.Parent = card
			Instance.new("UICorner",iconBg).CornerRadius = UDim.new(0,12)

			local iconLbl = Instance.new("TextLabel")
			iconLbl.Size = UDim2.new(1,0,1,0)
			iconLbl.BackgroundTransparency = 1
			iconLbl.Text = pd and pd.icon or "✈"
			iconLbl.TextScaled = true
			iconLbl.ZIndex = 23
			iconLbl.Parent = iconBg

			local nLbl = Instance.new("TextLabel")
			nLbl.Size = UDim2.new(0,140,0,22)
			nLbl.Position = UDim2.new(0,74,0,8)
			nLbl.BackgroundTransparency = 1
			nLbl.Text = pname
			nLbl.TextColor3 = Color3.fromRGB(20,20,20)
			nLbl.Font = Enum.Font.GothamBold
			nLbl.TextSize = 14
			nLbl.TextXAlignment = Enum.TextXAlignment.Left
			nLbl.ZIndex = 22
			nLbl.Parent = card

			local infoLbl = Instance.new("TextLabel")
			infoLbl.Size = UDim2.new(0,140,0,16)
			infoLbl.Position = UDim2.new(0,74,0,30)
			infoLbl.BackgroundTransparency = 1
			infoLbl.Text = (pd and pd.passengers or "?").." pax • $"..(pd and pd.earnings or "?").."/flight"
			infoLbl.TextColor3 = Color3.fromRGB(100,140,200)
			infoLbl.Font = Enum.Font.Gotham
			infoLbl.TextSize = 11
			infoLbl.TextXAlignment = Enum.TextXAlignment.Left
			infoLbl.ZIndex = 22
			infoLbl.Parent = card

			local countBadge = Instance.new("TextLabel")
			countBadge.Size = UDim2.new(0,36,0,24)
			countBadge.Position = UDim2.new(0,74,0,50)
			countBadge.BackgroundColor3 = Color3.fromRGB(45,155,225)
			countBadge.BorderSizePixel = 0
			countBadge.Text = "x"..count
			countBadge.TextColor3 = Color3.new(1,1,1)
			countBadge.Font = Enum.Font.GothamBold
			countBadge.TextSize = 13
			countBadge.ZIndex = 22
			countBadge.Parent = card
			Instance.new("UICorner",countBadge).CornerRadius = UDim.new(0,6)

			local sellBtn = Instance.new("TextButton")
			sellBtn.Size = UDim2.new(0,70,0,32)
			sellBtn.Position = UDim2.new(1,-78,0.5,-16)
			sellBtn.BackgroundColor3 = Color3.fromRGB(220,80,60)
			sellBtn.BorderSizePixel = 0
			sellBtn.Text = "Sell\n$"..(pd and pd.sellPrice or 0)
			sellBtn.TextColor3 = Color3.new(1,1,1)
			sellBtn.Font = Enum.Font.GothamBold
			sellBtn.TextSize = 11
			sellBtn.ZIndex = 22
			sellBtn.Parent = card
			Instance.new("UICorner",sellBtn).CornerRadius = UDim.new(0,8)

			local pdRef = pd
			local pnameRef = pname
			sellBtn.MouseButton1Click:Connect(function()
				for idx,p in ipairs(gameData.planes) do
					if p.name==pnameRef then
						table.remove(gameData.planes,idx)
						local refund = pdRef and pdRef.sellPrice or 0
						gameData.money = gameData.money + refund
						showMoneyPop(refund)
						addLog("Sold "..pnameRef.." for $"..refund)
						updateDisplay()
						updateMyPlanesPanel()
						saveData()
						return
					end
				end
			end)

			yPos = yPos + 92
		end
	end
	myPlanesPanel.Size = UDim2.new(0,340,0,math.max(300,yPos+16))
	myPlanesPanel.Position = UDim2.new(0.5,-170,0.5,-math.max(300,yPos+16)/2)
end

-- PLANE PANEL
local planePanel = makePanel("Buy Planes",320,430)

local planeMsgLbl = Instance.new("TextLabel")
planeMsgLbl.Size = UDim2.new(1,-20,0,24)
planeMsgLbl.Position = UDim2.new(0,10,1,-74)
planeMsgLbl.BackgroundTransparency = 1
planeMsgLbl.Text = ""
planeMsgLbl.TextColor3 = Color3.fromRGB(220,60,60)
planeMsgLbl.Font = Enum.Font.GothamBold
planeMsgLbl.TextSize = 13
planeMsgLbl.ZIndex = 21
planeMsgLbl.Parent = planePanel

local function showPlaneMsg(txt,color)
	planeMsgLbl.Text = txt
	planeMsgLbl.TextColor3 = color or Color3.fromRGB(220,60,60)
	task.delay(3,function() planeMsgLbl.Text="" end)
end

local myPlanesBtn = Instance.new("TextButton")
myPlanesBtn.Size = UDim2.new(1,-20,0,36)
myPlanesBtn.Position = UDim2.new(0,10,1,-44)
myPlanesBtn.BackgroundColor3 = Color3.fromRGB(100,180,255)
myPlanesBtn.BorderSizePixel = 0
myPlanesBtn.Text = "✈ My Planes"
myPlanesBtn.TextColor3 = Color3.new(1,1,1)
myPlanesBtn.Font = Enum.Font.GothamBold
myPlanesBtn.TextSize = 15
myPlanesBtn.ZIndex = 21
myPlanesBtn.Parent = planePanel
Instance.new("UICorner",myPlanesBtn).CornerRadius = UDim.new(0,10)

myPlanesBtn.MouseButton1Click:Connect(function()
	updateMyPlanesPanel()
	myPlanesPanel.Visible = not myPlanesPanel.Visible
end)

for i,plane in ipairs(PLANES) do
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1,-20,0,88)
	card.Position = UDim2.new(0,10,0,58+(i-1)*96)
	card.BackgroundColor3 = Color3.new(1,1,1)
	card.BorderSizePixel = 0
	card.ZIndex = 21
	card.Parent = planePanel
	Instance.new("UICorner",card).CornerRadius = UDim.new(0,14)

	local iconBg = Instance.new("Frame")
	iconBg.Size = UDim2.new(0,60,0,60)
	iconBg.Position = UDim2.new(0,10,0.5,-30)
	iconBg.BackgroundColor3 = Color3.fromRGB(220,235,255)
	iconBg.BorderSizePixel = 0
	iconBg.ZIndex = 22
	iconBg.Parent = card
	Instance.new("UICorner",iconBg).CornerRadius = UDim.new(0,12)

	local iconLbl = Instance.new("TextLabel")
	iconLbl.Size = UDim2.new(1,0,1,0)
	iconLbl.BackgroundTransparency = 1
	iconLbl.Text = plane.icon
	iconLbl.TextScaled = true
	iconLbl.ZIndex = 23
	iconLbl.Parent = iconBg

	local nLbl = Instance.new("TextLabel")
	nLbl.Size = UDim2.new(0,150,0,22)
	nLbl.Position = UDim2.new(0,80,0,10)
	nLbl.BackgroundTransparency = 1
	nLbl.Text = plane.name
	nLbl.TextColor3 = Color3.fromRGB(20,20,20)
	nLbl.Font = Enum.Font.GothamBold
	nLbl.TextSize = 15
	nLbl.TextXAlignment = Enum.TextXAlignment.Left
	nLbl.ZIndex = 22
	nLbl.Parent = card

	local sLbl = Instance.new("TextLabel")
	sLbl.Size = UDim2.new(0,160,0,18)
	sLbl.Position = UDim2.new(0,80,0,32)
	sLbl.BackgroundTransparency = 1
	sLbl.Text = plane.passengers.." pax  •  $"..plane.earnings.."/flight"
	sLbl.TextColor3 = Color3.fromRGB(100,140,200)
	sLbl.Font = Enum.Font.Gotham
	sLbl.TextSize = 12
	sLbl.TextXAlignment = Enum.TextXAlignment.Left
	sLbl.ZIndex = 22
	sLbl.Parent = card

	local rLbl = Instance.new("TextLabel")
	rLbl.Size = UDim2.new(0,160,0,16)
	rLbl.Position = UDim2.new(0,80,0,52)
	rLbl.BackgroundTransparency = 1
	rLbl.Text = "Needs: "..plane.needPilots.." pilots, "..plane.needStewards.." stewards"
	rLbl.TextColor3 = Color3.fromRGB(160,100,100)
	rLbl.Font = Enum.Font.Gotham
	rLbl.TextSize = 11
	rLbl.TextXAlignment = Enum.TextXAlignment.Left
	rLbl.ZIndex = 22
	rLbl.Parent = card

	local buyCard = Instance.new("TextButton")
	buyCard.Size = UDim2.new(0,80,0,34)
	buyCard.Position = UDim2.new(1,-90,0.5,-17)
	buyCard.BackgroundColor3 = Color3.fromRGB(45,155,225)
	buyCard.BorderSizePixel = 0
	buyCard.Text = "$"..plane.price
	buyCard.TextColor3 = Color3.new(1,1,1)
	buyCard.Font = Enum.Font.GothamBold
	buyCard.TextSize = 15
	buyCard.ZIndex = 22
	buyCard.Parent = card
	Instance.new("UICorner",buyCard).CornerRadius = UDim.new(0,10)

	buyCard.MouseButton1Click:Connect(function()
		local maxPlanes = MAX_PLANES_PER_LEVEL(gameData.level)
		if #gameData.planes >= maxPlanes then
			showPlaneMsg("Reach level "..(#gameData.planes+1).." to buy more!")
			return
		end
		if gameData.money < plane.price then
			showPlaneMsg("Need $"..(plane.price-gameData.money).." more!")
			return
		end
		if gameData.pilots < plane.needPilots then
			showPlaneMsg("Need "..plane.needPilots.." pilots! Have "..gameData.pilots)
			return
		end
		if gameData.stewards < plane.needStewards then
			showPlaneMsg("Need "..plane.needStewards.." stewards! Have "..gameData.stewards)
			return
		end
		gameData.money = gameData.money - plane.price
		table.insert(gameData.planes,{name=plane.name,earnings=plane.earnings,passengers=plane.passengers,flights=0})
		addLog("Bought "..plane.name.."!")
		checkAchievements()
		updateDisplay()
		saveData()
	end)
end

-- ROUTES PANEL
local routesPanel = makePanel("Flight Routes",300,400)

local function refreshRoutesPanel()
	for _,c in ipairs(routesPanel:GetChildren()) do
		if c.Name=="RouteCard" then c:Destroy() end
	end
	for i,route in ipairs(ROUTES) do
		local locked = gameData.level < route.minLevel
		local rCard = Instance.new("Frame")
		rCard.Size = UDim2.new(1,-20,0,62)
		rCard.Position = UDim2.new(0,10,0,58+(i-1)*68)
		rCard.BackgroundColor3 = locked and Color3.fromRGB(220,220,230) or Color3.new(1,1,1)
		rCard.BorderSizePixel = 0
		rCard.Name = "RouteCard"
		rCard.ZIndex = 21
		rCard.Parent = routesPanel
		Instance.new("UICorner",rCard).CornerRadius = UDim.new(0,12)

		local flagLbl = Instance.new("TextLabel")
		flagLbl.Size = UDim2.new(0,40,1,0)
		flagLbl.BackgroundTransparency = 1
		flagLbl.Text = locked and "🔒" or route.icon
		flagLbl.TextScaled = true
		flagLbl.ZIndex = 22
		flagLbl.Parent = rCard

		local routeNameLbl = Instance.new("TextLabel")
		routeNameLbl.Size = UDim2.new(0,155,0,24)
		routeNameLbl.Position = UDim2.new(0,44,0,6)
		routeNameLbl.BackgroundTransparency = 1
		routeNameLbl.Text = locked and route.to.." (Lv "..route.minLevel..")" or route.from.." > "..route.to
		routeNameLbl.TextColor3 = locked and Color3.fromRGB(140,140,160) or Color3.fromRGB(20,20,20)
		routeNameLbl.Font = Enum.Font.GothamBold
		routeNameLbl.TextSize = 13
		routeNameLbl.TextXAlignment = Enum.TextXAlignment.Left
		routeNameLbl.ZIndex = 22
		routeNameLbl.Parent = rCard

		local infoLbl = Instance.new("TextLabel")
		infoLbl.Size = UDim2.new(0,155,0,20)
		infoLbl.Position = UDim2.new(0,44,0,32)
		infoLbl.BackgroundTransparency = 1
		infoLbl.Text = locked and "Unlock at level "..route.minLevel or route.duration.."s  •  $"..route.income
		infoLbl.TextColor3 = locked and Color3.fromRGB(160,160,180) or Color3.fromRGB(100,140,200)
		infoLbl.Font = Enum.Font.Gotham
		infoLbl.TextSize = 11
		infoLbl.TextXAlignment = Enum.TextXAlignment.Left
		infoLbl.ZIndex = 22
		infoLbl.Parent = rCard

		local flyBtn = Instance.new("TextButton")
		flyBtn.Size = UDim2.new(0,60,0,36)
		flyBtn.Position = UDim2.new(1,-68,0.5,-18)
		flyBtn.BackgroundColor3 = locked and Color3.fromRGB(160,160,180) or Color3.fromRGB(45,155,225)
		flyBtn.BorderSizePixel = 0
		flyBtn.Text = locked and "🔒" or "Fly"
		flyBtn.TextColor3 = Color3.new(1,1,1)
		flyBtn.Font = Enum.Font.GothamBold
		flyBtn.TextSize = 13
		flyBtn.ZIndex = 22
		flyBtn.Parent = rCard
		Instance.new("UICorner",flyBtn).CornerRadius = UDim.new(0,8)

		if not locked then
			local routeRef = route
			flyBtn.MouseButton1Click:Connect(function()
				if gameData.flightRunning then addLog("A flight is already in the air!") return end
				if maintRunning or currentMaint then addLog("Plane needs maintenance first!") return end
				if #gameData.planes==0 then addLog("Buy a plane first!") return end
				if gameData.pilots==0 then addLog("Hire pilots first!") return end
				gameData.flightRunning = true
				gameData.flightTimer = routeRef.duration
				gameData.currentRouteIncome = routeRef.income
				local p = gameData.planes[#gameData.planes]
				addLog(p.name.." flying to "..routeRef.to.."!")
				routesPanel.Visible = false
				sendFlightBtn.Text = "In flight..."
				sendFlightBtn.BackgroundColor3 = Color3.fromRGB(200,150,0)
				currentFlightEntry = addFlightToBoard(p.name,routeRef.to,routeRef.duration,p.passengers or 10,routeRef.from)
			end)
		end
	end
end

-- BUTTON CONNECTIONS
sideBtns[3].MouseButton1Click:Connect(function()
	flightLogPanel.Visible = not flightLogPanel.Visible
	staffPanel.Visible=false planePanel.Visible=false routesPanel.Visible=false
end)

sideBtns[4].MouseButton1Click:Connect(function()
	missionPanel.Visible = not missionPanel.Visible
	refreshMissionPanel()
	staffPanel.Visible=false planePanel.Visible=false routesPanel.Visible=false
end)

sideBtns[5].MouseButton1Click:Connect(function()
	staffPanel.Visible = not staffPanel.Visible
	planePanel.Visible=false routesPanel.Visible=false flightLogPanel.Visible=false
end)

sideBtns[6].MouseButton1Click:Connect(function()
	routesPanel.Visible = not routesPanel.Visible
	refreshRoutesPanel()
	staffPanel.Visible=false planePanel.Visible=false flightLogPanel.Visible=false
end)

trophyBtn.MouseButton1Click:Connect(function()
	achPanel.Visible = not achPanel.Visible
	refreshAchPanel()
	upgradePanel.Visible=false
end)

planeBtn.MouseButton1Click:Connect(function()
	upgradePanel.Visible = not upgradePanel.Visible
	refreshUpgradePanel()
	achPanel.Visible=false planePanel.Visible=false
end)

sideBtns[2].MouseButton1Click:Connect(function()
	planePanel.Visible = not planePanel.Visible
	staffPanel.Visible=false routesPanel.Visible=false flightLogPanel.Visible=false
end)

sendFlightBtn.MouseButton1Click:Connect(function()
	if gameData.flightRunning then addLog("A flight is already in the air!") return end
	if maintRunning or currentMaint then addLog("Plane needs maintenance first!") return end
	if #gameData.planes==0 then addLog("Buy a plane first!") return end
	if gameData.pilots==0 then addLog("Hire pilots first!") return end
	gameData.flightRunning = true
	gameData.flightTimer = 30
	gameData.currentRouteIncome = nil
	local p = gameData.planes[#gameData.planes]
	addLog(p.name.." is taking off!")
	sendFlightBtn.Text = "In flight..."
	sendFlightBtn.BackgroundColor3 = Color3.fromRGB(200,150,0)
	staffPanel.Visible = false
	currentFlightEntry = addFlightToBoard(p.name,"Short Route",30,p.passengers or 10,"Tel Aviv")
end)

-- GAME LOOP
RunService.Heartbeat:Connect(function(dt)
	autoSaveTimer = autoSaveTimer + dt
	if autoSaveTimer >= 60 then
		autoSaveTimer = 0
		saveData()
	end

	refreshTimer = refreshTimer - dt
	local mins = math.floor(refreshTimer/60)
	local secs = math.floor(refreshTimer%60)
	local timeStr = string.format("%02d:%02d",mins,secs)
	timerLbl.Text = "New staff in: "..timeStr
	if refreshTimer <= 0 then
		refreshStaff()
		addLog("New staff available!")
	end
	for _,c in ipairs(pilotCards) do
		if c and c.Parent then
			local ct = c:FindFirstChild("CardTimer")
			if ct then ct.Text = "New staff in: "..timeStr end
			local st = c:FindFirstChild("SlotTimer")
			if st then st.Text = timeStr end
		end
	end
	for _,c in ipairs(stewardCards) do
		if c and c.Parent then
			local ct = c:FindFirstChild("CardTimer")
			if ct then ct.Text = "New staff in: "..timeStr end
			local st = c:FindFirstChild("SlotTimer")
			if st then st.Text = timeStr end
		end
	end

	for i=#flightLog,1,-1 do
		local entry = flightLog[i]
		if entry.card and entry.card.Parent then
			if not entry.landed then
				local elapsed = tick()-entry.startTime
				local pct = math.min(1,elapsed/entry.duration)
				entry.progFill.Size = UDim2.new(pct,0,1,0)
			end
		end
	end

	if maintRunning then
		maintTimer = maintTimer - dt
		local mm = math.floor(maintTimer/60)
		local ss = math.floor(maintTimer%60)
		maintTimerLbl.Text = string.format("Done in: %02d:%02d",mm,ss)
		if maintTimer <= 0 then
			maintRunning = false
			currentMaint = nil
			maintPanel.Visible = false
			addLog("Repair complete! Ready to fly.")
			sendFlightBtn.Text = "Send Flight"
			sendFlightBtn.BackgroundColor3 = Color3.fromRGB(45,155,225)
		end
	end

	if gameData.flightRunning then
		gameData.flightTimer = gameData.flightTimer - dt
		if gameData.flightTimer <= 0 then
			gameData.flightRunning = false
			local p = gameData.planes[#gameData.planes]
			local salary = (gameData.pilots+gameData.stewards)*gameData.level
			local incomeBoostLvl = getUpgradeLevel("income_boost")
			local xpBoostLvl = getUpgradeLevel("xp_boost")
			local baseIncome = gameData.currentRouteIncome or p.earnings
			local finalIncome = math.floor(baseIncome*(1+incomeBoostLvl*0.10)) - salary
			gameData.currentRouteIncome = nil
			gameData.money = gameData.money + math.max(0,finalIncome)
			gameData.totalFlights = gameData.totalFlights + 1
			p.flights = (p.flights or 0) + 1
			showMoneyPop(math.max(0,finalIncome))

			if currentFlightEntry and currentFlightEntry.card and currentFlightEntry.card.Parent then
				task.delay(2,function()
					if currentFlightEntry and currentFlightEntry.card and currentFlightEntry.card.Parent then
						currentFlightEntry.card:Destroy()
						updateNoFlightsLabel()
					end
				end)
			end
			currentFlightEntry = nil

			if gameData.totalFlights >= gameData.nextMaintenanceAt then
				gameData.nextMaintenanceAt = gameData.totalFlights + math.random(3,8)
				triggerMaintenance(p.name)
			end

			local xpGain = math.floor(30*(1+xpBoostLvl*0.50))
			gameData.xp = gameData.xp + xpGain
			if gameData.xp >= gameData.xpNeeded and gameData.level < 50 then
				gameData.xp = gameData.xp - gameData.xpNeeded
				gameData.level = gameData.level+1
				gameData.xpNeeded = gameData.level*100
				addLog("Level up! Level "..gameData.level)
				refreshRoutesPanel()
			end

			addLog("Landed! +$"..formatMoney(math.max(0,finalIncome)))
			updateMissionProgress(math.max(0,finalIncome))
			checkAchievements()

			if not maintRunning and not currentMaint then
				sendFlightBtn.Text = "Send Flight"
				sendFlightBtn.BackgroundColor3 = Color3.fromRGB(45,155,225)
			end
			updateDisplay()
			saveData()
		end
	end
end)

generateDailyMissions()
updateDisplay()
checkDailyBonus()
refreshRoutesPanel()
addLog("Airline Empire loaded! ✓")
