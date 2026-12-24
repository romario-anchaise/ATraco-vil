--!strict
-- HERRAMIENTA DE DESARROLLO. Participantes simulados para probar la ronda con una sola persona en Studio.
-- Imitan lo que la partida usa de un Player (atributos, Character, Parent). No se mueven solos.
-- Se destruyen al terminar la ronda.
local Players = game:GetService("Players")

local DevBots = {}
local contador = 0

function DevBots.crear(modelo: Model): any
	contador += 1
	local archivable = modelo.Archivable
	modelo.Archivable = true
	local personaje = modelo:Clone()
	modelo.Archivable = archivable
	personaje.Name = "Bot" .. contador
	for nombre in personaje:GetAttributes() do
		personaje:SetAttribute(nombre, nil)
	end
	for _, d in personaje:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ForceField") then
			d:Destroy()
		end
	end
	-- El modelo puede estar quieto por el menú: el bot empieza con el movimiento normal.
	local humanoide, inicial = personaje:FindFirstChildOfClass("Humanoid"), game:GetService("StarterPlayer")
	if humanoide then
		humanoide.WalkSpeed = inicial.CharacterWalkSpeed
		humanoide.JumpHeight, humanoide.JumpPower = inicial.CharacterJumpHeight, inicial.CharacterJumpPower
	end
	personaje:PivotTo(modelo:GetPivot() + Vector3.new(contador % 4 * 4 + 4, 0, 4))
	personaje.Parent = workspace

	local atributos: { [string]: any } = {}
	local bot: any = { Name = personaje.Name, DisplayName = personaje.Name, UserId = -contador, Parent = Players, Character = personaje }
	function bot.GetAttribute(_: any, n: string): any
		return atributos[n]
	end
	function bot.SetAttribute(_: any, n: string, v: any)
		atributos[n] = v
	end
	function bot.Destroy(self: any)
		self.Parent = nil
		personaje:Destroy()
	end
	return bot
end

return DevBots
