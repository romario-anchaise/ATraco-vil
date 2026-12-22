local PrototypeMap = {}

function PrototypeMap.build()
    local scene = Instance.new("Folder")
    scene.Name = "AtracoGallinero"
    scene.Parent = workspace

    local spawn = workspace:WaitForChild("SpawnLocation")
    local origin = spawn.Position - Vector3.new(0, spawn.Size.Y / 2, 0)
    local function part(name, size, offset, color)
        local piece = Instance.new("Part")
        piece.Name = name
        piece.Size = size
        piece.Position = origin + offset
        piece.Color = Color3.fromRGB(table.unpack(color))
        piece.Anchored = true
        piece.Parent = scene
        return piece
    end

    local function prompt(parent, object, action)
        local interaction = Instance.new("ProximityPrompt")
        interaction.ObjectText = object
        interaction.ActionText = action
        interaction.KeyboardKeyCode = Enum.KeyCode.E
        interaction.MaxActivationDistance = 8
        interaction.RequiresLineOfSight = false
        interaction.Parent = parent
        return interaction
    end

    part("Nido", Vector3.new(4, 1, 4), Vector3.new(0, 0.5, -14), {177, 125, 64})
    local egg = part("HuevoComun", Vector3.new(1, 1.3, 1), Vector3.new(0, 1.65, -14), {255, 239, 199})
    egg.Shape = Enum.PartType.Ball
    egg.CanCollide = false
    local pickup = prompt(egg, "Huevo común", "Recoger")

    local bed = part("CajaCamioneta", Vector3.new(6, 1.5, 7), Vector3.new(19, 1.5, -14), {43, 112, 166})
    part("Cabina", Vector3.new(6, 4, 4), Vector3.new(19, 2.5, -19.5), {43, 112, 166})
    for _, x in {16, 22} do
        for _, z in {-12, -19} do
            local wheel = part("Rueda", Vector3.new(1, 2, 2), Vector3.new(x, 1, z), {42, 42, 42})
            wheel.Shape = Enum.PartType.Cylinder
        end
    end
    local delivery = prompt(bed, "Camioneta", "Entregar")

    local score = Instance.new("IntValue")
    score.Name = "PuntosEquipo"
    score.Parent = scene
    local board = Instance.new("BillboardGui")
    board.Size = UDim2.fromOffset(180, 38)
    board.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
    board.AlwaysOnTop = true
    board.MaxDistance = 80
    board.Parent = bed
    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundColor3 = Color3.fromRGB(24, 34, 44)
    label.TextColor3 = Color3.new(1, 1, 1)
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.Text = "Equipo: 0"
    label.Parent = board

    return {
        egg = egg,
        pickup = pickup,
        bed = bed,
        delivery = delivery,
        score = score,
        label = label,
    }
end

return PrototypeMap
