--!strict
-- Tienda de la Parada (diseño de Codex: ReplicatedStorage.Shared.TiendaParada, docs/tienda_ui.md). Se clona una vez en PlayerGui
-- con el nombre «Shop» (FirstPersonClient libera el cursor mientras está abierta). Dos composiciones en el mismo ScreenGui:
-- Canvas.Wide (horizontal) y Canvas.Compact (móvil vertical); se rellenan las dos y se muestra la que corresponde al tamaño.
--   * El catálogo sale de ShopState (ShopOpen / respuesta de RequestPurchase): pestañas Armas / Suministros / Mejoras y, en armas,
--     filtro Todas / Principal / Secundaria. Las fichas (descripción, código, icono, orden) vienen de TiendaParada.Catalog.
--   * La ficha muestra estadísticas de Config.Weapons y la vista 3D del modelo de ReplicatedStorage.WeaponModels.
--   * Comprar llama a RequestPurchase; el servidor valida fondos, distancia y ranura. X o el botón × cierran.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local shopOpen = remotes:WaitForChild("ShopOpen") :: RemoteEvent
local requestPurchase = remotes:WaitForChild("RequestPurchase") :: RemoteFunction
local player = Players.LocalPlayer

local Items = Config.Inventory.Items :: any
local WeaponDefs = Config.Weapons :: any

-- Colores de la plantilla (fila / pestaña seleccionada y normal).
local AMBER = Color3.fromRGB(239, 184, 107)
local MUTED = Color3.fromRGB(173, 184, 175)
local ROW_BG, ROW_BG_SEL = Color3.fromRGB(32, 43, 44), Color3.fromRGB(64, 53, 40)
local ROW_LINE, ROW_LINE_SEL = Color3.fromRGB(57, 73, 74), Color3.fromRGB(86, 63, 40)
local TAB_BG, TAB_BG_SEL = Color3.fromRGB(28, 38, 39), Color3.fromRGB(64, 53, 40)
local BAD = Color3.fromRGB(230, 120, 100)

local MESSAGES: { [string]: string } = {
	NOT_ENOUGH_MONEY = "Fondos insuficientes",
	NOT_AT_SHOP = "Acércate a la vendedora",
	NOT_AT_PARADA = "Solo en la Parada",
	AMMO_FULL = "Munición al máximo",
	ALREADY_OWNED = "Ya la llevas",
	MAX_LEVEL = "Nivel máximo",
	INVENTORY_FULL = "Inventario lleno",
	TOO_FAST = "Espera un momento",
}
local GROUP_LABEL: { [string]: string } = {
	Primary = "Principal",
	Secondary = "Secundaria",
	Ammo = "Munición",
	Health = "Salud",
	Utility = "Utilidad",
}

local template = Shared:WaitForChild("TiendaParada") :: ScreenGui
local gui = template:Clone()
gui.Name = "Shop"
gui.Enabled = false
gui.ResetOnSpawn = false
gui:SetAttribute("PreviewOnly", false)
local templates = gui:WaitForChild("Templates")
local catalogMeta = gui:WaitForChild("Catalog")
local icons = templates:WaitForChild("Icons")
local canvas = gui:WaitForChild("Canvas")

-- ===== Vistas (Wide / Compact) =====
type View = {
	root: Frame,
	rowTemplate: GuiObject,
	balance: TextLabel,
	tabs: Instance,
	filters: Instance,
	items: ScrollingFrame,
	count: TextLabel,
	empty: TextLabel?,
	equipped: Instance?,
	viewport: ViewportFrame,
	scene: Instance,
	camera: Camera,
	previewType: TextLabel?,
	sku: TextLabel?,
	emptyPreview: TextLabel?,
	detail: Instance,
	statsHeading: TextLabel?,
	purchase: Instance,
	asset: Model?,
	assetId: string?,
	assetRadius: number,
	assetCenter: Vector3,
	rows: { [string]: GuiObject },
}

local function find(inst: Instance, path: string): any
	local cur: Instance? = inst
	for part in string.gmatch(path, "[^%.]+") do
		cur = cur and cur:FindFirstChild(part)
	end
	return cur
