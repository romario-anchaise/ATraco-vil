--!strict
-- Sonidos de la entrada del animal. El proyecto todavía no tiene audio propio: con Id vacío, el momento queda preparado y no suena.
-- Para activarlo, pon en Id un audio que la experiencia pueda usar ("rbxassetid://..."). Suena en el centro de la arena.
-- Segundos: duración orientativa del archivo.
return {
	Temblor = { Id = "", Volumen = 0.7, Segundos = 1.2, Descripcion = "Retumbo grave que crece" },
	Compuertas = { Id = "", Volumen = 0.7, Segundos = 0.8, Descripcion = "Compuertas pesadas de madera o piedra al deslizarse" },
	Ascenso = { Id = "", Volumen = 0.8, Segundos = 2.2, Descripcion = "Mecanismo de elevador: engranajes y crujidos" },
	Encaje = { Id = "", Volumen = 1, Segundos = 0.6, Descripcion = "Golpe seco y pesado al asentarse la plataforma" },
	Cadenas = { Id = "", Volumen = 0.8, Segundos = 1.8, Descripcion = "Cadenas que se tensan y corren por la polea" },
	Descenso = { Id = "", Volumen = 0.6, Segundos = 4, Descripcion = "Cadenas y mecanismo bajando, al terminar la ronda" },
	Gallina = { Id = "", Volumen = 0.9, Segundos = 1.5, Descripcion = "Cacareo y aleteo" },
	Tortuga = { Id = "", Volumen = 0.9, Segundos = 2, Descripcion = "Gruñido grave y lento, con brillo de cristal" },
	Vaca = { Id = "", Volumen = 0.9, Segundos = 1.8, Descripcion = "Mugido corto y campana" },
} :: { [string]: { Id: string, Volumen: number, Segundos: number, Descripcion: string } }
