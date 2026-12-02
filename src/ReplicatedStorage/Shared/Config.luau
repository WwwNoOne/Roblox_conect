--!strict
-- Constantes compartidas (ver game_designs/GDD.md).
-- Mejoras de la tienda (precios por nivel). Valores de prueba aprobados, no están en el GDD.
local Upgrades = table.freeze({
	Lamp = table.freeze({
		Name = "Luz potente",
		Order = 1,
		Prices = { 150 },
		-- Por nivel. No sube el alcance: SpotLight.Range tiene tope real de 120, así que sería invisible.
		BrightnessBonus = 1.5, -- sumado a LampBrightness
		AngleBonus = 5, -- grados sumados al cono
		HotspotScaleBonus = 0.2, -- fracción extra del radio del círculo
		HotspotBrightnessBonus = 0.5, -- sumado a LampHotspotBrightness
	}),
})

-- Partida (T03). TODOS son valores de prueba a calibrar en T08.
-- Etapas en orden: Fábrica -> Hospital -> Escuela -> Mansión -> Centro comercial (final), con una Parada entre cada
-- nivel. Map = carpeta en Workspace.Maps.
-- Kind "Level": se sale a explorar (puerta abierta). Kind "Parada": nadie sale; se vende/compra desde dentro.
-- Rediseño 2026-11-28 (GDD §2): sin cuota de tesoros. Se baja con la palanca de la cabina cuando se cumplen los objetivos
-- obligatorios del piso (generadores y, según la etapa, Part = bobina del ascensor, Terminal = hackeo); evacuar el último nivel gana.
-- ShortCircuit = true: al empezar la alerta se traba la puerta del ascensor hasta destrabarla (RepairStation o la propia puerta).
local Run = table.freeze({
	StartMoney = 0,
	EndScreenSeconds = 8, -- tiempo de la pantalla final antes de volver a la sala
	-- Vuelta al lobby al terminar (RunHandlers). Hoy el lobby está en este mismo lugar (nil): se vuelve a la sala. Cuando el lobby sea
	-- otra experiencia, poner aquí su PlaceId y los jugadores se teletransportan allí al terminar la partida.
	LobbyPlaceId = nil :: number?,
	TravelSeconds = 20, -- duración del viaje entre etapas
	-- Temporizador de cada nivel (solo en Kind "Level"). Al llegar a 0 la partida se pierde (decisión 2026-11-28; el GDD aún
	-- valora una salida de emergencia).
	LevelSeconds = 600, -- 10 minutos
	LevelWarnings = { 120, 60, 30, 10 }, -- avisos (segundos restantes)
	-- Al bajar, quien sigue vivo fuera del ascensor queda retenido y aparece encerrado en el siguiente piso (RescueService).
	-- true = se sube a bordo (comportamiento provisional anterior).
	BoardStragglers = false,
	-- Puerta del ascensor (ElevatorService, decisión 29/11): se abre sola al llegar a un nivel o a la Parada (no hay botón de
	-- salir). Al tirar de la palanca se cierra despacio; al cerrarse, los zombis que hayan quedado dentro mueren y se parte.
	-- En la Parada, quien siga fuera sube a bordo; en un nivel queda retenido (BoardStragglers).
	DoorOpenDelay = 1, -- s desde que llega el ascensor hasta que empieza a abrirse
	DoorOpenSeconds = 1.6,
	DoorCloseSeconds = 4, -- cierre lento tras la palanca
	DoorJamSeconds = 0.5, -- cortocircuito: la puerta se cierra de golpe
	DockLift = 0.05, -- studs que el ascensor queda sobre el acople: su suelo y el del mapa coinciden y parpadeaban (z-fighting)
	DepartPause = 0.8, -- s entre la puerta cerrada (mueren los zombis de dentro) y la partida
	Stages = table.freeze({
		-- 2026-11-28: el pantano (antiguo Level_2) se retiró por problemas de diseño y los niveles se renumeraron en orden. Su export
		-- queda en assets_build/exports/Pantano_retirado.rbxmx para rehacerlo más adelante.
		table.freeze({ Kind = "Level", Map = "Level_1" }), -- Fábrica
		table.freeze({ Kind = "Parada", Map = "Parada" }),
		table.freeze({ Kind = "Level", Map = "Level_2", Part = true }), -- Hospital
		table.freeze({ Kind = "Parada", Map = "Parada" }),
		table.freeze({ Kind = "Level", Map = "Level_3", Terminal = true, ShortCircuit = true }), -- Escuela
		table.freeze({ Kind = "Parada", Map = "Parada" }),
		table.freeze({ Kind = "Level", Map = "Level_4", Part = true, ShortCircuit = true }), -- Mansión
		table.freeze({ Kind = "Parada", Map = "Parada" }),
		table.freeze({ Kind = "Level", Map = "Level_5", Part = true, Terminal = true, ShortCircuit = true }), -- Centro comercial
		table.freeze({ Kind = "Parada", Map = "Parada" }),
		-- Último piso (decisión 29/11): reparar 10 generadores, matar al jefe y subir al ascensor; al cerrarse la puerta se gana.
		-- Generators fija cuántos hay y hacen falta todos; WaveScale reduce las oleadas (enemigos de los otros pisos, Waves.Pools).
		table.freeze({
			Kind = "Level", Map = "Level_6", Generators = 10, Boss = "Investigador_Corrupto", LevelSeconds = 900, WaveScale = 0.5,
			GeneratorLoot = "MunicionG", -- una caja grande de munición junto a cada generador (decisión 29/11)
		}), -- Unidad de Contención (final)
	}),
})

-- Parámetros de la herramienta de conectividad MapNav.
local MapNavigation = table.freeze({
	CenterHeight = 4,
	BodyRadius = 2.0,
	GridSpacing = 10,
})

-- Ambiente de cada nivel (LevelAtmosphere, cliente): se aplica mientras el mapa está cargado en Workspace.Maps y se restaura el del
-- lobby al salir. Siempre de noche y con niebla (Atmosphere). Los colores van en RGB 0-255.
local LevelAtmosphere = table.freeze({
	FadeSeconds = 2.5,
	Profiles = table.freeze({
		Level_1 = table.freeze({ -- fábrica subterránea: penumbra cálida, niebla de polvo
			ClockTime = 0,
			Brightness = 0,
			Ambient = { 44, 41, 38 },
			OutdoorAmbient = { 30, 30, 32 },
			EnvironmentDiffuseScale = 0.15,
			EnvironmentSpecularScale = 0.35,
			ExposureCompensation = 0.1,
			Density = 0.42,
			Offset = 0.05,
			Haze = 2.2,
			Glare = 0,
			Color = { 58, 54, 48 },
			Decay = { 40, 36, 30 },
			Tint = { 255, 240, 220 },
			Contrast = 0.12,
			Saturation = -0.1,
			BloomIntensity = 0.6,
			BloomSize = 30,
			BloomThreshold = 1.4,
		}),
		Level_6 = table.freeze({ -- unidad de contención: penumbra fría y clínica
			ClockTime = 0,
			Brightness = 0,
			Ambient = { 44, 41, 38 },
			OutdoorAmbient = { 30, 30, 32 },
			EnvironmentDiffuseScale = 0.15,
			EnvironmentSpecularScale = 0.35,
			ExposureCompensation = 0.1,
			Density = 0.42,
			Offset = 0.05,
			Haze = 2.2,
			Glare = 0,
			Color = { 46, 52, 58 },
			Decay = { 40, 36, 30 },
			Tint = { 225, 240, 255 },
			Contrast = 0.12,
			Saturation = -0.1,
			BloomIntensity = 0.6,
			BloomSize = 30,
			BloomThreshold = 1.4,
		}),
		Level_2 = table.freeze({ -- hospital: fluorescente frío, niebla gris azulada sobre la ciudad
			ClockTime = 0.5,
			Brightness = 0.6,
			Ambient = { 40, 44, 48 },
			OutdoorAmbient = { 52, 60, 72 },
			EnvironmentDiffuseScale = 0.2,
			EnvironmentSpecularScale = 0.4,
			ExposureCompensation = 0,
			Density = 0.46,
			Offset = 0.1,
			Haze = 2.4,
			Glare = 0.1,
			Color = { 84, 92, 104 },
			Decay = { 44, 50, 58 },
			Tint = { 220, 236, 240 },
			Contrast = 0.12,
			Saturation = -0.25,
			BloomIntensity = 0.7,
			BloomSize = 30,
			BloomThreshold = 1.3,
		}),
		Level_3 = table.freeze({ -- escuela: farolas sodio, niebla templada
			ClockTime = 23.5,
			Brightness = 0.8,
			Ambient = { 42, 38, 36 },
			OutdoorAmbient = { 60, 58, 70 },
			EnvironmentDiffuseScale = 0.2,
			EnvironmentSpecularScale = 0.35,
			ExposureCompensation = 0,
			Density = 0.42,
			Offset = 0.1,
			Haze = 2,
			Glare = 0.1,
			Color = { 96, 88, 84 },
			Decay = { 52, 46, 44 },
			Tint = { 240, 228, 214 },
			Contrast = 0.12,
			Saturation = -0.12,
			BloomIntensity = 0.7,
			BloomSize = 30,
			BloomThreshold = 1.3,
		}),
		Level_4 = table.freeze({ -- mansión: luna fría y niebla densa entre los setos
			ClockTime = 1,
			Brightness = 0.9,
			Ambient = { 34, 32, 40 },
			OutdoorAmbient = { 56, 64, 84 },
			EnvironmentDiffuseScale = 0.25,
			EnvironmentSpecularScale = 0.4,
			ExposureCompensation = 0,
			Density = 0.55,
			Offset = 0.15,
			Haze = 3,
			Glare = 0.2,
			Color = { 80, 86, 104 },
			Decay = { 40, 42, 56 },
			Tint = { 214, 220, 240 },
			Contrast = 0.16,
			Saturation = -0.2,
			BloomIntensity = 0.8,
			BloomSize = 34,
			BloomThreshold = 1.2,
		}),
		Level_5 = table.freeze({ -- centro comercial: neones de tiendas, niebla urbana anaranjada
			ClockTime = 0,
			Brightness = 0.5,
			Ambient = { 42, 40, 44 },
			OutdoorAmbient = { 60, 54, 58 },
			EnvironmentDiffuseScale = 0.2,
			EnvironmentSpecularScale = 0.5,
			ExposureCompensation = 0,
			Density = 0.44,
			Offset = 0.08,
			Haze = 2.6,
			Glare = 0.1,
			Color = { 104, 88, 80 },
			Decay = { 60, 46, 40 },
			Tint = { 244, 230, 224 },
			Contrast = 0.14,
			Saturation = -0.05,
			BloomIntensity = 0.9,
			BloomSize = 34,
			BloomThreshold = 1.1,
		}),
	}),
})

