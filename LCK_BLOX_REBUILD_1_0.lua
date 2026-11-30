--[[
    LCK BLOX - REBUILD 1.0
    Base independente e modular para Blox Fruits.
    Interface: RedzLib V5
    Nota: teste no Delta/Roblox. Funcoes que dependem de mudancas do jogo
    devem ser revisadas quando a estrutura do Blox Fruits mudar.
]]

--============================================================
-- 1. SERVICOS E ESTADO
--============================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local State = {
    FarmNearest = false,
    FarmBoss = false,
    AutoHaki = false,
    AutoClick = false,
    EnemyESP = false,
    PlayerESP = false,
    NoClip = false,
    Fly = false,
    AntiAFK = false,
    WalkSpeed = 16,
    JumpPower = 50,
    FarmDistance = 18,
    SelectedWeapon = "Melee",
    SelectedEnemy = "Qualquer inimigo",
}

local Connections = {}
local function track(name, connection)
    if Connections[name] then
        pcall(function() Connections[name]:Disconnect() end)
    end
    Connections[name] = connection
end

local function character()
    return LocalPlayer.Character
end

local function getHumanoid(model)
    return model and model:FindFirstChildOfClass("Humanoid")
end

local function getRoot(model)
    if not model then return nil end
    return model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
end

local function alive(model)
    local hum, root = getHumanoid(model), getRoot(model)
    return model and model:IsA("Model") and hum and hum.Health > 0 and root
end

local function localRoot()
    return getRoot(character())
end

local function notify(title, message, duration)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = title or "LCK BLOX",
            Text = message or "",
            Duration = duration or 3
        })
    end)
end

--============================================================
-- 2. BUSCA DE INIMIGOS
--============================================================
local function enemyFolder()
    return workspace:FindFirstChild("Enemies")
end

local function isBoss(model)
    if model:GetAttribute("Boss") == true or model:GetAttribute("IsBoss") == true then return true end
    local name = string.lower(model.Name)
    local bossNames = {
        "gorilla king", "bobby", "the saw", "yeti", "mob leader", "vice admiral",
        "saber expert", "warden", "chief warden", "swan", "magma admiral",
        "fishman lord", "wysper", "thunder god", "cyborg", "ice admiral",
        "greybeard", "diamond", "jeremy", "don swan", "smoke admiral",
        "awakened ice admiral", "tide keeper", "darkbeard", "cursed captain",
        "order", "stone", "island empress", "kilo admiral", " captain elephant",
        "beautiful pirate", "longma", "cake queen", "rip_indra", "dough king",
        "soul reaper", "cake prince", "tyrant of the skies"
    }
    for _, bossName in ipairs(bossNames) do
        if name == bossName then return true end
    end
    return string.find(name, "boss", 1, true) ~= nil
end

local function findEnemy(query, bossOnly, maxDistance)
    local folder, root = enemyFolder(), localRoot()
    if not folder or not root then return nil end

    local best, bestDistance = nil, maxDistance or math.huge
    for _, model in ipairs(folder:GetChildren()) do
        if alive(model) then
            local matches = not query
                or query == "Qualquer inimigo"
                or string.find(string.lower(model.Name), string.lower(query), 1, true)
            if matches and (not bossOnly or isBoss(model)) then
                local distance = (getRoot(model).Position - root.Position).Magnitude
                if distance < bestDistance then
                    best, bestDistance = model, distance
                end
            end
        end
    end
    return best
end

--============================================================
-- 3. ARMAS E COMBATE
--============================================================
local function findWeapon()
    local char = character()
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    local function matches(tool)
        if not tool:IsA("Tool") then return false end
        if State.SelectedWeapon == "Qualquer arma" then return true end
        if State.SelectedWeapon == "Melee" then
            return tool.ToolTip == "Melee"
        elseif State.SelectedWeapon == "Sword" then
            return tool.ToolTip == "Sword"
        elseif State.SelectedWeapon == "Blox Fruit" then
            return tool.ToolTip == "Blox Fruit"
        elseif State.SelectedWeapon == "Gun" then
            return tool.ToolTip == "Gun"
        end
        return tool.Name == State.SelectedWeapon
    end

    if char then
        for _, tool in ipairs(char:GetChildren()) do
            if matches(tool) then return tool end
        end
    end
    if backpack then
        for _, tool in ipairs(backpack:GetChildren()) do
            if matches(tool) then return tool end
        end
    end
    return nil
end

local function equipWeapon()
    local hum = getHumanoid(character())
    local tool = findWeapon()
    if hum and tool and tool.Parent ~= character() then
        pcall(function() hum:EquipTool(tool) end)
    end
end

local function activateCombat()
    equipWeapon()
    local tool = findWeapon()
    if tool and tool.Parent == character() then
        pcall(function() tool:Activate() end)
    end
end

local function enableHaki()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local comm = remotes and remotes:FindFirstChild("CommF_")
    if comm then
        pcall(function() comm:InvokeServer("Buso") end)
    end
