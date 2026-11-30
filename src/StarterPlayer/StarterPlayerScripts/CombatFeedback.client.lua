-- Replicated combat hit feedback: floating damage numbers and local hit confirmation.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local feedbackEvent = ReplicatedStorage:WaitForChild("CombatFeedbackEvent")

local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "CombatFeedback"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 35
gui.Parent = playerGui

local hitConfirm = Instance.new("TextLabel")
hitConfirm.Name = "HitConfirm"
hitConfirm.AnchorPoint = Vector2.new(0.5, 0.5)
hitConfirm.Position = UDim2.fromScale(0.5, 0.43)
hitConfirm.Size = UDim2.fromOffset(120, 28)
hitConfirm.BackgroundTransparency = 1
hitConfirm.Text = "ACERTO"
hitConfirm.TextColor3 = Color3.fromRGB(255, 235, 178)
hitConfirm.TextStrokeColor3 = Color3.fromRGB(24, 28, 38)
hitConfirm.TextStrokeTransparency = 0.2
hitConfirm.TextTransparency = 1
hitConfirm.Font = Enum.Font.GothamBlack
hitConfirm.TextSize = 17
hitConfirm.Parent = gui

local confirmToken = 0
local function showHitConfirm()
    confirmToken += 1
    local token = confirmToken
    hitConfirm.TextTransparency = 0
    hitConfirm.TextStrokeTransparency = 0.2
    hitConfirm.Position = UDim2.fromScale(0.5, 0.43)
    local tween = TweenService:Create(hitConfirm, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Position = UDim2.fromScale(0.5, 0.39),
        TextTransparency = 1,
        TextStrokeTransparency = 1,
    })
    tween:Play()
    task.delay(0.47, function()
        if token == confirmToken then
            hitConfirm.TextTransparency = 1
        end
    end)
end

local function showDamage(target, damage, blocked, killed)
    if typeof(target) ~= "Instance" or not target:IsA("Model") or not target.Parent then
        return
    end
    local adornee = target:FindFirstChild("Head") or target:FindFirstChild("HumanoidRootPart")
    if not adornee or not adornee:IsA("BasePart") then
        return
    end

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "FloatingCombatDamage"
    billboard.Adornee = adornee
    billboard.AlwaysOnTop = true
    billboard.LightInfluence = 0
    billboard.Size = UDim2.fromOffset(120, 46)
    billboard.StudsOffsetWorldSpace = Vector3.new(math.random(-8, 8) / 10, 2.8, 0)
    billboard.Parent = playerGui

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.GothamBlack
    label.TextSize = killed and 19 or 17
    label.TextStrokeColor3 = Color3.fromRGB(18, 22, 31)
    label.TextStrokeTransparency = 0.12
    label.TextTransparency = 0
    local roundedDamage = math.floor(damage * 10 + 0.5) / 10
    if blocked then
        label.Text = "DEFESA  -" .. tostring(roundedDamage)
        label.TextColor3 = Color3.fromRGB(112, 190, 255)
    else
        label.Text = "-" .. tostring(roundedDamage)
        label.TextColor3 = Color3.fromRGB(255, 112, 112)
    end
    if killed then
        label.Text ..= "  KO"
        label.TextColor3 = Color3.fromRGB(255, 214, 116)
    end
    label.Parent = billboard

    local floatTween = TweenService:Create(billboard, TweenInfo.new(0.72, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        StudsOffsetWorldSpace = billboard.StudsOffsetWorldSpace + Vector3.new(0, 1.25, 0),
    })
    local fadeTween = TweenService:Create(label, TweenInfo.new(0.72, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
        TextTransparency = 1,
        TextStrokeTransparency = 1,
    })
    floatTween:Play()
    fadeTween:Play()
    Debris:AddItem(billboard, 0.8)
end

feedbackEvent.OnClientEvent:Connect(function(target, damage, blocked, killed, attackerUserId)
    if typeof(damage) ~= "number" then return end
    showDamage(target, damage, blocked == true, killed == true)
    if attackerUserId == player.UserId and not blocked then
        showHitConfirm()
    end
end)