-- Preparación del mundo (LevelService). Los niveles son mapas fijos en Workspace.Maps (los carga Runs).
local Level = table.freeze({
	-- Carpetas de Workspace que se apartan a ServerStorage.Plantillas al arrancar (assets de pruebas, plantillas de criaturas...) para que
	-- no estorben ni se carguen en la partida.
	Stash = { "Assets", "Zona_Prueba", "LeadPipes", "Creatures" },
})

-- Objetivos del nivel (ObjectiveService): generadores que reparar y cajas fuertes que abrir. Valores de prueba (T08).
-- Generadores: van en los MachineSpawn del mapa. Repararlos = minijuego de calibración (fijar una aguja oscilante dentro de la franja,
-- Steps veces). Fallar suelta chispas, hace ruido y resta un paso. Hasta reparar Needed generadores el ascensor no puede bajar
-- (el temporizador del nivel sigue partiendo solo).
-- Cajas fuertes: van en los PuzzleSpawn cuyo Part padre empieza por "Cofre". Se abren con un dial de combinación (Steps números,
-- 0..Numbers-1): al pasar por el número correcto se oye un clic; se fija con Espacio. Al abrirse da monedas al fondo común (Coins).
local Objectives = table.freeze({
	UseDistance = 10, -- studs máx. para abrir el minijuego; a más de UseDistance + 4 se cierra solo
	Generator = table.freeze({
		Template = "Generator", -- Model opcional en GameAssets (contrato: Body, PromptAttachment, Screen, StatusLight, Fan, ExhaustPoint, SparkPoint); sin él se construye uno de piezas (Props)
		NeededByPlayers = { 2, 3, 3, 4, 4 }, -- generadores necesarios según el tamaño del grupo (1..5; GDD §3, valores de prueba)
		Spare = 1, -- generadores extra que aparecen (no hace falta repararlos todos; también iluminan su sector)
		Steps = 3, -- calibraciones correctas para repararlo
		Period = { 1.25, 1.05, 0.9 }, -- segundos que tarda la aguja en cruzar el medidor, por paso
		ZoneWidth = { 0.24, 0.18, 0.13 }, -- ancho de la franja válida (fracción del medidor), por paso
		Tolerance = 0.03, -- margen extra al validar (latencia)
		MaxClockSkew = 0.6, -- segundos de desfase aceptados en la marca de tiempo del cliente
		HitCooldown = 0.25,
		MissPenalty = 1, -- pasos que se pierden al fallar
		NoiseRadius = 70, -- ruido al fallar (T05: lo oirán las criaturas)
		RepairedNoiseRadius = 110,
		HoldSeconds = 0.3,
		-- Variantes de reparación (GDD §3): se reparten al azar entre los generadores del piso sin repetir mientras queden. El
		-- progreso de cada generador se conserva si se interrumpe la reparación. Reparto provisional (el GDD lo deja por definir).
		-- Decisión 29/11 (usuario): solo cables y calibración (barra en la franja); la palanca queda retirada.
		Variants = { "Calibration", "Wires" },
		-- Cables: conectar cada cable con la terminal de su color (orden de las terminales al azar). Error = chispazo y ruido.
		Wires = table.freeze({ Count = 4, WrongLockout = 1.0 }),
		-- Palanca: mantener para empujarla y restablecer el circuito. Cada RedEvery s hay una sobrecarga (aviso ámbar WarnSeconds antes,
		-- roja RedSeconds): si sigues empujando en rojo, chispazo, ruido y se pierde FailLoss del avance.
		Lever = table.freeze({
			Seconds = 4.5, -- segundos empujando para completarla
			RedEvery = { 1.1, 2.0 }, -- pausa entre sobrecargas
			RedSeconds = 0.8,
			WarnSeconds = 0.5,
			Grace = 0.15, -- margen de latencia al entrar en rojo
			FailLoss = 0.35,
			TickSeconds = 0.25, -- el cliente informa mientras empuja
		}),
	}),
	Safe = table.freeze({
		Template = "Safe", -- Model opcional en GameAssets (contrato: Body, Door [Model con Hinge], Dial, PromptAttachment, StatusLight, LootPoint)
		SpawnPrefix = "Cofre", -- PuzzleSpawn cuyo Part padre empieza por esto
		Numbers = 40,
		Steps = 3,
		MinGap = 6, -- distancia mínima entre números consecutivos de la combinación
		ProbesPerSecond = 14, -- límite de consultas del dial (cada número que se pasa)
		LockoutSeconds = 2.5, -- bloqueo tras fijar un número incorrecto
		NoiseRadius = 50,
		Coins = 40, -- monedas al fondo común al abrirla; además deja un suministro (Config.Loot.SafeSupplyPool)
		OpenSeconds = 1.6, -- duración de la animación de la puerta
		HoldSeconds = 0.3,
	}),
	-- Puertas con puzzle (atajos): persiana en el vano de cada PuzzleSpawn cuyo Part padre empieza por SpawnPrefix. Se abre con un
	-- panel de interruptores (uno a cada lado): cada palanca invierte su luz y las vecinas; hay que encenderlas todas. El vano se mide
	-- con rayos (jambas y dintel); el Part del marcador puede fijarlo con los atributos Width / Height (studs).
	Door = table.freeze({
		SpawnPrefix = "Puerta",
		Levers = 5,
		Scramble = 3, -- pulsaciones al azar desde la solución (siempre tiene solución en <= Scramble pulsaciones)
		MinPresses = 2, -- se vuelve a mezclar si se resuelve con menos (no puede pasar de Scramble)
		Budget = 10, -- pulsaciones antes del cortocircuito (se vuelve a mezclar y bloquea el panel)
		LockoutSeconds = 3,
		PressCooldown = 0.18,
		PressNoiseRadius = 30, -- cada palanca hace ruido
		ShortNoiseRadius = 80, -- el cortocircuito, mucho más
		OpenSeconds = 2.2, -- la persiana sube
		DefaultWidth = 10,
		DefaultHeight = 9,
		MaxJamb = 9, -- studs máx. del marcador a cada jamba al medir el vano
		HoldSeconds = 0.3,
	}),
	-- Sonidos (ids de la Creator Store; cámbialos aquí). Volumen por sonido.
	Sounds = table.freeze({
		GeneratorHum = { Id = "rbxassetid://85901761858902", Volume = 0.55 },
		Spark = { Id = "rbxassetid://9116279339", Volume = 0.8 },
		DialClick = { Id = "rbxassetid://127004816100960", Volume = 0.9 },
		DialTick = { Id = "rbxassetid://9080070218", Volume = 0.25 },
		Lock = { Id = "rbxassetid://92873453090584", Volume = 0.8 },
		Wrong = { Id = "rbxassetid://134343807114403", Volume = 0.5 },
		SafeOpen = { Id = "rbxassetid://9118837996", Volume = 0.9 },
		Pickup = { Id = "rbxassetid://76809333017046", Volume = 0.7 },
		Lever = { Id = "rbxassetid://92873453090584", Volume = 0.6 }, -- provisional: el de Lock
		Shutter = { Id = "rbxassetid://9118837996", Volume = 1 }, -- provisional: el de SafeOpen
	}),
})

-- Energía e iluminación por sectores (GDD §3 «Iluminación mixta»; SectorLighting.client). Cada generador colocado define un sector:
-- las luces del mapa pertenecen al generador más cercano. Sin reparar, el sector queda a oscuras salvo los circuitos principales
-- (una fracción de las luces, tenues e intermitentes). Al repararlo vuelve la luz normal. Con la energía requerida completa empieza
-- la alerta: las luces encendidas pasan a rojo hasta que el ascensor baja. Valores de prueba.
local Power = table.freeze({
	MainCircuitFraction = 0.3, -- fracción de luces de cada sector sin energía que siguen tenues (para orientarse)
	DimFactor = 0.3, -- brillo de esas luces respecto al original
	FlickerChance = 0.35, -- fracción de las luces tenues que además parpadean
	AlertColor = Color3.fromRGB(255, 38, 28),
	AlertPulseSeconds = 1.6, -- periodo del latido rojo de la alerta
	AlertPulseMin = 0.55, -- brillo mínimo del latido (fracción del original)
	AlertNotice = "¡ALERTA! Energía restablecida: vuelvan al ascensor",
})