end

--============================================================
-- 4. FARM ENGINE
--============================================================
local function farmStep(bossOnly)
    local target = findEnemy(State.SelectedEnemy, bossOnly, 3500)
    local root = localRoot()
    if not target or not root then return end

    local targetRoot = getRoot(target)
    if not targetRoot then return end

    equipWeapon()
    if State.AutoHaki then enableHaki() end

    local offset = CFrame.new(0, State.FarmDistance, 0)
    pcall(function()
        root.CFrame = targetRoot.CFrame * offset
        root.AssemblyLinearVelocity = Vector3.zero
    end)

    -- O farm ataca automaticamente enquanto estiver ativo.
    activateCombat()
end

--============================================================
-- 5. ESP
--============================================================
local function clearESP(folderName)
    local folder = workspace:FindFirstChild(folderName)
    if folder then folder:Destroy() end
end

local function updateESP()
    clearESP("LCK_ESP_Enemies")
    clearESP("LCK_ESP_Players")

    if State.EnemyESP then
        local folder = Instance.new("Folder")
        folder.Name = "LCK_ESP_Enemies"
        folder.Parent = workspace
        local enemies = enemyFolder()
        if enemies then
            for _, model in ipairs(enemies:GetChildren()) do
                if alive(model) then
                    local h = Instance.new("Highlight")
                    h.Name = "LCK_EnemyHighlight"
                    h.FillColor = Color3.fromRGB(0, 145, 255)
                    h.OutlineColor = Color3.fromRGB(255, 255, 255)
                    h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    h.Adornee = model
                    h.Parent = folder
                end
            end
        end
    end

    if State.PlayerESP then
        local folder = Instance.new("Folder")
        folder.Name = "LCK_ESP_Players"
        folder.Parent = workspace
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character and alive(player.Character) then
                local h = Instance.new("Highlight")
                h.Name = "LCK_PlayerHighlight"
                h.FillColor = Color3.fromRGB(0, 220, 140)
                h.OutlineColor = Color3.fromRGB(255, 255, 255)
                h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                h.Adornee = player.Character
                h.Parent = folder
            end
        end
    end
end

--============================================================
-- 6. INTERFACE REDZLIB V5
--============================================================
local RedzSource = "https://raw.githubusercontent.com/XenTz-Z/RedzLibV5/main/Source.lua"
local redzlib = loadstring(game:HttpGet(RedzSource))()
local Window = redzlib:MakeWindow({
    Title = "LCK BLOX",
    SubTitle = "Blox Fruits | Rebuild 1.0",
    SaveFolder = "LCK_BLOX_REBUILD"
})

local Tabs = {
    Main = Window:MakeTab({"PRINCIPAL", "home"}),
    Farm = Window:MakeTab({"FARM", "swords"}),
    Combat = Window:MakeTab({"COMBATE", "swords"}),
    Player = Window:MakeTab({"JOGADOR", "user"}),
    Visual = Window:MakeTab({"VISUAL", "scan"}),
    Settings = Window:MakeTab({"CONFIGURAÇÕES", "settings"}),
}

Tabs.Main:AddParagraph({Title = "LCK BLOX", Text = "Base reconstruída com sistemas separados. Use as opções e teste cada função individualmente."})
Tabs.Main:AddButton({Name = "Recarregar personagem", Callback = function()
    pcall(function() LocalPlayer:LoadCharacter() end)
end})

