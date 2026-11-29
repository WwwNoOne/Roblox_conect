--!strict
-- Armería de la Parada (Codex, docs/arsenal_referencias.md): 30 armas de fuego con rig de primera persona. Config las suma a
-- Config.Weapons y a Config.Inventory.Items. Los modelos están en ServerStorage.GameAssets.Weapons.Armas_<Familia> y los sonidos
-- en Workspace.sonidos.Armas.Arsenal_Referencias (Arsenal_<Clave>_Disparo / _Vacia / _CargadorFuera / _CargadorDentro / _Accion /
-- _Cartucho / _Ciclo).
-- Cada arma parte de la base de su familia (balance de docs/sistema_armas.md: zombi de referencia de 100 de vida) y cambia lo
-- suyo. Vista (Scale, HipOffset, AimOffset) y ReloadSeconds salen de los atributos de la plantilla. Valores de prueba.
local Arsenal = {}

type Def = { [string]: any }

local function sounds(key: string, kind: string?): Def
	local p = "Arsenal_" .. key .. "_"
	local s: Def = { Fire = p .. "Disparo", Empty = p .. "Vacia", Slide = p .. "Accion" }
	if kind == "shell" then
		s.Shell = p .. "Cartucho"
	else
		s.MagOut = p .. "CargadorFuera"
		s.MagIn = p .. "CargadorDentro"
	end
	if kind == "cycle" then
		s.Cycle = p .. "Ciclo"
	end
	return table.freeze(s)
end

-- Vista de la plantilla por familia (atributos ViewScale, HipX/Y/Z, AimZ).
local VIEW = {
	Pistola = { Scale = 0.4, Hip = Vector3.new(0.61, -0.59, -1.29), AimZ = -1.25 },
	Subfusil = { Scale = 0.31, Hip = Vector3.new(0.61, -0.6, -1.21), AimZ = -1.07 },
	Rifle = { Scale = 0.28, Hip = Vector3.new(0.61, -0.6, -1.21), AimZ = -1.07 },
	Bullpup = { Scale = 0.29, Hip = Vector3.new(0.61, -0.6, -1.21), AimZ = -1.07 },
	Escopeta = { Scale = 0.27, Hip = Vector3.new(0.61, -0.6, -1.21), AimZ = -1.07 },
	Apoyo = { Scale = 0.24, Hip = Vector3.new(0.67, -0.63, -1.18), AimZ = -1.07 },
	Precision = { Scale = 0.21, Hip = Vector3.new(0.72, -0.61, -1.12), AimZ = -1.07 },
}

-- Base por familia.
local BASE: { [string]: Def } = {
	Pistola = {
		Category = "Secondary", IconKey = "Pistola", Damage = 30, FireInterval = 0.2, MagSize = 12, ReserveStart = 48, ReserveMax = 96,
		Range = 260, NoiseRadius = 80, RecoilKick = 0.09, RecoilPitch = 4,
	},
	Subfusil = {
		Category = "Primary", IconKey = "Subfusil", Auto = true, Damage = 22, FireInterval = 0.08, MagSize = 30, ReserveStart = 90,
		ReserveMax = 240, Spread = 1.2, AimSpread = 0.35, Range = 200, NoiseRadius = 90, RecoilKick = 0.05, RecoilPitch = 1.6,
	},
	Rifle = {
		Category = "Primary", IconKey = "Rifle", Auto = true, Damage = 33, FireInterval = 0.09, MagSize = 30, ReserveStart = 60,
		ReserveMax = 180, Spread = 0.9, AimSpread = 0.25, Range = 300, NoiseRadius = 100, RecoilKick = 0.07, RecoilPitch = 2.2,
	},
	Bullpup = {
		Category = "Primary", IconKey = "Rifle", Auto = true, Damage = 33, FireInterval = 0.09, MagSize = 30, ReserveStart = 60,
		ReserveMax = 180, Spread = 0.9, AimSpread = 0.2, Range = 300, NoiseRadius = 100, RecoilKick = 0.06, RecoilPitch = 2,
	},
	Escopeta = {
		Category = "Primary", IconKey = "Escopeta", Damage = 18, Pellets = 8, Spread = 4.5, AimSpread = 0.8,
		Falloff = table.freeze({ Start = 15, End = 45, Min = 0.35 }), FireInterval = 0.4, MagSize = 8, ReserveStart = 24, ReserveMax = 48,
		Range = 90, NoiseRadius = 110, RecoilKick = 0.22, RecoilPitch = 8,
	},
	Apoyo = {
		Category = "Primary", IconKey = "Rifle", Auto = true, Damage = 30, FireInterval = 0.075, MagSize = 100, ReserveStart = 100,
		ReserveMax = 300, Spread = 1.8, AimSpread = 0.6, Range = 260, NoiseRadius = 130, RecoilKick = 0.06, RecoilPitch = 1.8,
	},
	Precision = {
		Category = "Primary", IconKey = "Rifle", Damage = 260, FireInterval = 1.6, MagSize = 3, ReserveStart = 9, ReserveMax = 24,
		Spread = 3, AimSpread = 0, Range = 500, NoiseRadius = 160, RecoilKick = 0.35, RecoilPitch = 14,
	},
}