end

local function makeView(root: Frame, rowTemplate: GuiObject): View
	local header = root:WaitForChild("Header")
	local catalog = root:WaitForChild("CatalogPanel")
	local showcase = root:WaitForChild("Showcase")
	local detail = root:WaitForChild("Detail")
	local viewport = showcase:WaitForChild("Preview") :: ViewportFrame
	-- Las Camera no se replican al cliente: la SceneCamera de la plantilla no llega y se crea aquí.
	local camera = viewport:FindFirstChild("SceneCamera") :: Camera?
	if not camera then
		local c = Instance.new("Camera")
		c.Name = "SceneCamera"
		c.FieldOfView = 30
		c.Parent = viewport
		camera = c
	end
	viewport.CurrentCamera = camera
	local scene = viewport:WaitForChild("Scene")
	local demo = scene:FindFirstChild("PreviewAsset")
	if demo then
		demo:Destroy()
	end
	local items = catalog:WaitForChild("Items") :: ScrollingFrame
	for _, c in items:GetChildren() do
		if c:IsA("GuiObject") and c:GetAttribute("Demo") == true then
			c:Destroy()
		end
	end
	return {
		root = root,
		rowTemplate = rowTemplate,
		balance = find(header, "Funds.Balance"),
		tabs = header:FindFirstChild("Tabs") or root:WaitForChild("Tabs"),
		filters = catalog:WaitForChild("Filters"),
		items = items,
		count = catalog:WaitForChild("Count") :: TextLabel,
		empty = catalog:FindFirstChild("EmptyCatalog") :: TextLabel?,
		equipped = catalog:FindFirstChild("Equipped"),
		viewport = viewport,
		scene = scene,
		camera = camera :: Camera,
		previewType = showcase:FindFirstChild("PreviewType") :: TextLabel?,
		sku = showcase:FindFirstChild("Sku") :: TextLabel?,
		emptyPreview = showcase:FindFirstChild("EmptyPreview") :: TextLabel?,
		detail = detail,
		statsHeading = detail:FindFirstChild("StatsHeading") :: TextLabel?,
		purchase = detail:FindFirstChild("Purchase") or root:WaitForChild("Purchase"),
		asset = nil,
		assetId = nil,
		assetRadius = 1,
		assetCenter = Vector3.zero,
		rows = {},
	}
end

local views: { View } = {
	makeView(canvas:WaitForChild("Wide") :: Frame, templates:WaitForChild("WideRow") :: GuiObject),
	makeView(canvas:WaitForChild("Compact") :: Frame, templates:WaitForChild("CompactRow") :: GuiObject),
}
gui.Parent = player:WaitForChild("PlayerGui")

-- ===== Estado =====
local state: Types.ShopState? = nil
local tab = "Weapons"
local filter = "All"
local selected: string? = nil
local busy = false
local status = { text = "", bad = false }

-- Ficha visual: TiendaParada.Catalog (Configuration por id) y, si no la hay, los campos del objeto (Description, IconKey de la
-- armería) en Config.Inventory.Items.
local function metaAttr(id: string, key: string): any
	local m = catalogMeta:FindFirstChild(id)
	local v = m and m:GetAttribute(key)
	if v == nil then
		local def = Items[id]
		v = def and def[key]
	end
	return v
end

local function tabOf(item: Types.ShopItem): string
	local def = Items[item.id]
	if def and def.Weapon then
		return "Weapons"
	elseif item.kind == "Upgrade" then
		return "Upgrades"
	end
	return "Supplies"
end

local function groupOf(item: Types.ShopItem): string?
	local def = Items[item.id]
	return def and def.Category
end

local function inventory(): { string }
	local raw = player:GetAttribute("Inventory")
	return if type(raw) == "string" then string.split(raw, ",") else {}
end

local function owned(id: string): boolean
	return table.find(inventory(), id) ~= nil
end