-- Inventario rápido (GDD §3 «Inventario rápido», decisión 2026-11-28; Inventory + InventoryService + SurvivalHud). Cinco ranuras
-- fijas por categoría: 1 arma principal, 2 secundaria (pistola o cuerpo a cuerpo), 3 salud, 4-5 utilidades. Las teclas 1..5
-- SELECCIONAN la ranura (el objeto pasa a la mano: GameAssets/Items/<Model> o una pieza de color). Clic izquierdo (o tocar la ranura
-- ya elegida en móvil) USA el objeto; G lo suelta. Recoger un objeto con su categoría llena lo cambia por el que se lleva (cae al
-- suelo). La linterna NO ocupa ranura: es la tecla F (LampService).
local Inventory = table.freeze({
	Slots = table.freeze({
		table.freeze({ Category = "Primary", Label = "PRINCIPAL" }),
		table.freeze({ Category = "Secondary", Label = "SECUNDARIA" }),
		table.freeze({ Category = "Health", Label = "SALUD" }),
		table.freeze({ Category = "Utility", Label = "UTILIDAD" }),
		table.freeze({ Category = "Utility", Label = "UTILIDAD" }),
	}),
	UseCooldown = 0.4,
	DropDistance = 3, -- studs delante del jugador
	PickupDistance = 8, -- ProximityPrompt de los objetos en el suelo
	StartItems = { "Subfusil", "Bate", "Botiquin" }, -- decisión 29/11 (usuario): subfusil, bate y un botiquín (cada uno en su ranura)
	Items = table.freeze({
		Pistola = table.freeze({
			Name = "Pistola", Code = "PIS", Category = "Secondary", Model = "Pistola_LowPoly", Weapon = "Pistola", Droppable = false,
			Color = Color3.fromRGB(60, 60, 64),
		}),
		-- Armas compradas en la Parada (docs/sistema_armas.md §0): cargador lleno y reserva inicial; si la ranura está ocupada, la
		-- anterior cae al suelo.
		Subfusil = table.freeze({
			Name = "Subfusil MP5", Code = "SMG", Category = "Primary", Model = "MP5_LowPoly", Weapon = "Subfusil", Price = 220,
			Color = Color3.fromRGB(50, 52, 56),
		}),
		Escopeta = table.freeze({
			Name = "Escopeta de corredera", Code = "ESC", Category = "Primary", Model = "Escopeta_LowPoly", Weapon = "Escopeta", Price = 260,
			Color = Color3.fromRGB(110, 70, 40),
		}),
		Rifle = table.freeze({
			Name = "Rifle de asalto", Code = "RIF", Category = "Primary", Model = "Rifle_LowPoly", Weapon = "Rifle", Price = 300,
			Color = Color3.fromRGB(70, 74, 60),
		}),
		Cuchillo = table.freeze({
			Name = "Cuchillo", Code = "CUC", Category = "Secondary", Model = "Cuchillo_LowPoly", Weapon = "Cuchillo", Price = 60,
			Color = Color3.fromRGB(170, 175, 180),
		}),
		Bate = table.freeze({
			Name = "Bate", Code = "BTE", Category = "Secondary", Model = "Bate_LowPoly", Weapon = "Bate", Price = 90,
			Color = Color3.fromRGB(150, 105, 60),
		}),
		Machete = table.freeze({
			Name = "Machete", Code = "MCH", Category = "Secondary", Model = "Machete_LowPoly", Weapon = "Machete", Price = 140,
			Color = Color3.fromRGB(120, 125, 120),
		}),
		-- Munición universal (§7): no ocupa ranura; recupera Fill de la reserva máxima de UNA arma: la de la mano si es de fuego y no
		-- está llena, si no la del inventario con menos reserva (Weapons.AmmoTarget). Las cajas salen en el mapa; la recarga completa,
		-- solo en la tienda. Cada tamaño tiene su color, con contorno (Highlight) del mismo color: verde 15 %, azul 30 %, dorado 50 %.
		MunicionP = table.freeze({
			Name = "Munición (caja pequeña)", Code = "M15", Category = "Ammo", Fill = 0.15, Color = Color3.fromRGB(90, 200, 100), -- verde
			Model = "Municion_LowPoly", PickupSize = Vector3.new(0.7, 0.45, 0.5),
		}),
		MunicionM = table.freeze({
			Name = "Munición (caja mediana)", Code = "M30", Category = "Ammo", Fill = 0.30, Color = Color3.fromRGB(70, 150, 255), -- azul
			Model = "Municion_Mediana_LowPoly", PickupScale = 1.25, PickupSize = Vector3.new(1, 0.6, 0.7),
		}),
		MunicionG = table.freeze({
			Name = "Munición (caja grande)", Code = "M50", Category = "Ammo", Fill = 0.50, Color = Color3.fromRGB(255, 175, 40), -- dorado
			Model = "Municion_Grande_LowPoly", PickupScale = 1.5, PickupSize = Vector3.new(1.4, 0.8, 0.9),
		}),
		MunicionTienda = table.freeze({
			Name = "Recarga completa de munición", Code = "MUN", Category = "Ammo", Fill = 1, Price = 40, Color = Color3.fromRGB(200, 170, 90),
			Model = "Municion_Grande_LowPoly",
		}),
		Botiquin = table.freeze({
			Name = "Botiquín", Code = "MED", Category = "Health", Price = 80, Color = Color3.fromRGB(220, 60, 50),
			HealFraction = 0.6, UseSeconds = 3, NoiseRadius = 25, -- 3 s de aplicación con ruido leve
		}),
		Vendaje = table.freeze({
			Name = "Vendaje", Code = "VND", Category = "Health", Color = Color3.fromRGB(235, 225, 200), -- retirado (29/11): sin precio ni botín
			HealFraction = 0.25, UseSeconds = 1.2, NoiseRadius = 10, -- curación menor y rápida (valores de prueba)
		}),
		Bateria = table.freeze({ Name = "Batería de repuesto", Code = "BAT", Category = "Utility", Price = 40, Color = Color3.fromRGB(230, 200, 60) }),
		Adrenalina = table.freeze({
			Name = "Adrenalina", Code = "ADR", Category = "Utility", Price = 70, Color = Color3.fromRGB(240, 140, 40),
			FreeSprintSeconds = 8, -- estamina al 100 % y 8 s sin consumo
		}),
		Bobina = table.freeze({ Name = "Bobina del ascensor", Code = "BOB", Category = "Utility", Color = Color3.fromRGB(200, 120, 60) }), -- objetivo (Part)
		Senuelo = table.freeze({
			Name = "Señuelo sonoro", Code = "SEÑ", Category = "Utility", Price = 50, Color = Color3.fromRGB(150, 230, 120),
			Seconds = 10, NoiseRadius = 90, NoiseEvery = 1, ThrowSpeed = 55, -- arrojadizo: ruido durante 10 s
		}),
	}),
	HeldPose = table.freeze({ Raise = 80, PitchFollow = 0.6, Inward = 12 }), -- grados del brazo derecho con un objeto en la mano
})

-- Batería de la linterna (LampService): se gasta con la luz encendida; a 0 se apaga sola. La Batería de repuesto la llena.
local LampBattery = table.freeze({
	Seconds = 240, -- segundos de luz con la batería llena
	LowFraction = 0.2, -- por debajo, la ranura avisa en rojo
})

-- Monedas y suministros (LootService). Decisión 2026-11-28: el mapa ya no reparte monedas; las sueltan los enemigos al morir
-- (CoinsPerKill, oleadas T13) y se recogen al pasar cerca. Los suministros del mapa aparecen en los TreasureSpawn libres y se
-- recogen con E (ocupan su ranura).
local Loot = table.freeze({
	CoinsPerKill = 12, -- monedas que suelta un zombi básico (GDD §3, valor inicial)
	CoinRadius = 4.5, -- distancia de recogida automática
	SupplyCount = 2,
	-- Decisión 29/11 (usuario): la vida solo se recupera con el botiquín (sin regeneración ni vendajes).
	SupplyPool = { "Bateria", "Botiquin" },
	-- Decisión 2026-12-02: la munición del mapa ya no sale al azar; aparece junto a algunos generadores (uno por generador hasta
	-- repartirlas todas). No se aplica en las etapas con GeneratorLoot (último piso: caja grande junto a cada uno).
	GeneratorAmmo = table.freeze({
		Count = 4,
		Pool = { "MunicionP", "MunicionP", "MunicionM", "MunicionM", "MunicionG" },
	}),
	SafeSupplyPool = { "Botiquin", "Senuelo" }, -- una caja fuerte da monedas y uno de estos
})

-- Oleadas (WaveService + Enemies + EnemyAnimator; GDD §3 «Oleadas y dificultad», T13). Cada mapa tiene su grupo de enemigos
-- (Waves.Pools, bestiario de Codex: docs/bestiario.md). Las oleadas empiezan poco después de llegar al piso y alternan presión con ventanas de respiro. Aparecen en los
-- marcadores CreatureSpawn/PatrolN del mapa lejos de los jugadores y fuera de su vista. Valores de prueba.
-- Jefes (BossService; docs/investigador_corrupto.md). El jefe espera en Marcadores.BossSpawnAnchor.BossSpawn y despierta (clip
-- Intro, invulnerable mientras tanto) cuando alguien entra a AggroRadius del centro de la arena. Se mueve dentro de MoveRadius
-- alrededor de su punto de aparición. Daño recibido: zonas de daño de WeaponService (garra y obturadores = Armor; el núcleo =
-- WeakPoint, solo se puede tocar entre Reveal y Close del Pulso). Valores de prueba.
local Bosses = table.freeze({
	Investigador_Corrupto = table.freeze({
		Name = "INVESTIGADOR CORRUPTO",
		Health = 5000,
		HealthPerExtraPlayer = 0.6, -- +60 % de vida por cada jugador más
		WalkSpeed = 9,
		TurnSpeed = 2.5, -- rad/s
		MoveRadius = 18, -- BossArena.PivotRadius: la silueta no se sale del centro de la arena
		AggroRadius = 60,
		ThinkEvery = 0.2,
		Sweep = table.freeze({ Clip = "Attack", Range = 22, Width = 30, Damage = 30, Push = 45, Cooldown = 2.5, Color = Color3.fromRGB(255, 120, 60) }),
		Slam = table.freeze({ Clip = "Special", MaxRange = 30, Radius = 11, Damage = 45, Cooldown = 6, ClawOffset = Vector3.new(-7, 0, -9.6), Color = Color3.fromRGB(255, 60, 40) }),
		-- Pulso: onda alrededor del jefe; la cobertura (parapetos) la para. Abre el núcleo: StaggerDamage en el núcleo lo aturde.
		Pulse = table.freeze({ Clip = "Pulse", Radius = 45, Damage = 32, Cooldown = 11, StaggerDamage = 350, Color = Color3.fromRGB(255, 190, 80) }),
	}),
})