-- Clave, nombre, familia, código del HUD, precio, recarga (s, del clip), descripción y lo que cambia de la base.
local LIST: { { any } } = {
	-- Pistolas (ranura secundaria)
	{ "BrowningBDA", "Browning BDA", "Pistola", "BDA", 110, 1.52, "Semiautomática fiable con cargador de 13.", { Damage = 30, FireInterval = 0.18, MagSize = 13, ReserveStart = 52, ReserveMax = 104 } },
	{ "ColtPython", "Colt Python", "Pistola", "PYT", 220, 2.15, "Revólver de seis tiros: lento, pero derriba de un par de disparos.", { Damage = 62, FireInterval = 0.5, MagSize = 6, ReserveStart = 24, ReserveMax = 48, NoiseRadius = 100, RecoilPitch = 9, RecoilKick = 0.14 } },
	{ "FNFiveSeven", "FN Five-seveN", "Pistola", "F57", 160, 1.52, "Cargador de 20 y cadencia alta; daño moderado.", { Damage = 26, FireInterval = 0.15, MagSize = 20, ReserveStart = 60, ReserveMax = 120 } },
	{ "HKP7", "HK P7", "Pistola", "P7", 120, 1.52, "Compacta y precisa, de ocho balas.", { Damage = 34, FireInterval = 0.2, MagSize = 8, ReserveStart = 40, ReserveMax = 80 } },
	{ "Colt2000", "Colt 2000", "Pistola", "C2K", 130, 1.52, "Quince balas para mantener a raya a la horda.", { Damage = 28, FireInterval = 0.17, MagSize = 15, ReserveStart = 60, ReserveMax = 105 } },
	{ "M1911", "1911", "Pistola", "M19", 150, 1.52, "Calibre grueso: ocho disparos contundentes.", { Damage = 42, FireInterval = 0.24, MagSize = 8, ReserveStart = 40, ReserveMax = 80, RecoilPitch = 5.5 } },
	{ "Gyrojet", "Gyrojet", "Pistola", "GYR", 190, 1.52, "Dispara cohetes diminutos: pocos tiros, mucho daño.", { Damage = 48, FireInterval = 0.4, MagSize = 6, ReserveStart = 30, ReserveMax = 60, NoiseRadius = 95 } },
	-- Subfusiles
	{ "NineA91", "9A-91", "Subfusil", "9A", 240, 1.66, "Subfusil de calibre pesado con cargador de 20.", { Damage = 26, FireInterval = 0.09, MagSize = 20, ReserveStart = 80, ReserveMax = 200 } },
	{ "SA80Compacta", "SA80 compacta", "Subfusil", "SAC", 250, 1.66, "Versión corta y manejable para pasillos.", { Damage = 24, FireInterval = 0.08 } },
	{ "P90", "FN P90", "Subfusil", "P90", 320, 2.18, "Cargador superior de 50: fuego continuo.", { Damage = 18, FireInterval = 0.067, MagSize = 50, ReserveStart = 150, ReserveMax = 300 } },
	{ "AR9", "AR9", "Subfusil", "AR9", 260, 1.66, "Carabina de 9 mm estable y precisa.", { Damage = 22, FireInterval = 0.075, MagSize = 32, ReserveStart = 96, ReserveMax = 256, Spread = 1 } },
	{ "MP5SD5", "MP5 SD5", "Subfusil", "SD5", 280, 1.66, "Integralmente silenciado: las criaturas apenas lo oyen.", { Damage = 21, FireInterval = 0.08, NoiseRadius = 35 } },
	-- Rifles
	{ "G36", "G36", "Rifle", "G36", 330, 1.93, "Rifle de asalto equilibrado con asa de transporte.", { Damage = 33, FireInterval = 0.09 } },
	{ "XM8", "XM8", "Rifle", "XM8", 340, 1.93, "Ligero y con visor réflex.", { Damage = 32, FireInterval = 0.085, AimSpread = 0.2 } },
	{ "SAR80", "SAR-80", "Rifle", "S80", 300, 1.93, "Rifle robusto y sencillo, algo más lento.", { Damage = 33, FireInterval = 0.1 } },
	{ "M4A1", "M4A1", "Rifle", "M4", 350, 1.93, "Carabina rápida y controlable.", { Damage = 32, FireInterval = 0.085 } },
	{ "AK47", "AK-47", "Rifle", "AK", 340, 1.93, "Golpea fuerte, pero se encabrita.", { Damage = 38, FireInterval = 0.1, Spread = 1.2, RecoilPitch = 2.8 } },
	{ "G36C", "G36C", "Rifle", "36C", 320, 1.93, "Versión compacta del G36: más cadencia, menos alcance.", { Damage = 30, FireInterval = 0.08, Spread = 1, Range = 240 } },
	{ "SCARL", "SCAR-L", "Rifle", "SCR", 370, 1.93, "Rifle moderno de gran precisión.", { Damage = 35, FireInterval = 0.095, AimSpread = 0.18 } },
	-- Bullpup
	{ "Groza", "Groza", "Bullpup", "GRZ", 360, 1.93, "Bullpup de calibre pesado y cargador de 20.", { Damage = 36, FireInterval = 0.1, MagSize = 20, ReserveStart = 60, ReserveMax = 160 } },
	{ "HKG11", "HK G11", "Bullpup", "G11", 420, 2.18, "Munición sin vaina: cadencia altísima y 45 balas.", { Damage = 28, FireInterval = 0.055, MagSize = 45, ReserveStart = 90, ReserveMax = 270 } },
	{ "SteyrAUG", "Steyr AUG", "Bullpup", "AUG", 380, 1.93, "Óptica integrada: muy precisa al apuntar.", { Damage = 33, FireInterval = 0.09, AimSpread = 0.12 } },
	{ "L85A2", "L85A2", "Bullpup", "L85", 360, 1.93, "Bullpup largo y estable.", { Damage = 34, FireInterval = 0.095 } },
	-- Escopetas
	{ "ACS", "ACS", "Escopeta", "ACS", 300, 1.93, "Escopeta de cargador: recarga rápida de golpe.", { Damage = 19, FireInterval = 0.5 } },
	{ "BenelliM4", "Benelli M4", "Escopeta", "BM4", 380, 0.76, "Semiautomática de tubo: se recarga cartucho a cartucho.", { Damage = 20, FireInterval = 0.3, MagSize = 7, ReserveStart = 28, ReserveMax = 56, ReloadPerShell = true } },
	{ "Striker12", "Striker 12", "Escopeta", "S12", 400, 2.4, "Tambor de 12 cartuchos.", { Damage = 17, FireInterval = 0.35, MagSize = 12, ReserveStart = 36, ReserveMax = 60 } },
	{ "Saiga12", "Saiga 12", "Escopeta", "SGA", 360, 1.93, "Escopeta semiautomática de cargador.", { Damage = 17, FireInterval = 0.3, ReserveStart = 32, ReserveMax = 64 } },
	{ "AA12", "AA-12", "Escopeta", "A12", 520, 2.4, "Escopeta automática con tambor de 20.", { Damage = 14, FireInterval = 0.2, Auto = true, MagSize = 20, ReserveStart = 40, ReserveMax = 80, RecoilKick = 0.16, RecoilPitch = 5 } },
	-- Apoyo y precisión
	{ "M249SAW", "M249 SAW", "Apoyo", "249", 580, 2.95, "Ametralladora ligera: 100 balas sin parar; recarga larga.", {} },
	{ "NTW20", "NTW-20", "Precision", "NTW", 650, 2.55, "Antimaterial de 20 mm: un disparo, un cadáver. Tres balas.", { CycleClip = "Cycle" } },
}