local function visibleItems(): { Types.ShopItem }
	local out: { Types.ShopItem } = {}
	if not state then
		return out
	end
	for _, item in state.items do
		if tabOf(item) == tab and (tab ~= "Weapons" or filter == "All" or groupOf(item) == filter) then
			table.insert(out, item)
		end
	end
	table.sort(out, function(a, b)
		local oa, ob = tonumber(metaAttr(a.id, "Order")) or 99, tonumber(metaAttr(b.id, "Order")) or 99
		if oa ~= ob then
			return oa < ob
		end
		return (a.price or 0) < (b.price or 0)
	end)
	return out
end

local function itemById(id: string?): Types.ShopItem?
	if not state or not id then
		return nil
	end
	for _, item in state.items do
		if item.id == id then
			return item
		end
	end
	return nil
end

local function displayName(item: Types.ShopItem): string
	local def = Items[item.id]
	return (def and def.Name) or item.name
end

-- ===== Iconos (siluetas de Templates.Icons) =====
local function placeIcon(slot: GuiObject, key: string?)
	local src = (key and icons:FindFirstChild(key)) or icons:FindFirstChild("Fallback")
	if not src or not src:IsA("GuiObject") then
		return
	end
	local icon = src:Clone()
	icon.Name = slot.Name
	icon.Position = slot.Position
	icon.Size = slot.Size
	icon.AnchorPoint = slot.AnchorPoint
	icon.LayoutOrder = slot.LayoutOrder
	icon.ZIndex = slot.ZIndex
	icon.Visible = true
	icon.Parent = slot.Parent
	slot:Destroy()
end

-- ===== Estilo de selección =====
local function strokeOf(g: Instance): UIStroke?
	local o = g:FindFirstChild("Outline")
	if o and o:IsA("UIStroke") then
		return o
	end
	return g:FindFirstChildOfClass("UIStroke")
end

local function styleToggle(button: Instance, on: boolean)
	if not button:IsA("GuiObject") then
		return
	end
	button:SetAttribute("Selected", on)
	button.BackgroundColor3 = if on then TAB_BG_SEL else TAB_BG
	local caption = button:FindFirstChild("Caption")
	if caption and caption:IsA("TextLabel") then
		caption.TextColor3 = if on then AMBER else MUTED
	end
	local underline = button:FindFirstChild("Underline")
	if underline and underline:IsA("GuiObject") then
		underline.Visible = on
	end
end

local function styleRow(row: GuiObject, on: boolean)
	row:SetAttribute("Selected", on)
	row.BackgroundColor3 = if on then ROW_BG_SEL else ROW_BG
	local s = strokeOf(row)
	if s then
		s.Color = if on then ROW_LINE_SEL else ROW_LINE
	end
	local ind = row:FindFirstChild("Indicator")
	if ind and ind:IsA("GuiObject") then
		ind.Visible = on
	end
	local price = row:FindFirstChild("Price")
	if price and price:IsA("TextLabel") then
		price.TextColor3 = if on then AMBER else MUTED
	end
end

-- ===== Vista 3D =====
local function setPreview(v: View, item: Types.ShopItem?)
	local id = item and item.id
	if id == v.assetId then
		return
	end
	v.assetId = id
	if v.asset then
		v.asset:Destroy()
		v.asset = nil
	end
	local def = item and Items[item.id]
	local models = ReplicatedStorage:FindFirstChild("WeaponModels")
	local src = def and def.Weapon and models and models:FindFirstChild(def.Weapon)
	if src and src:IsA("Model") then
		local m = src:Clone()
		for _, d in m:GetDescendants() do
			if d:IsA("Sound") or d:IsA("BaseScript") or (d:IsA("Folder") and d.Name == "ClipsEditables") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		m:PivotTo(CFrame.identity)
		local cf, size = m:GetBoundingBox()
		v.assetCenter = cf.Position
		v.assetRadius = math.max(size.Magnitude / 2, 0.2)
		m.Parent = v.scene
		v.asset = m
		-- El ViewportFrame no se redibuja cuando terminan de cargar las mallas: se vuelve a insertar el modelo un poco después.
		for _, delay in { 0.1, 0.6 } do
			task.delay(delay, function()
				if v.asset == m then
					m.Parent = nil
					m.Parent = v.scene
				end
			end)
		end
	end
	v.viewport.Visible = v.asset ~= nil
	if v.emptyPreview then
		v.emptyPreview.Visible = item ~= nil and v.asset == nil
	end