-- Objetivos del piso en grande al llegar (ObjectiveBriefing.client; decisión 2026-12-02).
local Briefing = table.freeze({
	Delay = 10, -- segundos tras llegar al nivel
	Seconds = 7, -- en pantalla antes de desvanecerse
})

-- Daño que reciben los jugadores de enemigos y jefes (WaveService/BossService.hurt). Decisión 2026-12-02 (usuario): cada golpe hace
-- menos del 2 % de la vida. Scale reduce todos los valores de daño de Waves/Bosses manteniendo sus diferencias (el golpe más fuerte,
-- 45, queda en 1,8) y MaxFraction es el tope por golpe, por si algún valor se sube más adelante.
local PlayerDamage = table.freeze({
	Scale = 0.04,
	MaxFraction = 0.019, -- de la vida máxima
})

-- Estadísticas base del enemigo de referencia (el zombi). Cada tipo de Waves.Enemies parte de aquí y cambia lo suyo.
local ZombieBase = {
	Template = "Pinza_Ferro", -- respaldo si un mapa no tiene grupo (el zombi prototipo se retiró el 29/11)
	Health = 100, -- enemigo básico de referencia (docs/sistema_armas.md §6)
	WalkSpeed = 9, -- sin ver a nadie
	ChaseSpeed = 15, -- persiguiendo (el jugador anda a ~16 y corre más: hay que moverse)
	Damage = 15,
	AttackRange = 4.5, -- studs entre raíces para empezar el golpe
	HitRange = 6, -- y para que el golpe conecte en el marcador Contact
	AttackCooldown = 1.3,
	ContactTime = 0.28, -- s desde el inicio del clip Attack hasta el impacto (marcador Contact)
	RepathEvery = 0.8,
	CorpseSeconds = 4, -- el cuerpo se deshace y desaparece
}
local function enemy(over: { [string]: any }): any
	local t = table.clone(ZombieBase)
	for k, v in over do
		t[k] = v
	end
	return table.freeze(t)
end

local Waves = table.freeze({
	Enabled = true,
	FirstDelay = 12, -- s desde que empieza el nivel hasta la primera oleada
	Calm = 25, -- s de respiro entre el final de una oleada y la siguiente
	MaxWaveSeconds = 120, -- una oleada que no se termina pasa a la siguiente igualmente
	BaseCount = 5, -- zombis de la primera oleada (1 jugador, primer nivel)
	PerWave = 2, -- + por cada oleada del mismo piso
	PerExtraPlayer = 3, -- + por cada jugador más
	PerLevel = 2, -- + por cada nivel de profundidad
	CountMultiplier = 1.2, -- decisión 29/11 (usuario): +20 % de enemigos por oleada
	MaxActive = 12, -- zombis vivos a la vez como máximo (rendimiento en móvil)
	SpawnEvery = 0.7, -- s entre apariciones dentro de una oleada
	MinSpawnDistance = 45, -- lejos de todos los jugadores…
	MaxSpawnDistance = 160, -- …pero no al otro lado del mapa
	Zombie = table.freeze(table.clone(ZombieBase)),
	HealthPerLevel = 0.1, -- +10 % de vida por cada nivel de profundidad
	-- Bestiario (docs/bestiario.md): plantilla de ServerStorage.GameAssets.Creatures -> estadísticas. Role es informativo.
	-- Special (clip Special; el efecto sale en el marcador Release, el aviso en el suelo se ve desde el inicio):
	--   Kind "Radius" (alrededor del enemigo) | "Strip" (franja delante, Length × Width) | "Summon" (pide Count refuerzos de Type).
	--   Trigger {min, max}: distancia al objetivo para empezar. Damage, Push (studs/s hacia fuera), Slow {factor, s},
	--   Sight (hace falta verle), StopAtCover (la franja se corta en la primera pared), SelfDestruct (muere al soltarlo, sin botín),
	--   Linger {Seconds, Tick, Damage} (el suelo queda dañino), Interrupt (daño recibido durante el aviso que lo cancela).
	-- Ranged: dentro de su franja y viendo al objetivo se queda quieto apuntando en vez de acercarse.
	-- Stalker: con alguien mirándole (Angle grados, con línea de visión) va a ×WatchedFactor de velocidad.
	Enemies = table.freeze({
		-- 1 · Fábrica
		Pinza_Ferro = enemy({ Role = "Duelista", Health = 130, WalkSpeed = 9, ChaseSpeed = 15, Damage = 18 }),
		Vigia_Baliza = enemy({
			Role = "Distancia", Ranged = true, Health = 80, WalkSpeed = 10, ChaseSpeed = 14, Damage = 10,
			Special = table.freeze({ Kind = "Strip", Trigger = { 10, 34 }, Length = 38, Width = 5, Damage = 16, Sight = true, StopAtCover = true, Cooldown = 7, Color = Color3.fromRGB(90, 230, 255) }),
		}),
		Bastion_Alarma = enemy({
			Role = "Tanque", Health = 280, WalkSpeed = 6, ChaseSpeed = 10, Damage = 26, AttackCooldown = 1.8, AttackRange = 5.5, HitRange = 7,
			Special = table.freeze({ Kind = "Radius", Trigger = { 0, 8 }, Radius = 11, Damage = 22, Push = 40, Cooldown = 6, Color = Color3.fromRGB(255, 70, 50) }),
		}),
		-- 2 · Hospital
		Paciente_Vendado = enemy({ Role = "Horda", Health = 90, WalkSpeed = 7, ChaseSpeed = 13, Damage = 13 }),
		Celador_Valvula = enemy({
			Role = "Distancia", Ranged = true, Health = 110, WalkSpeed = 7, ChaseSpeed = 11, Damage = 12,
			Special = table.freeze({ Kind = "Strip", Trigger = { 4, 16 }, Length = 18, Width = 8, Damage = 6, Slow = { 0.45, 2.5 }, Sight = true, StopAtCover = true, Cooldown = 7, Color = Color3.fromRGB(220, 235, 230) }),
		}),
		Bomba_Suero = enemy({
			Role = "Explosivo", Health = 60, WalkSpeed = 9, ChaseSpeed = 15, Damage = 8,
			Special = table.freeze({ Kind = "Radius", Trigger = { 0, 6 }, Radius = 11, Damage = 38, SelfDestruct = true, Cooldown = 0, Color = Color3.fromRGB(190, 110, 255) }),
		}),
		-- 3 · Escuela
		Titere_Tiza = enemy({ Role = "Horda", Health = 85, WalkSpeed = 9, ChaseSpeed = 14, Damage = 12 }),
		Timbre_Averiado = enemy({
			Role = "Área", Health = 120, WalkSpeed = 9, ChaseSpeed = 13, Damage = 10,
			Special = table.freeze({ Kind = "Radius", Trigger = { 0, 11 }, Radius = 15, Damage = 8, Push = 70, Cooldown = 8, Color = Color3.fromRGB(255, 220, 80) }),
		}),
		Garabato = enemy({ Role = "Corredor", Health = 65, WalkSpeed = 12, ChaseSpeed = 20, Damage = 10, AttackCooldown = 0.9 }),
		-- 4 · Mansión
		Topiario_Rosado = enemy({
			Role = "Control", Health = 120, WalkSpeed = 6, ChaseSpeed = 11, Damage = 12,
			Special = table.freeze({ Kind = "Strip", Trigger = { 3, 14 }, Length = 16, Width = 6, Damage = 6, Slow = { 0.4, 2.5 }, Cooldown = 8, Color = Color3.fromRGB(255, 120, 190) }),
		}),
		Custodio_Brasas = enemy({
			Role = "Élite", Health = 420, WalkSpeed = 6, ChaseSpeed = 9, Damage = 30, AttackCooldown = 2, AttackRange = 5.5, HitRange = 7,
			Special = table.freeze({ Kind = "Strip", Trigger = { 0, 12 }, Length = 15, Width = 7, Damage = 18, Linger = { Seconds = 4, Tick = 0.5, Damage = 6 }, Cooldown = 9, Color = Color3.fromRGB(255, 120, 30) }),
		}),
		Retrato_Hueco = enemy({
			Role = "Distancia", Ranged = true, Health = 100, WalkSpeed = 9, ChaseSpeed = 12, Damage = 12,
			Special = table.freeze({ Kind = "Strip", Trigger = { 10, 44 }, Length = 48, Width = 4, Damage = 22, Sight = true, StopAtCover = true, Cooldown = 7, Color = Color3.fromRGB(170, 120, 255) }),
		}),
		-- 5 · Centro comercial
		Maniqui_Escaparate = enemy({
			Role = "Acechador", Health = 110, WalkSpeed = 8, ChaseSpeed = 17, Damage = 20,
			Stalker = table.freeze({ Angle = 50, WatchedFactor = 0.2 }),
		}),
		Mascota_Promocional = enemy({ Role = "Corredor", Health = 80, WalkSpeed = 11, ChaseSpeed = 19, Damage = 12, AttackCooldown = 1 }),
		Megafono_Liquidacion = enemy({
			Role = "Invocador", Health = 140, WalkSpeed = 8, ChaseSpeed = 11, Damage = 10,
			Special = table.freeze({ Kind = "Summon", Trigger = { 0, 60 }, Type = "Mascota_Promocional", Count = 2, Interrupt = 30, Sight = true, Cooldown = 15, Color = Color3.fromRGB(255, 200, 60) }),
		}),
	}),
	-- Qué sale en cada mapa: Weight (probabilidad relativa), MinWave (desde qué oleada), MaxAlive (vivos a la vez de ese tipo).
	Pools = table.freeze({
		Level_1 = { { Type = "Pinza_Ferro", Weight = 7 }, { Type = "Vigia_Baliza", Weight = 1.5, MinWave = 2, MaxAlive = 2 }, { Type = "Bastion_Alarma", Weight = 1, MinWave = 3, MaxAlive = 1 } },
		Level_2 = { { Type = "Paciente_Vendado", Weight = 6 }, { Type = "Celador_Valvula", Weight = 1.5, MinWave = 2, MaxAlive = 2 }, { Type = "Bomba_Suero", Weight = 1.5, MaxAlive = 2 } },
		Level_3 = { { Type = "Titere_Tiza", Weight = 5 }, { Type = "Garabato", Weight = 2.5 }, { Type = "Timbre_Averiado", Weight = 1.5, MinWave = 2, MaxAlive = 2 } },
		Level_4 = { { Type = "Topiario_Rosado", Weight = 5, MaxAlive = 5 }, { Type = "Retrato_Hueco", Weight = 2, MaxAlive = 2 }, { Type = "Custodio_Brasas", Weight = 1, MinWave = 2, MaxAlive = 1 } },
		-- Último piso: un poco de todos los pisos anteriores (oleadas reducidas con Stages[].WaveScale).
		Level_6 = {
			{ Type = "Pinza_Ferro", Weight = 3 }, { Type = "Paciente_Vendado", Weight = 3 }, { Type = "Titere_Tiza", Weight = 3 },
			{ Type = "Topiario_Rosado", Weight = 2 }, { Type = "Mascota_Promocional", Weight = 2 }, { Type = "Garabato", Weight = 1.5 },
			{ Type = "Vigia_Baliza", Weight = 1, MaxAlive = 1 }, { Type = "Celador_Valvula", Weight = 1, MaxAlive = 1 },
			{ Type = "Bomba_Suero", Weight = 1, MaxAlive = 1 }, { Type = "Maniqui_Escaparate", Weight = 1, MaxAlive = 1 },
		},
		Level_5 = { { Type = "Mascota_Promocional", Weight = 4 }, { Type = "Maniqui_Escaparate", Weight = 3 }, { Type = "Megafono_Liquidacion", Weight = 1, MinWave = 2, MaxAlive = 1 } },
	}),
})

