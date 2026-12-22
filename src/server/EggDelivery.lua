local Players = game:GetService("Players")

local EggDelivery = {}

function EggDelivery.start(map)
    local carrier
    local carriedEgg
    local deathConnection

    local function clearCarry()
        carrier = nil
        if deathConnection then
            deathConnection:Disconnect()
            deathConnection = nil
        end
        if carriedEgg then
            carriedEgg:Destroy()
            carriedEgg = nil
        end
    end

    local function showEgg()
        map.egg.Transparency = 0
        map.pickup.Enabled = true
    end

    local function nearbyCharacter(player, target, interaction)
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if root and humanoid and humanoid.Health > 0
            and (root.Position - target.Position).Magnitude <= interaction.MaxActivationDistance then
            return root, humanoid
        end
    end

    map.pickup.Triggered:Connect(function(player)
        local root, humanoid = nearbyCharacter(player, map.egg, map.pickup)
        if carrier or not root then
            return
        end

        carrier = player
        map.pickup.Enabled = false
        map.egg.Transparency = 1

        local visual = Instance.new("Part")
        visual.Name = "HuevoTransportado"
        visual.Size = map.egg.Size
        visual.Shape = map.egg.Shape
        visual.Color = map.egg.Color
        visual.CanCollide = false
        visual.CanTouch = false
        visual.CanQuery = false
        visual.Massless = true
        visual.CFrame = root.CFrame * CFrame.new(0, 0.25, -1.55)
        local weld = Instance.new("WeldConstraint")
        weld.Part0 = root
        weld.Part1 = visual
        weld.Parent = visual
        visual.Parent = player.Character
        carriedEgg = visual

        deathConnection = humanoid.Died:Connect(function()
            clearCarry()
            showEgg()
        end)
    end)

    map.delivery.Triggered:Connect(function(player)
        if carrier ~= player or not nearbyCharacter(player, map.bed, map.delivery) then
            return
        end
        clearCarry()
        map.score.Value += 1
        map.label.Text = ("Equipo: %d"):format(map.score.Value)
        showEgg()
    end)

    Players.PlayerRemoving:Connect(function(player)
        if carrier == player then
            clearCarry()
            showEgg()
        end
    end)
end

return EggDelivery