Tabs.Farm:AddSection({"FARM AUTOMÁTICO"})
Tabs.Farm:AddToggle({Name = "Auto Farm Nearest", Default = false, Callback = function(v)
    State.FarmNearest = v
    if v then State.FarmBoss = false end
end})
Tabs.Farm:AddToggle({Name = "Auto Farm Boss", Default = false, Callback = function(v)
    State.FarmBoss = v
    if v then State.FarmNearest = false end
end})
Tabs.Farm:AddDropdown({Name = "Selecionar inimigo", Options = {"Qualquer inimigo"}, Default = "Qualquer inimigo", Callback = function(v)
    State.SelectedEnemy = v
end})
Tabs.Farm:AddSlider({Name = "Distância do farm", Min = 5, Max = 40, Increase = 1, Default = 18, Callback = function(v)
    State.FarmDistance = v
end})
Tabs.Farm:AddButton({Name = "Atualizar lista de inimigos", Callback = function()
    local names, seen = {"Qualquer inimigo"}, {}
    local folder = enemyFolder()
    if folder then
        for _, model in ipairs(folder:GetChildren()) do
            if alive(model) and not seen[model.Name] then
                seen[model.Name] = true
                table.insert(names, model.Name)
            end
        end
    end
    notify("LCK BLOX", tostring(#names - 1) .. " inimigos encontrados")
end})

Tabs.Combat:AddSection({"COMBATE"})
Tabs.Combat:AddDropdown({Name = "Tipo de arma", Options = {"Melee", "Sword", "Blox Fruit", "Gun", "Qualquer arma"}, Default = "Melee", Callback = function(v)
    State.SelectedWeapon = v
end})
Tabs.Combat:AddToggle({Name = "Auto Equip / Attack (manual)", Default = false, Callback = function(v)
    State.AutoClick = v
end})
Tabs.Combat:AddToggle({Name = "Auto Haki", Default = false, Callback = function(v)
    State.AutoHaki = v
end})
Tabs.Combat:AddButton({Name = "Equipar arma selecionada", Callback = equipWeapon})

Tabs.Player:AddSection({"MOVIMENTO"})
Tabs.Player:AddSlider({Name = "WalkSpeed", Min = 16, Max = 250, Increase = 1, Default = 16, Callback = function(v)
    State.WalkSpeed = v
    local hum = getHumanoid(character())
    if hum then hum.WalkSpeed = v end
end})
Tabs.Player:AddSlider({Name = "JumpPower", Min = 50, Max = 250, Increase = 1, Default = 50, Callback = function(v)
    State.JumpPower = v
    local hum = getHumanoid(character())
    if hum then
        hum.UseJumpPower = true
        hum.JumpPower = v
    end
end})
Tabs.Player:AddToggle({Name = "NoClip", Default = false, Callback = function(v)
    State.NoClip = v
end})
Tabs.Player:AddToggle({Name = "Anti-AFK", Default = false, Callback = function(v)
    State.AntiAFK = v
end})

Tabs.Visual:AddSection({"ESP"})
Tabs.Visual:AddToggle({Name = "Enemy ESP", Default = false, Callback = function(v)
    State.EnemyESP = v
    updateESP()
end})
Tabs.Visual:AddToggle({Name = "Player ESP", Default = false, Callback = function(v)
    State.PlayerESP = v
    updateESP()
end})

Tabs.Settings:AddParagraph({Title = "Informações", Text = "LCK BLOX Rebuild 1.0 | RedzLib V5 | Interface azul e preta"})
Tabs.Settings:AddButton({Name = "Limpar ESP", Callback = function()
    State.EnemyESP, State.PlayerESP = false, false
    updateESP()
end})

--============================================================
-- 7. BOTÃO FLUTUANTE LK
--============================================================
do
    local old = PlayerGui:FindFirstChild("LCK_FloatingButton")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "LCK_FloatingButton"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = PlayerGui

    local button = Instance.new("TextButton")
    button.Name = "LK"
    button.Size = UDim2.fromOffset(38, 38)
    button.Position = UDim2.new(0, 14, 0, 118)
    button.BackgroundColor3 = Color3.fromRGB(5, 8, 15)
    button.Text = "LK"
    button.TextColor3 = Color3.fromRGB(0, 160, 255)
    button.TextSize = 15
    button.Font = Enum.Font.GothamBold
    button.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = button
    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(0, 145, 255)
    stroke.Thickness = 1.5
    stroke.Parent = button

    local dragging, moved, dragStart, startPos = false, false, nil, nil
    button.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging, moved = true, false
            dragStart, startPos = input.Position, button.Position
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
            local delta = input.Position - dragStart
            if delta.Magnitude > 5 then moved = true end
            button.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)
    button.Activated:Connect(function()
        if moved then return end
        pcall(function()
            if Window.Toggle then Window:Toggle() else
                notify("LCK BLOX", "Use o controle de visibilidade da RedzLib.")
            end
        end)
    end)
end

--============================================================
-- 8. LOOPS CONTROLADOS
--============================================================
track("MainLoop", RunService.Heartbeat:Connect(function()
    local char = character()
    local hum = getHumanoid(char)
    if hum then
        if State.WalkSpeed and hum.WalkSpeed ~= State.WalkSpeed then
            hum.WalkSpeed = State.WalkSpeed
        end
        if State.JumpPower and hum.UseJumpPower and hum.JumpPower ~= State.JumpPower then
            hum.JumpPower = State.JumpPower
        end
        if State.NoClip then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then part.CanCollide = false end
            end
        end
    end

    if State.FarmNearest or State.FarmBoss then
        pcall(farmStep, State.FarmBoss)
    end
end))

task.spawn(function()
    while task.wait(1.5) do
        if State.EnemyESP or State.PlayerESP then
            pcall(updateESP)
        end
    end
end)

track("AntiAFK", LocalPlayer.Idled:Connect(function()
    if State.AntiAFK then
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end
end))

LocalPlayer.CharacterAdded:Connect(function(char)
    task.wait(1)
    local hum = getHumanoid(char)
    if hum then
        hum.WalkSpeed = State.WalkSpeed
        hum.UseJumpPower = true
        hum.JumpPower = State.JumpPower
    end
end)

notify("LCK BLOX", "Rebuild 1.0 carregado. Teste as funções individualmente.", 5)