-- Armas (WeaponService + WeaponClient; GDD §3 «Combate armado», docs/sistema_armas.md). El cliente apunta con la cámara y dispara; el
-- servidor valida cadencia, munición y distancia y hace sus propios rayos desde la cabeza para el daño (Enemies.Damage).
-- Campos: Damage (por perdigón si Pellets > 1), FireInterval (s), Auto (mantener el clic), MagSize/ReserveStart/ReserveMax,
-- ReloadSeconds (por cartucho si ReloadPerShell), Spread (grados de cono a la cadera; × AimSpread apuntando), Falloff (daño pleno
-- hasta Start studs, baja hasta ×Min en End), Melee (sin munición: Range, Radius, MaxTargets, ContactTime = marcador Contact,
-- Knockback = studs de empuje).
-- Vista: HipOffset/AimOffset desde la cámara, Scale del modelo, RecoilKick (studs) y RecoilPitch (grados); HoldAngles (grados X, Y, Z)
-- gira el arma sobre la empuñadura (cuerpo a cuerpo: de horizontal a vertical).
-- Valores de prueba.
-- Sonidos de las armas: Sound de Workspace.sonidos.Armas/<arma> buscados por prefijo del nombre (Sfx; con varias variantes
-- _1, _2... se elige una al azar). Disparos y recargas: «Snake's Authentic Gun Sounds» (F8 Studios, uso comercial libre); cuerpo
-- a cuerpo: sonidos del usuario. Claves: Fire, Empty, MagOut, MagIn, Slide (fin de recarga), Cycle (palanca), Shell (cartucho),
-- Swing (golpe al aire), Hit (golpe que acierta).
local function gunSounds(prefix: string)
	return table.freeze({
		Fire = prefix .. "_Disparo",
		Empty = "Arma_Vacia",
		MagOut = prefix .. "_CargadorFuera",
		MagIn = prefix .. "_CargadorDentro",
		Slide = prefix .. "_Corredera",
	})
end
local Weapons = table.freeze({
	Pistola = table.freeze({
		Model = "Pistola_LowPoly", -- ServerStorage.GameAssets.Weapons (con ClipsEditables: Idle, Fire, Reload)
		Label = "PISTOLA",
		Damage = 34, -- zombi de 100: 3 al cuerpo, 2 a la cabeza
		FireInterval = 0.2, -- semiautomática: un clic, un disparo
		MagSize = 12,
		ReserveStart = 48,
		ReserveMax = 96,
		ReloadSeconds = 1.5, -- dura lo que el clip Reload
		Range = 300,
		NoiseRadius = 80,
		-- Vista en primera persona (offset desde la cámara, studs) y retroceso.
		HipOffset = Vector3.new(0.64, -0.63, -1.45), -- ajuste del usuario (28/11): +10 % a la derecha, +5 % abajo
		AimOffset = Vector3.new(0, 0, -1.2), -- con el botón derecho: centrada (la altura sale del marcador Aim)
		Scale = 0.44, -- la plantilla mide 2,2 studs; en la vista se reduce (ajuste del usuario: -20 %)
		RecoilKick = 0.09, -- studs hacia atrás por disparo
		RecoilPitch = 4, -- grados hacia arriba por disparo
		Sounds = gunSounds("Pistola"),
	}),
	Subfusil = table.freeze({
		Model = "MP5_LowPoly", -- clips Idle, Fire, Reload (MagazineOut, MagazineIn)
		Label = "SUBFUSIL",
		Damage = 22,
		FireInterval = 0.085, -- ~700 RPM
		Auto = true,
		MagSize = 30,
		ReserveStart = 90,
		ReserveMax = 240,
		ReloadSeconds = 1.9,
		Spread = 1.2,
		AimSpread = 0.35,
		Range = 220,
		NoiseRadius = 90,
		HipOffset = Vector3.new(0.58, -0.6, -1.4),
		AimOffset = Vector3.new(0, 0, -1.1),
		Scale = 0.3,
		RecoilKick = 0.05,
		RecoilPitch = 1.6,
		Sounds = gunSounds("Subfusil"),
	}),
	Escopeta = table.freeze({
		Model = "Escopeta_LowPoly", -- clips Idle, Fire, Cycle (CycleBeat), Reload (ReloadBeat: entra un cartucho)
		Label = "ESCOPETA",
		Damage = 20, -- por perdigón: 8 × 20 = 160 si entran todos
		Pellets = 8,
		Spread = 4.5,
		AimSpread = 0.8,
		Falloff = table.freeze({ Start = 15, End = 45, Min = 0.35 }),
		FireInterval = 0.85,
		CycleClip = "Cycle", -- tras Fire, la corredera
		MagSize = 8,
		ReserveStart = 24,
		ReserveMax = 48,
		ReloadSeconds = 0.6, -- por cartucho; disparar interrumpe la recarga
		ReloadPerShell = true,
		Range = 90,
		NoiseRadius = 110,
		HipOffset = Vector3.new(0.6, -0.66, -1.25),
		AimOffset = Vector3.new(0, 0, -0.95),
		Scale = 0.27,
		RecoilKick = 0.22,
		RecoilPitch = 8,
		Sounds = table.freeze({
			Fire = "Escopeta_Disparo",
			Empty = "Arma_Vacia",
			Cycle = "Escopeta_Palanca",
			Shell = "Escopeta_Cartucho",
		}),
	}),
	Cuchillo = table.freeze({
		Model = "Cuchillo_LowPoly", -- clips Idle, Slash (marcador Contact), Inspect
		Label = "CUCHILLO",
		Melee = true,
		Damage = 35,
		FireInterval = 0.45,
		Range = 6, -- studs desde la cabeza
		Radius = 2.5, -- tolerancia si el rayo no toca: enemigos a esta distancia del punto de golpe
		MaxTargets = 1,
		ContactTime = 0.25, -- s del clip Slash hasta el marcador Contact
		AttackClip = "Slash",
		NoiseRadius = 12,
		HipOffset = Vector3.new(0.55, -0.6, -1.2),
		HoldAngles = Vector3.new(75, 0, -12), -- grados sobre la empuñadura: el modelo viene tumbado hacia delante; así va vertical en la mano
		Scale = 0.36,
		RecoilKick = 0,
		RecoilPitch = 0,
		Sounds = table.freeze({ Swing = "Cuchillo_Aire", Hit = "Cuchillo_Golpe" }),
	}),
	Rifle = table.freeze({
		Model = "Rifle_LowPoly", -- clips Idle, Fire, Reload (MagazineOut, MagazineIn)
		Label = "RIFLE",
		Damage = 34, -- rifle de asalto equilibrado (§2)
		FireInterval = 0.1, -- 600 RPM
		Auto = true,
		MagSize = 30,
		ReserveStart = 60,
		ReserveMax = 180,
		ReloadSeconds = 2.0,
		Spread = 0.9,
		AimSpread = 0.25,
		Range = 300,
		NoiseRadius = 100,
		HipOffset = Vector3.new(0.58, -0.62, -1.35),
		AimOffset = Vector3.new(0, 0, -1.1),
		Scale = 0.27,
		RecoilKick = 0.07,
		RecoilPitch = 2.2,
		Sounds = gunSounds("Rifle"),
	}),
	Bate = table.freeze({
		Model = "Bate_LowPoly", -- clips Idle, Swing (marcador Contact), Inspect
		Label = "BATE",
		Melee = true,
		Damage = 55,
		FireInterval = 0.8, -- media
		Range = 7,
		Radius = 3,
		MaxTargets = 2,
		Knockback = 4, -- empuje: studs que retrocede el enemigo golpeado (y se tambalea 0,6 s)
		ContactTime = 0.31,
		AttackClip = "Swing",
		NoiseRadius = 18,
		HipOffset = Vector3.new(0.5, -0.62, -1.25),
		HoldAngles = Vector3.new(75, 0, -12), -- grados sobre la empuñadura: el modelo viene tumbado hacia delante; así va vertical en la mano
		Scale = 0.32,
		RecoilKick = 0,
		RecoilPitch = 0,
		Sounds = table.freeze({ Swing = "Bate_Aire", Hit = "Bate_Golpe" }),
	}),
	Machete = table.freeze({
		Model = "Machete_LowPoly", -- clips Idle, Slash (marcador Contact), Inspect
		Label = "MACHETE",
		Melee = true,
		Damage = 80,
		FireInterval = 0.55, -- rápida
		Range = 7,
		Radius = 3,
		MaxTargets = 3, -- daño múltiple
		ContactTime = 0.23,
		AttackClip = "Slash",
		NoiseRadius = 14,
		HipOffset = Vector3.new(0.55, -0.6, -1.2),
		HoldAngles = Vector3.new(75, 0, -12), -- grados sobre la empuñadura: el modelo viene tumbado hacia delante; así va vertical en la mano
		Scale = 0.3,
		RecoilKick = 0,
		RecoilPitch = 0,
		Sounds = table.freeze({ Swing = "Katana_Aire", Hit = "Hacha_Golpe" }), -- sin sonidos propios todavía
	}),
	-- Multiplicadores por zona (§5). La zona sale del atributo HitZone de la pieza o de su nombre (Head/Eye/Mouth, Arm/Hand, Leg/Foot).
	Zones = table.freeze({ Head = 2, WeakPoint = 2.5, Torso = 1, Arm = 0.85, Leg = 0.75, Armor = 0.35 }),
	AmmoIcon = "rbxassetid://95794518362848", -- bala blanca (bullet.png, generada con IA por el usuario)
	-- Brazos de la vista en primera persona. Decisión del usuario (29/11): bloques color piel (mano y antebrazo), iguales para
	-- todos. UseAvatar = true vuelve a las manos del avatar R15 a tamaño fijo (28/11).
	Arms = table.freeze({
		UseAvatar = false,
		Scale = 0.8, -- tamaño de los brazos de la vista, igual para todas las armas (0,44 / 0,55 de la pistola)
		Avatar = table.freeze({
			HandWidth = 0.3, -- ancho de la mano (a la escala 0,55 del arma; se ajusta con Scale)
			ForeWidth = 0.3,
			ForeLength = 1.5,
			-- Hacia dónde va cada codo desde la mano (espacio del arma: +X derecha, -Y abajo, +Z hacia la cámara) y giro de la mano
			-- sobre su antebrazo (grados).
			RightElbow = Vector3.new(0.5, -0.8, 1),
			LeftElbow = Vector3.new(-1, -0.75, 0.8),
			RightTwist = 0,
			LeftTwist = 45, -- la izquierda rodea la empuñadura
		}),
		Sleeve = Color3.fromRGB(224, 172, 135), -- antebrazo (piel)
		Glove = Color3.fromRGB(214, 160, 122), -- mano (piel, un tono más oscuro)
		Material = Enum.Material.SmoothPlastic,
		HandSize = Vector3.new(0.22, 0.26, 0.3),
		ForeSize = Vector3.new(0.26, 0.26, 1.6),
	}),
})

