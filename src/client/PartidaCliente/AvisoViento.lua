--!strict
-- Indicador de viento: flecha con la dirección real respecto a la cámara y vetas en el aire durante el aviso y la
-- ráfaga. Solo aparece en mapas con viento y con el jugador dentro. No frena a nadie: eso lo decide el servidor.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local AvisoViento = {}
local jugador = Players.LocalPlayer

function AvisoViento.iniciar(estado: Configuration)
	local gui = Instance.new("ScreenGui")
	gui.Name = "AvisoViento"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 29
	gui.Enabled = false
	local marco = Instance.new("Frame")
	marco.Name = "Marco"
	marco.AnchorPoint = Vector2.new(0, 0.5)
	marco.Position = UDim2.new(0, 14, 0.56, 0)
	marco.Size = UDim2.fromOffset(196, 52)
	marco.BackgroundColor3 = Color3.fromRGB(24, 19, 16)
	marco.BackgroundTransparency = 0.25
	marco.Parent = gui
	local esquina = Instance.new("UICorner")
	esquina.CornerRadius = UDim.new(0, 10)
	esquina.Parent = marco
	local borde = Instance.new("UIStroke")
	borde.Thickness = 1.5
	borde.Parent = marco
	local function texto(nombre: string, pos: UDim2, tam: UDim2, puntos: number): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = nombre
		t.BackgroundTransparency = 1
		t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
		t.TextColor3 = Color3.fromRGB(246, 230, 200)
		t.Position, t.Size, t.TextSize = pos, tam, puntos
		t.Parent = marco
		return t
	end
	local flecha = texto("Flecha", UDim2.fromOffset(6, 6), UDim2.fromOffset(40, 40), 30)
	flecha.Text = "\u{2191}"
	local aviso = texto("Texto", UDim2.fromOffset(52, 0), UDim2.new(1, -58, 1, 0), 15)
	aviso.TextXAlignment = Enum.TextXAlignment.Left
	aviso.TextWrapped = true
	gui.Parent = jugador:WaitForChild("PlayerGui")

	-- Vetas: un solo emisor que acompaña a la cámara.
	local emisor = Instance.new("Part")
	emisor.Name = "VetasViento"
	emisor.Anchored, emisor.CanCollide, emisor.CanTouch, emisor.CanQuery = true, false, false, false
	emisor.Transparency = 1
	emisor.Size = Vector3.new(60, 14, 1)
	local vetas = Instance.new("ParticleEmitter")
	vetas.EmissionDirection = Enum.NormalId.Front
	vetas.Orientation = Enum.ParticleOrientation.VelocityParallel
	vetas.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	vetas.Color = ColorSequence.new(Color3.fromRGB(196, 214, 240))
	vetas.LightInfluence = 0.4
	vetas.Size = NumberSequence.new(0.35)
	vetas.Squash = NumberSequence.new(3)
	vetas.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) })
	vetas.Lifetime = NumberRange.new(1.4, 2)
	vetas.SpreadAngle = Vector2.new(4, 2)
	vetas.Rate = 0
	vetas.Parent = emisor
	emisor.Parent = workspace

	RunService.PreRender:Connect(function()
		local fase, direccion = estado:GetAttribute("VientoFase"), estado:GetAttribute("VientoDireccion")
		local camara = workspace.CurrentCamera
		local visible = jugador:GetAttribute("EnArena") == true and estado:GetAttribute("Fase") ~= "Intro" and typeof(direccion) == "Vector3" and (fase == "Aviso" or fase == "Rafaga")
		gui.Enabled = visible
		if not visible or not camara or typeof(direccion) ~= "Vector3" then
			vetas.Rate = 0
			return
		end
		local fuerte = fase == "Rafaga"
		local contra = jugador:GetAttribute("ContraViento") == true
		local quedan = math.max(0, ((estado:GetAttribute("VientoHasta") or 0) :: number) - workspace:GetServerTimeNow())
		aviso.Text = if contra then "Contra el viento:\nvas más despacio" elseif fuerte then "Ráfaga de viento" else `Viento en {math.ceil(quedan)} s`
		borde.Color = if contra then Color3.fromRGB(255, 132, 110) elseif fuerte then Color3.fromRGB(150, 196, 255) else Color3.fromRGB(255, 176, 64)
		flecha.TextColor3 = borde.Color
		local relativa = camara.CFrame:VectorToObjectSpace(direccion)
		flecha.Rotation = math.deg(math.atan2(relativa.X, -relativa.Z))
		vetas.Rate = if fuerte then 34 else 10
		vetas.Speed = if fuerte then NumberRange.new(40, 52) else NumberRange.new(18, 26)
		local foco = camara.CFrame.Position + camara.CFrame.LookVector * Vector3.new(18, 0, 18)
		emisor.CFrame = CFrame.lookAlong(foco - direccion * 32 + Vector3.yAxis * 1, direccion)
	end)
end

return AvisoViento