end

local spin = 0
RunService.RenderStepped:Connect(function(dt)
	if not gui.Enabled then
		return
	end
	spin += dt * 0.6
	for _, v in views do
		if v.asset then
			local fov = math.rad(v.camera.FieldOfView)
			local dist = v.assetRadius / math.sin(fov / 2) * 0.9
			-- De perfil (los modelos apuntan a -Z), con un vaivén lento en vez de girar entero.
			local dir = (CFrame.Angles(0, math.sin(spin) * 0.6, 0) * Vector3.new(1, 0.22, 0.3)).Unit
			v.camera.CFrame = CFrame.lookAt(v.assetCenter + dir * dist, v.assetCenter)
		end
	end
end)

-- ===== Ficha =====
type Stat = { label: string, value: string, frac: number }

local function statsOf(item: Types.ShopItem): { Stat }
	local def = Items[item.id]
	local w = def and def.Weapon and WeaponDefs[def.Weapon]
	if w then
		if w.Melee then
			return {
				{ label = "Daño", value = tostring(w.Damage), frac = w.Damage / 100 },
				{ label = "Alcance", value = string.format("%d studs", w.Range or 0), frac = (w.Range or 0) / 10 },
				{ label = "Objetivos", value = tostring(w.MaxTargets or 1), frac = (w.MaxTargets or 1) / 3 },
			}
		end
		local pellets = w.Pellets or 1
		return {
			{
				label = "Daño",
				value = if pellets > 1 then string.format("%d × %d", pellets, w.Damage) else tostring(w.Damage),
				frac = w.Damage * pellets / 160,
			},
			{ label = "Alcance", value = tostring(w.Range or 0), frac = (w.Range or 0) / 300 },
			{ label = "Cargador", value = tostring(w.MagSize or 0), frac = (w.MagSize or 0) / 30 },
		}
	elseif item.kind == "Upgrade" then
		return { { label = "Nivel", value = string.format("%d / %d", item.level, item.maxLevel), frac = item.level / math.max(item.maxLevel, 1) } }
	elseif def and def.Fill then
		return { { label = "Relleno", value = string.format("%d %%", math.floor(def.Fill * 100 + 0.5)), frac = def.Fill } }
	end
	return {}
end

local function previewTypeOf(item: Types.ShopItem): string
	local t = tabOf(item)
	if t == "Weapons" then
		return if groupOf(item) == "Primary" then "ARMA PRINCIPAL" else "ARMA SECUNDARIA"
	elseif t == "Upgrades" then
		return "MEJORA DE EQUIPO"
	end
	return "SUMINISTRO"
end

-- Precio, texto del botón y si se puede comprar.
local function offerOf(item: Types.ShopItem): (string, string, boolean)
	local money = if state then state.money else 0
	if item.kind == "Upgrade" and not item.price then
		return "MAX", "NIVEL MÁXIMO", false
	end
	local price = item.price or 0
	local def = Items[item.id]
	local priceText = string.format("$%d", price)
	if def and def.Weapon and owned(item.id) then
		return priceText, "EN TU INVENTARIO", false
	elseif busy then
		return priceText, "…", false
	elseif money < price then
		return priceText, "SIN FONDOS", false
	end
	return priceText, "COMPRAR", true
end