-- Cabina del ascensor (CabinService + ControlStationClient; GDD §6). La batería alimenta la Estación de Control, que tiene un solo
-- botón (decisión 2026-12-02): marcar al equipo el generador sin reparar más cercano al ascensor (GeneratorReveal.client). Uno a la
-- vez; el marcado dura hasta repararlo. Reparar un generador rellena la batería. Valores de prueba.
local Cabin = table.freeze({
	BatteryStart = 50, -- % al llegar a cada piso
	BatteryOnGenerator = 100, -- reparar un generador recarga la cabina hasta este % (decisión 2026-11-28: se llena)
	MinBattery = 1, -- por debajo, la estación está sin batería
	RevealCost = 25, -- % de batería por marcar un generador
	RevealColor = Color3.fromRGB(255, 190, 60),
	LeverHold = 1, -- segundos manteniendo E en la palanca de descenso
	RepairHold = 2, -- instalar la bobina
	UnjamHold = 3, -- destrabar las puertas (RepairStation o la puerta)
})

-- Rescate (RescueService; GDD §3 «Rescate de compañeros»). Quien queda fuera al bajar aparece encerrado en una celda del siguiente
-- piso jugable. Fuera, un panel de 4 colores: hay que introducir la secuencia que se ve dentro. Los de dentro pueden enviar una señal
-- que enciende en el panel el siguiente color (para jugar sin voz). Fallar hace ruido y reinicia.
local Rescue = table.freeze({
	CodeLength = 4,
	Colors = { "Rojo", "Verde", "Azul", "Amarillo" },
	SignalCooldown = 4,
	WrongNoiseRadius = 60,
	CellSize = Vector3.new(10, 9, 10),
	MinClearance = 7, -- studs libres alrededor del punto de respaldo
	MinElevatorDistance = 70,
	HoldPosition = Vector3.new(0, 900, 0), -- donde esperan los retenidos durante el viaje
})

local Economy = table.freeze({
	CarrySlots = 4, -- objetos que lleva cada jugador (1 por slot)
	-- Las ranuras del HUD (SurvivalHud) quedan ocultas hasta el inventario rápido de la fase 2 del GDD; los tesoros y la cuota se
	-- retiraron el 2026-11-28. DefaultGlyph: icono por defecto de una ranura.
	DefaultGlyph = "gauge",
	StationUseDistance = 14, -- studs máx. a la estación (validación de remotos)
	-- Mejoras del equipo (toda la tripulación). Los consumibles se venden según Inventory.Items[*].Price.
	Shop = table.freeze({ Lamp = Upgrades.Lamp }),
})

-- Sprint (SprintClient + StaminaService + MovementClient): mantener Shift (botón "Correr" en táctil) para correr gastando estamina.
-- La estamina es del servidor (atributos de jugador Stamina/StaminaMax/Sprinting/Exhausted). Si se vacía, no se puede correr hasta
-- recuperar ExhaustedUntil. Correr hace ruido: los enemigos te oyen desde Monster.NoiseRange. Sustituye al dash (eliminado).
-- Tensión buscada: correr (34) supera la persecución de los enemigos (26-29), pero solo ~7 s: hay que romper la línea de visión
-- y salir de su oído antes de quedarse sin estamina.
local Sprint = table.freeze({
	WalkSpeed = 16, -- velocidad al caminar (MovementController, ver Config.Movement)
	Key = Enum.KeyCode.LeftShift,
	PadKey = Enum.KeyCode.ButtonL3,
	Speed = 34, -- WalkSpeed al correr
	StaminaMax = 100,
	DrainPerSecond = 15, -- ~6,7 s de carrera continua
	RegenPerSecond = 12, -- recarga al no correr (~8 s de vacío a lleno)
	RegenDelay = 1.2, -- segundos sin correr antes de empezar a recuperar
	ExhaustedUntil = 30, -- tras vaciarse no se puede correr hasta llegar a esta estamina
	MinSpeed = 6, -- hay que moverse (studs/s) para gastar estamina
	StepSeconds = 0.1, -- paso de simulación del servidor
})


-- Primera persona fija (FirstPersonClient). Mira = puntito central; los paneles de ModalGuis liberan el cursor y CursorKey (mantener)
-- también (para clicar la interfaz en PC; en móvil se toca). CameraOffset empuja la cámara hacia delante del cuello (z negativo = delante).
local FirstPerson = table.freeze({
	CursorKey = Enum.KeyCode.LeftAlt,
	ModalGuis = table.freeze({ "Shop", "ControlStation", "RescuePanel" }),
	DotSize = 4,
	DotColor = Color3.fromRGB(235, 245, 255),
	DotTransparency = 0.15,
	-- CameraMotion coloca la cámara a la altura de los ojos y por delante de la cara (el modo primera persona de Roblox la deja en
	-- el centro de la cabeza y el cuello tapa la vista). CameraOffset queda a cero: la posición es solo de CameraMotion.
	CameraOffset = Vector3.zero,
	EyeUp = 0.18, -- studs por encima del centro de la cabeza
	EyeForward = 0.32, -- studs por delante del centro de la cabeza (sin salir de la caja de colisión del cuerpo)
})

-- Escala única del avatar (AvatarService): todos los personajes R15 se normalizan a estas escalas al aparecer, para que la altura
-- de los ojos, las puertas y los escondites sean iguales para todos. Se conservan ropa, colores y accesorios.
local Avatar = table.freeze({
	HeightScale = 1,
	WidthScale = 1,
	DepthScale = 1,
	HeadScale = 1,
	BodyTypeScale = 0,
	ProportionScale = 0,
})