local weapons: { [string]: Def } = {}
local items: { [string]: Def } = {}
local order: { string } = {}

for _, row in LIST do
	local key, label, family, code, price, reload, desc, over = row[1], row[2], row[3], row[4], row[5], row[6], row[7], row[8]
	local d: Def = table.clone(BASE[family])
	local category, icon = d.Category, d.IconKey
	d.Category, d.IconKey = nil, nil
	for k, v in over do
		d[k] = v
	end
	local view = VIEW[family]
	d.Model = key .. "_LowPoly"
	d.Label = string.upper(label)
	d.ReloadSeconds = reload
	d.Scale = view.Scale
	d.HipOffset = view.Hip
	d.AimOffset = Vector3.new(0, 0, view.AimZ)
	d.Sounds = sounds(key, if d.ReloadPerShell then "shell" elseif d.CycleClip then "cycle" else nil)
	weapons[key] = table.freeze(d)
	items[key] = table.freeze({
		Name = label,
		Code = code,
		Category = category,
		Model = d.Model,
		Weapon = key,
		Price = price,
		Description = desc,
		IconKey = icon,
		Family = family,
	})
	table.insert(order, key)
end

Arsenal.Weapons = table.freeze(weapons)
Arsenal.Items = table.freeze(items)
Arsenal.Order = table.freeze(order)

return table.freeze(Arsenal)