local function fillDetail(v: View, item: Types.ShopItem?)
	local detail = v.detail
	local name = detail:FindFirstChild("ItemName") :: TextLabel?
	local desc = detail:FindFirstChild("Description") :: TextLabel?
	if name then
		name.Text = if item then displayName(item) else ""
	end
	if desc then
		desc.Text = if item then (metaAttr(item.id, "Description") or "") else "Selecciona un artículo del catálogo."
	end
	if v.previewType then
		v.previewType.Text = if item then previewTypeOf(item) else ""
	end
	if v.sku then
		local def = item and Items[item.id]
		v.sku.Text = if item then (metaAttr(item.id, "Code") or (def and def.Code) or "") else ""
	end
	local stats = if item then statsOf(item) else {}
	local box = detail:FindFirstChild("Stats")
	for i = 1, 3 do
		local row = box and box:FindFirstChild("Stat" .. i)
		if row and row:IsA("GuiObject") then
			local s = stats[i]
			row.Visible = s ~= nil
			if s then
				row:SetAttribute("StatKey", s.label)
				local label = row:FindFirstChild("Label") :: TextLabel?
				local value = row:FindFirstChild("Value") :: TextLabel?
				local fill = find(row, "Track.Fill") :: Frame?
				if label then
					label.Text = s.label
				end
				if value then
					value.Text = s.value
				end
				if fill then
					fill.Size = UDim2.new(math.clamp(s.frac, 0.03, 1), 0, fill.Size.Y.Scale, fill.Size.Y.Offset)
				end
			end
		end
	end
	if v.statsHeading then
		v.statsHeading.Visible = #stats > 0
	end
	local price = v.purchase:FindFirstChild("Price") :: TextLabel?
	local buy = v.purchase:FindFirstChild("Buy") :: TextButton?
	local statusLabel = v.purchase:FindFirstChild("Status") :: TextLabel?
	local priceText, caption, can = "", "", false
	if item then
		priceText, caption, can = offerOf(item)
	end
	if price then
		price.Text = priceText
	end
	if buy then
		buy.Visible = item ~= nil
		buy.Active = can
		buy.AutoButtonColor = can
		buy.BackgroundTransparency = if can then 0 else 0.55
		buy:SetAttribute("ItemId", if item then item.id else "")
		local cap = buy:FindFirstChild("Caption") :: TextLabel?
		if cap then
			cap.Text = caption
		end
	end
	if statusLabel then
		statusLabel.Text = status.text
		statusLabel.TextColor3 = if status.bad then BAD else MUTED
	end
	setPreview(v, item)
end

-- ===== Catálogo =====
local function renderEquipped(v: View)
	local eq = v.equipped
	if not eq then
		return
	end
	local inv = inventory()
	local function nameOf(id: string?): string
		local def = if id and id ~= "" then Items[id] else nil
		return if def then def.Name else "Ranura libre"
	end
	local p = eq:FindFirstChild("Primary") :: TextLabel?
	local s = eq:FindFirstChild("Secondary") :: TextLabel?
	if p then
		p.Text = nameOf(inv[1])
	end
	if s then
		s.Text = nameOf(inv[2])
	end
	local icon = eq:FindFirstChild("Icon")
	local key = if inv[1] and inv[1] ~= "" then inv[1] else inv[2]
	if icon and icon:IsA("GuiObject") and key and icon:GetAttribute("IconKey") ~= key and icons:FindFirstChild(key) then
		placeIcon(icon, key)
	end
end