-- Movimiento en tierra (MovementController + CameraMotion). Un solo dueño de WalkSpeed, del FOV y del CameraOffset.
-- Velocidades en studs/s: andar y correr salen de Config.Sprint (equilibrio con Monster.ChaseSpeed: te alcanzan andando, no corriendo).
local Movement = table.freeze({
	WalkSpeed = Sprint.WalkSpeed,
	SprintSpeed = Sprint.Speed,
	CrouchSpeed = 8,
	StartSpeedFactor = 0.45, -- al arrancar desde parado se parte de esta fracción de la velocidad objetivo (inercia)
	Accel = 45, -- studs/s² al ganar velocidad (de andar a correr en ~0,4 s)
	Decel = 60, -- studs/s² al perderla (soltar Shift, agacharse)
	BackwardFactor = 0.75, -- andar hacia atrás es más lento
	StrafeFactor = 0.9, -- y de lado
	SprintMinForward = 0.35, -- solo se corre hacia delante (producto escalar con la mirada)
	ExhaustedFactor = 0.85, -- agotado: se camina más lento
	LowHealthFraction = 0.25, -- por debajo de esta vida se cojea...
	LowHealthFactor = 0.88, -- ...a esta fracción de la velocidad
	SprintGrace = 0.4, -- s que el cliente corre antes de que el servidor confirme Sprinting (oculta la latencia)
	-- Agacharse (C / B del mando / botón táctil): más lento, cámara más baja y los enemigos te oyen a menos distancia.
	CrouchKey = Enum.KeyCode.C,
	CrouchPadKey = Enum.KeyCode.ButtonB,
	CrouchCameraDrop = 1.6, -- studs que baja la cámara
	CrouchHeadroom = 2.2, -- studs libres sobre la cabeza necesarios para levantarse
	CrouchIdleAnim = "", -- [PENDIENTE] animación propia de agachado en reposo (la del pack es de otro creador y Roblox la bloquea)
	CrouchWalkAnim = "", -- [PENDIENTE] andar agachado; vacío = se usa la de reposo
	-- Caídas: impacto = velocidad vertical al tocar suelo (studs/s).
	SoftLandSpeed = 22, -- por debajo no hay efecto de aterrizaje
	HardLandSpeed = 55, -- por encima: golpe seco, ralentización y animación de aterrizaje
	HardLandSlowSeconds = 0.7,
	HardLandSlowFactor = 0.45,
	LandAnim = "", -- [PENDIENTE] animación propia de aterrizaje fuerte (la del pack está bloqueada)
	-- Cámara (CameraMotion). Amplitudes en studs y grados; las zancadas marcan el ritmo del balanceo.
	FieldOfView = 70,
	SprintFovBonus = 7, -- proporcional a la velocidad real por encima de andar
	CrouchFovBonus = -4,
	BobVertical = 0.11, -- bajada de la cabeza en cada pisada (andando)
	BobLateral = 0.06, -- vaivén hacia la pierna de apoyo
	BobRoll = 0.55, -- grados
	BobPitch = 0.35, -- grados
	GaitBobScale = table.freeze({ Crouch = 0.6, Walk = 1, Sprint = 1.9 }),
	StrafeRoll = 1.6, -- grados de inclinación al moverse de lado
	LookRoll = 2.2, -- grados máx. de inclinación al girar rápido
	LandDip = 0.55, -- studs máx. que baja la cámara al aterrizar
	BreathAmplitude = 0.015, -- respiración en reposo
	BreathAmplitudeTired = 0.06, -- jadeo con la estamina baja
})

-- Sonido de movimiento (FootstepAudio). IDs verificados en Studio (2026-11-25). Cada superficie tiene variantes: nunca suena la
-- misma dos veces seguidas y cada pisada varía tono y volumen. Un BasePart puede forzar su superficie con el atributo
-- "Superficie" (p. ej. "Carpet" para una moqueta hecha con Fabric). Metal: SCP:CB, licencia CC BY-SA 3.0 (atribuir en créditos).
local function ids(...: number): { string }
	local list = {}
	for _, id in { ... } do
		table.insert(list, "rbxassetid://" .. id)
	end
	return table.freeze(list)
end
local Footsteps = table.freeze({
	Surfaces = table.freeze({
		Concrete = table.freeze({ Volume = 0.55, Sounds = ids(104345504554799, 70639393862430, 108290664490396, 96955798612091, 120195545352847, 78982375383648, 112000835797556, 106961831442199) }),
		Carpet = table.freeze({ Volume = 0.6, Sounds = ids(91882016473062, 111131620367547, 73343053773763, 123224557798023, 92103616531947, 73871404556766, 77619756895899, 131412978408311, 83766009140419, 114768473003662) }),
		Metal = table.freeze({ Volume = 0.5, Sounds = ids(139723537411614, 135890657963973, 134846179256941) }),
		Wood = table.freeze({ Volume = 0.6, Sounds = ids(116028889166618, 75982487060381, 92705710431057, 76286399907074) }),
		Water = table.freeze({ Volume = 0.5, Sounds = ids(9120582975, 9113361614) }),
		Grass = table.freeze({ Volume = 0.55, Sounds = ids(116195990169547, 134875177651982) }),
	}),
	Default = "Concrete",
	Materials = table.freeze({
		[Enum.Material.Fabric] = "Carpet",
		[Enum.Material.Carpet] = "Carpet",
		[Enum.Material.Metal] = "Metal",
		[Enum.Material.DiamondPlate] = "Metal",
		[Enum.Material.CorrodedMetal] = "Metal",
		[Enum.Material.Foil] = "Metal",
		[Enum.Material.Wood] = "Wood",
		[Enum.Material.WoodPlanks] = "Wood",
		[Enum.Material.Water] = "Water",
		[Enum.Material.Grass] = "Grass",
		[Enum.Material.LeafyGrass] = "Grass",
		[Enum.Material.Ground] = "Grass",
		[Enum.Material.Mud] = "Grass",
		[Enum.Material.Sand] = "Grass",
	} :: { [Enum.Material]: string }),
	-- Zancada (studs por pisada) y volumen/alcance según la forma de moverse.
	Gaits = table.freeze({
		Crouch = table.freeze({ Stride = 4, Volume = 0.3, Range = 22, Pitch = 0.95 }),
		Walk = table.freeze({ Stride = 7.5, Volume = 0.7, Range = 55, Pitch = 1 }),
		Sprint = table.freeze({ Stride = 11, Volume = 1, Range = 110, Pitch = 1.06 }),
	}),
	PitchJitter = 0.07,
	VolumeJitter = 0.12,
	MinSpeed = 1.5, -- por debajo no hay pasos
	OthersSprintRatio = 1.35, -- otro jugador corre si va a más de WalkSpeed x esto
	-- Oclusión: los pasos de otros tras una pared suenan apagados.
	OccludedVolume = 0.55,
	OccludedHighGain = -24,
	OccludedMidGain = -8,
	-- Otros sonidos
	Cloth = ids(9113468907, 9113534108), -- ropa al saltar, agacharse y levantarse
	BodyFall = ids(122835002033356), -- golpe del cuerpo en un aterrizaje fuerte
	Breathing = "rbxassetid://123035842146872", -- bucle de jadeo (volumen según el esfuerzo)
	BreathingMaxVolume = 0.45,
	Heartbeat = "rbxassetid://6202853067", -- bucle de latido con poca vida
	HeartbeatMaxVolume = 0.6,
	HeartbeatBelow = 0.35, -- fracción de vida a partir de la cual se oye
	-- Reverberación del espacio (solo pasos y ropa, no la música): se mide con rayos alrededor de la cámara.
	ReverbProbeSeconds = 0.4,
	ReverbProbeRange = 70,
})

-- Interfaz de supervivencia (SurvivalHud): vida, estamina, cuota y ranuras.
local Hud = table.freeze({
	LowHealth = 0.3, -- fracción: barra en rojo y viñeta
	StaminaHideAfter = 1.8, -- s con la estamina llena antes de ocultar su barra
	DamageTrailDelay = 0.45, -- s que espera el rastro blanco del daño antes de encogerse
	Glyphs = table.freeze({ report = "DOC", disk = "DAT", gauge = "EQP" }), -- respaldo en texto si no está la hoja de iconos de Codex
})

-- Zona segura (SafeZone.luau): el interior del Ascensor. Dentro no hay enemigos ni ataques y no se corre.
local SafeZone = table.freeze({
	PlanePad = 6, -- margen alrededor del interior del Ascensor vetado a los enemigos
})

-- Impacto y temblor de cámara (CameraFxClient). Impacto: sacudida corta + destello rojo cuando un enemigo te golpea (remoto PlayerHit).
-- Los ángulos son radianes de giro de la cámara (0,01 rad ~ 0,6 grados).
local CameraFx = table.freeze({
	ImpactSeconds = 0.55,
	ImpactAngle = 0.075, -- para un golpe de ImpactRefDamage; se escala con el daño recibido (0,6x a 1,5x)
	ImpactRefDamage = 50,
	ImpactFrequency = 24, -- oscilaciones/s
	FlashColor = Color3.fromRGB(190, 20, 20),
	FlashTransparency = 0.55, -- transparencia inicial del destello (0 = opaco); se desvanece sola
	FlashSeconds = 0.45,
})

-- Indicador del ascensor (ElevatorMarker.client): rombo con la distancia, o flecha al borde de la pantalla si está fuera de vista.
local ElevatorMarker = table.freeze({
	Color = Color3.fromRGB(255, 220, 120),
	HideWithin = 30, -- studs: se oculta al estar cerca del ascensor
	HeightOffset = 8, -- el rombo se dibuja unos studs por encima del centro del ascensor
	Margin = 48, -- píxeles de separación respecto al borde de la pantalla
})

