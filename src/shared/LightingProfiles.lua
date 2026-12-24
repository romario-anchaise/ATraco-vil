--!strict
-- Perfiles de los ajustes globales de Lighting. Los aplica cada cliente (StarterPlayerScripts.VistaLuz),
-- así quien está en el menú conserva su ambiente mientras otros juegan.
-- Todos los perfiles deben declarar las mismas propiedades: así ninguno hereda restos del anterior.
-- Menu reproduce los valores guardados en el lugar. Las luces locales viven dentro de cada mapa.
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local rgb = Color3.fromRGB

local Profiles: { [string]: { [string]: { [string]: any } } } = {
	Menu = {
		Lighting = {
			Ambient = rgb(76, 84, 100), OutdoorAmbient = rgb(110, 126, 154), Brightness = 8, ClockTime = 2,
			ExposureCompensation = 0.95, EnvironmentDiffuseScale = 0.3, EnvironmentSpecularScale = 0.25, ShadowSoftness = 0.2,
		},
		Atmosphere = { Density = 0.37, Offset = 0, Color = rgb(42, 66, 98), Decay = rgb(16, 28, 48), Glare = 0, Haze = 2 },
		Bloom = { Intensity = 0.45, Size = 28, Threshold = 1.9 },
		GranjaColor = { Brightness = 0, Contrast = 0, Saturation = -0.18, TintColor = rgb(248, 250, 246) },
		SunRays = { Enabled = true },
	},
	-- Noche azul con luna y faroles. Exposición contenida: la gallina blanca debe conservar sus facetas.
	Arena = {
		Lighting = {
			Ambient = rgb(74, 78, 104), OutdoorAmbient = rgb(84, 98, 142), Brightness = 4.5, ClockTime = 2,
			ExposureCompensation = 0.55, EnvironmentDiffuseScale = 0.3, EnvironmentSpecularScale = 0.1, ShadowSoftness = 0.2,
		},
		Atmosphere = { Density = 0.33, Offset = 0, Color = rgb(40, 62, 112), Decay = rgb(16, 28, 62), Glare = 0, Haze = 1.6 },
		Bloom = { Intensity = 0.3, Size = 22, Threshold = 2.2 },
		GranjaColor = { Brightness = 0, Contrast = 0.05, Saturation = -0.06, TintColor = rgb(250, 249, 250) },
		SunRays = { Enabled = false },
	},
	-- Misma noche, algo más baja, para que destaquen los focos de colores.
	ArenaFrenesi = {
		Lighting = {
			Ambient = rgb(68, 64, 98), OutdoorAmbient = rgb(74, 78, 128), Brightness = 3.6, ClockTime = 2,
			ExposureCompensation = 0.55, EnvironmentDiffuseScale = 0.3, EnvironmentSpecularScale = 0.1, ShadowSoftness = 0.2,
		},
		Atmosphere = { Density = 0.35, Offset = 0, Color = rgb(48, 48, 112), Decay = rgb(24, 20, 62), Glare = 0, Haze = 1.7 },
		Bloom = { Intensity = 0.4, Size = 24, Threshold = 2 },
		GranjaColor = { Brightness = 0, Contrast = 0.07, Saturation = 0, TintColor = rgb(252, 247, 252) },
		SunRays = { Enabled = false },
	},
}

-- Volcán: sombras azul oscuro y ámbar local. Bloom contenido para que cristales y lava conserven sus facetas.
Profiles.Volcan = {
	Lighting = {
		Ambient = rgb(84, 84, 122), OutdoorAmbient = rgb(98, 100, 150), Brightness = 3.6, ClockTime = 2,
		ExposureCompensation = 0.6, EnvironmentDiffuseScale = 0.25, EnvironmentSpecularScale = 0.1, ShadowSoftness = 0.25,
	},
	Atmosphere = { Density = 0.3, Offset = 0, Color = rgb(46, 52, 100), Decay = rgb(52, 26, 44), Glare = 0, Haze = 1.5 },
	Bloom = { Intensity = 0.35, Size = 20, Threshold = 2 },
	GranjaColor = { Brightness = 0, Contrast = 0.06, Saturation = 0.04, TintColor = rgb(252, 248, 252) },
	SunRays = { Enabled = false },
}
-- Pradera: noche azul suave, más clara que la granja para leer bien los caminos.
Profiles.Pradera = {
	Lighting = {
		Ambient = rgb(92, 100, 122), OutdoorAmbient = rgb(110, 128, 164), Brightness = 5, ClockTime = 2,
		ExposureCompensation = 0.6, EnvironmentDiffuseScale = 0.3, EnvironmentSpecularScale = 0.1, ShadowSoftness = 0.25,
	},
	Atmosphere = { Density = 0.32, Offset = 0, Color = rgb(44, 72, 124), Decay = rgb(18, 32, 66), Glare = 0, Haze = 1.6 },
	Bloom = { Intensity = 0.3, Size = 22, Threshold = 2.2 },
	GranjaColor = { Brightness = 0, Contrast = 0.04, Saturation = -0.04, TintColor = rgb(250, 250, 250) },
	SunRays = { Enabled = false },
}
Profiles.PraderaFrenesi = {
	Lighting = {
		Ambient = rgb(86, 80, 116), OutdoorAmbient = rgb(94, 96, 150), Brightness = 4, ClockTime = 2,
		ExposureCompensation = 0.6, EnvironmentDiffuseScale = 0.3, EnvironmentSpecularScale = 0.1, ShadowSoftness = 0.25,
	},
	Atmosphere = { Density = 0.33, Offset = 0, Color = rgb(56, 58, 122), Decay = rgb(28, 24, 66), Glare = 0, Haze = 1.7 },
	Bloom = { Intensity = 0.38, Size = 24, Threshold = 2 },
	GranjaColor = { Brightness = 0, Contrast = 0.06, Saturation = 0.02, TintColor = rgb(253, 247, 251) },
	SunRays = { Enabled = false },
}

local LightingProfiles = { Profiles = Profiles }

local enCurso: { Tween } = {}

-- segundos > 0 pasa al perfil con una transición; sin él, el cambio es inmediato.
function LightingProfiles.apply(name: string, segundos: number?)
	for _, tween in enCurso do
		tween:Cancel()
	end
	table.clear(enCurso)
	local profile = Profiles[name]
	if not profile then
		warn(`[LightingProfiles] No existe el perfil {name}; se usa Menu`)
		profile = Profiles.Menu
	end
	for target, props in profile do
		local inst: any = if target == "Lighting" then Lighting else Lighting:FindFirstChild(target)
		if inst then
			if segundos and segundos > 0 and props.Enabled == nil then
				local tween = TweenService:Create(inst, TweenInfo.new(segundos, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), props)
				table.insert(enCurso, tween)
				tween:Play()
				continue
			end
			for k, v in props do
				inst[k] = v
			end
		end
	end
end

return LightingProfiles