local function render()
	local list = visibleItems()
	local found = false
	for _, it in list do
		if it.id == selected then
			found = true
		end
	end
	if not found then
		selected = if list[1] then list[1].id else nil
	end
	for _, v in views do
		v.balance.Text = string.format("$%d", if state then state.money else 0)
		for _, b in v.tabs:GetChildren() do
			styleToggle(b, b.Name == tab)
		end
		if v.filters:IsA("GuiObject") then
			v.filters.Visible = tab == "Weapons"
		end
		for _, b in v.filters:GetChildren() do
			styleToggle(b, b.Name == filter)
		end
		-- Filas: se reutilizan por id.
		local keep: { [string]: boolean } = {}
		for i, item in list do
			keep[item.id] = true
			local row = v.rows[item.id]
			if not row then
				local r = v.rowTemplate:Clone()
				r.Name = item.id
				r.Visible = true
				r:SetAttribute("Demo", false)
				r:SetAttribute("ItemId", item.id)
				local slot = r:FindFirstChild("Icon")
				if slot and slot:IsA("GuiObject") then
					placeIcon(slot, metaAttr(item.id, "IconKey") or item.id)
				end
				if r:IsA("GuiButton") then
					local id = item.id
					r.Activated:Connect(function()
						selected = id
						status = { text = "", bad = false }
						render()
					end)
				end
				r.Parent = v.items
				v.rows[item.id] = r
				row = r
			end
			local rr = row :: GuiObject
			rr.LayoutOrder = i
			local nameLabel = rr:FindFirstChild("ItemName") :: TextLabel?
			local kind = rr:FindFirstChild("Kind") :: TextLabel?
			local price = rr:FindFirstChild("Price") :: TextLabel?
			if nameLabel then
				nameLabel.Text = displayName(item)
			end
			if kind then
				kind.Text = if item.kind == "Upgrade"
					then string.format("Nivel %d/%d", item.level, item.maxLevel)
					else (GROUP_LABEL[groupOf(item) or ""] or "")
			end
			if price then
				local def = Items[item.id]
				price.Text = if item.kind == "Upgrade" and not item.price
					then "MAX"
					elseif def and def.Weapon and owned(item.id) then "TUYA"
					else string.format("$%d", item.price or 0)
			end
			styleRow(rr, item.id == selected)
		end
		for id, row in v.rows do
			if not keep[id] then
				row:Destroy()
				v.rows[id] = nil
			end
		end
		local noun = if tab == "Weapons" then "armas" elseif tab == "Upgrades" then "mejoras" else "artículos"
		v.count.Text = string.format("%d %s", #list, noun)
		if v.empty then
			v.empty.Visible = #list == 0
		end
		renderEquipped(v)
		fillDetail(v, itemById(selected))
	end
end

local function purchase(id: string)
	if busy or not gui.Enabled then
		return
	end
	local item = itemById(id)
	if not item then
		return
	end
	local _, _, can = offerOf(item)
	if not can then
		return
	end
	busy = true
	render()
	local ok, r = pcall(function()
		return requestPurchase:InvokeServer(id)
	end)
	busy = false
	if ok and r then
		if r.state then
			state = r.state
		end
		status = if r.ok
			then { text = "Comprado: " .. displayName(item), bad = false }
			else { text = MESSAGES[r.err or ""] or "No se pudo comprar", bad = true }
	else
		status = { text = "Sin respuesta del servidor", bad = true }
	end
	render()
end

local function close()
	gui.Enabled = false
end

-- ===== Botones =====
for _, v in views do
	for _, b in v.tabs:GetChildren() do
		if b:IsA("GuiButton") then
			local name = b.Name
			b.Activated:Connect(function()
				tab = name
				selected = nil
				status = { text = "", bad = false }
				render()
			end)
		end
	end
	for _, b in v.filters:GetChildren() do
		if b:IsA("GuiButton") then
			local name = b.Name
			b.Activated:Connect(function()
				filter = name
				selected = nil
				render()
			end)
		end
	end
	local closeButton = find(v.root, "Header.Close") :: GuiButton?
	if closeButton then
		closeButton.Activated:Connect(close)
	end
	local buy = v.purchase:FindFirstChild("Buy") :: GuiButton?
	if buy then
		buy.Activated:Connect(function()
			if selected then
				purchase(selected)
			end
		end)
	end
end

-- ===== Composición según la pantalla =====
local cameraConn: RBXScriptConnection? = nil
local function relayout()
	local cam = workspace.CurrentCamera
	local size = if cam then cam.ViewportSize else Vector2.new(16, 9)
	local wide = size.X >= size.Y
	views[1].root.Visible = wide
	views[2].root.Visible = not wide
	gui:SetAttribute("Layout", if wide then "Wide" else "Compact")
end
local function watchCamera()
	if cameraConn then
		cameraConn:Disconnect()
	end
	local cam = workspace.CurrentCamera
	if cam then
		cameraConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(relayout)
	end
	relayout()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

player:GetAttributeChangedSignal("Inventory"):Connect(function()
	if gui.Enabled then
		render()
	end
end)

shopOpen.OnClientEvent:Connect(function(s: Types.ShopState)
	state = s
	status = { text = "", bad = false }
	gui.Enabled = true
	relayout()
	render()
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not gui.Enabled then
		return
	end
	if input.KeyCode == Enum.KeyCode.X then
		close()
	end
end)