-- Prefijos de nombre (sin distinguir mayúsculas) de los sonidos en Workspace.sonidos. Ver Shared/Sfx.
local Sfx = table.freeze({
	Impact = "Impacto", -- sonido del golpe de un enemigo (añadir un Sound cuyo nombre empiece por esto a Workspace.sonidos; opcional)
	-- Ascensor. Prefijos completos para no mezclar p. ej. Avanzar_1 con otros.
	ElevatorEnter = "entrar", -- un jugador entra por la puerta
	ElevatorExit = "Salir", -- un jugador sale por la puerta
	ElevatorStart = "Iniciar_partida", -- todos a bordo: parte hacia el primer nivel
	ElevatorAdvance = table.freeze({ "Avanzar_1", "Avanzar_2" }), -- viaje entre nivel y Parada (al azar)
	ElevatorDefeat = "Alarma_perdieron", -- cualquier derrota
	ElevatorArrive = "Cuando_llega_al_siguiente_nivel", -- el ascensor llega a un nivel o a la Parada
	PanelClick = "Panel_Click", -- botón del panel del ascensor
	-- Monedas y acierto de disparo (sonidos del usuario, 28/11).
	Coin = "coin2", -- recoger una moneda (LootService)
	Hit = "bullet_hit", -- el disparo acierta a un enemigo (WeaponClient)
})

-- Audio de partida (MusicClient): dos capas en bucle por contexto, buscadas por nombre en Workspace.sonidos (sin distinguir
-- mayúsculas). Decisión del usuario 29/11: pistas nuevas de Workspace.sonidos.Musica_background, todo a volumen muy bajo; se
-- retira «Acid Factory» de los niveles. Un Sound puede llevar el atributo MixGain (multiplica el volumen de su capa).
local Audio = table.freeze({
	Music = table.freeze({
		Lobby = "Lobby", -- fuera de partida (la antigua «Horror Atmosphere» queda como Lobby_Antiguo_HorrorAtmosphere)
		Descending = "Elevator Loop V2.02", -- el ascensor baja entre pisos
		Stopover = "Cozy Shop", -- en la Parada
		Levels = table.freeze({
			Level_1 = "Facility (Loop)",
			Level_2 = "Liminal Space",
			Level_3 = "Task Loop",
			Level_4 = "Facility (Loop)",
			Level_5 = "Liminal Space",
			Level_6 = "Task Loop",
		}),
		Volume = 0.1,
		FadeSeconds = 2.5, -- cruce entre pistas
	}),
	-- Capa de ambiente bajo la música (bucles cortos de zumbido).
	Ambience = table.freeze({
		Level = "Core loop sound",
		Stopover = "COD Zombies perk machine humming loop",
		Volume = 0.05,
	}),
	ElevatorVolume = 0.6,
	ElevatorRollOff = 160, -- studs: los efectos del ascensor se oyen dentro y cerca, no en todo el mapa
})

-- Armería de la Parada (Codex, Shared.Arsenal): 30 armas de fuego más en Config.Weapons y en el inventario (se compran en la tienda).
-- Decisión 2026-12-02 (usuario): la munición se acababa muy rápido; la reserva inicial y la máxima de todas las armas se multiplican
-- por AMMO_RESERVE_SCALE (+150 %). Los cargadores no cambian. Las cajas de munición llenan una fracción de ReserveMax, así que
-- también dan más.
local AMMO_RESERVE_SCALE = 2.5
do
	local Arsenal = require(script.Parent:WaitForChild("Arsenal")) :: any
	local w = table.clone(Weapons) :: any
	for id, def in Arsenal.Weapons do
		w[id] = def
	end
	for id, def in w do
		if type(def.ReserveMax) == "number" then
			local d = table.clone(def)
			d.ReserveStart = math.floor((d.ReserveStart or 0) * AMMO_RESERVE_SCALE + 0.5)
			d.ReserveMax = math.floor(d.ReserveMax * AMMO_RESERVE_SCALE + 0.5)
			w[id] = table.freeze(d)
		end
	end
	Weapons = table.freeze(w)
	local inv = table.clone(Inventory) :: any
	local items = table.clone(inv.Items)
	for id, def in Arsenal.Items do
		items[id] = def
	end
	inv.Items = table.freeze(items)
	Inventory = table.freeze(inv)
end

return table.freeze({
	Sprint = Sprint,
	ElevatorMarker = ElevatorMarker,
	CameraFx = CameraFx,
	SafeZone = SafeZone,
	Waves = Waves,
	Bosses = Bosses,
	Weapons = Weapons,
	PlayerDamage = PlayerDamage,
	Briefing = Briefing,
	FirstPerson = FirstPerson,
	Avatar = Avatar,
	Movement = Movement,
	Footsteps = Footsteps,
	Hud = Hud,
	Sfx = Sfx,
	Audio = Audio,
	HudUpdateInterval = 0.25, -- 4 Hz, muy por debajo del límite de 20 Hz

	MinPlayers = 1, -- pruebas; GDD: 2-4
	-- Abordaje en el lobby (BoardingService): la puerta está abierta, se entra andando y, con todos dentro, se cierra y arranca.
	Boarding = table.freeze({
		DoorSeconds = 1.6, -- lo que tarda la puerta en abrirse o cerrarse
		StartDelay = 1.5, -- pausa entre la puerta cerrada y el inicio de la partida
		PollInterval = 0.2, -- cada cuánto se mira quién está dentro de InteriorZone
		DoorwayClear = 2.5, -- studs: quien esté en el umbral al cerrar se mete dentro (no queda atrapado en la hoja)
	}),
	MaxPlayers = 4,
	RoomCodeLength = 4,

	LampRange = 110, -- alcance del cono; SpotLight.Range tiene tope real de 120
	LampAngle = 32, -- grados del cono; más cerrado que el círculo para que su borde duro quede tapado por el hotspot
	LampBrightness = 4,
	-- Hotspot: círculo de luz proyectado en la superficie iluminada (solo el jugador local, D3 simplificada).
	LampHotspotImage = "rbxassetid://114691884914775", -- gradiente radial; "" = respaldo de discos Neon
	LampHotspotHalfAngle = 17, -- grados; radio = distancia * tan(ángulo)
	LampHotspotMinRadius = 1.5,
	LampHotspotMaxRadius = 28,
	LampHotspotFlatTolerance = 0.6, -- studs de desvío tolerado en el borde del círculo antes de reducir su radio
	LampHotspotFlatToleranceScale = 0.18, -- la tolerancia crece con el radio (radio * esto)
	LampHotspotFitMinScale = 0.55, -- el ajuste nunca baja del 55 % del radio ideal
	LampHotspotFitSteps = 5, -- reducciones máximas (x0.8 cada una)
	LampHotspotOffset = 0.08, -- studs a lo largo de la normal del impacto
	LampHotspotBrightness = 2,
	LampHotspotColor = Color3.fromRGB(235, 245, 255),
	LampHotspotSmoothing = 18, -- mayor = sigue más rápido
	-- Solo calidad media/alta (QualityTier.Tier >= 2): rebote de luz en el impacto y haz volumétrico con motas.
	LampBounceRangeScale = 1.4, -- alcance del rebote = radio del círculo * esto
	LampBounceBrightness = 0.8,
	-- El haz (Beam) se veía como un rectángulo/trapecio plano al mirar a lo largo del cono: desactivado. Las motas se quedan.
	LampShaftEnabled = false,
	LampShaftTransparency = 0.9,
	LampShaftStartWidth = 0.4,
	LampMoteRate = 18, -- motas/s en el cono (0 = sin motas)
	LampHotspotSnapDistance = 25, -- salto mayor que esto = teletransporte, sin suavizar
	LampFillAngle = 120, -- luz de relleno corta y suave para iluminar el suelo cercano (ponla en 0 brillo para quitarla)
	LampFillRange = 14,
	LampFillBrightness = 1.6,
	-- Calidad baja (QualityTier.IsLow): se apagan las luces locales a más de esta distancia de la cámara.
	LightCullDistance = 170, -- calidad media/alta: luces locales más lejos que esto se apagan (el Nivel 2 tiene ~160 luces)
	LowQualityLightCullDistance = 100,
	LowQualityLightCullInterval = 0.5,
	LampOriginOffset = 0.4, -- studs por delante de la cabeza donde nace la luz (antes 1.2)
	LampToggleCooldown = 0.25,
	-- Aura tenue alrededor del jugador (solo la ve su cliente), para no quedar en negro total. Brillo 0 = desactivada.

	-- Nivel de calidad de efectos visuales (QualityTier, solo cliente). Niveles de Roblox 1-10 -> Tier 1 baja, 2 media, 3 alta.
	Quality = table.freeze({
		MediumFrom = 4, -- nivel >= 4 -> media
		HighFrom = 8, -- nivel >= 8 -> alta
		TouchMaxLevel = 5, -- en táctil nunca pasa de media
		AutoStartLevel = 7, -- nivel inicial cuando la calidad gráfica está en Automático
		SampleSeconds = 3, -- ventana de medición de FPS
		LowerBelowFps = 40, -- si el FPS medio baja de esto, baja un nivel
		RaiseAboveFps = 57, -- si se mantiene por encima durante RaiseHoldSeconds, sube un nivel
		RaiseHoldSeconds = 12,
		LowerHoldSeconds = 4,
	}),

	-- Pantalla de carga inicial (ReplicatedFirst/LoadingScreen): negra con un engranaje girando hasta precargar sonidos y mallas.
	Loading = table.freeze({
		MinSeconds = 1.5, -- tiempo mínimo en pantalla, para que no parpadee
		MaxSeconds = 90, -- tope: si algo no carga, se entra igual (incluye la generación del mundo)
		WorldText = "Generando el mundo...", -- texto mientras el servidor construye el nivel (atributo Workspace.WorldReady)
		FadeSeconds = 0.6,
		Text = "Cargando...",
		TravelText = "Viajando...", -- texto bajo el engranaje durante los viajes entre niveles (DescentFx)
	}),

	Run = Run,
	Economy = Economy,
	Level = Level,
	Objectives = Objectives,
	Power = Power,
	Inventory = Inventory,
	LampBattery = LampBattery,
	Loot = Loot,
	Cabin = Cabin,
	Rescue = Rescue,
	LevelAtmosphere = LevelAtmosphere,
	MapNavigation = MapNavigation,
	Upgrades = Upgrades,
})
