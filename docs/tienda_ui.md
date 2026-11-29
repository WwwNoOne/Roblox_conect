# Interfaz de la tienda de La Parada

La interfaz tiene un catálogo desplazable, filtros por ranura y una ficha con vista 3D, descripción, estadísticas y precio. Incluye la versión horizontal y la de móvil vertical en un solo `ScreenGui`.

- [Interfaz editable para Roblox Studio](../assets_build/exports/tienda/TiendaParada.rbxmx)
- [Vista de escritorio en Studio](../assets_build/exports/tienda/Vista_Escritorio.png)
- [Vista móvil de 390 × 780 en Studio](../assets_build/exports/tienda/Vista_Movil.png)

Los precios, el saldo y las armas de las capturas muestran el estado de ejemplo de la plantilla. La versión activa de la tienda recibe el catálogo y el saldo por `ShopOpen`. En la prueba, el `Config` del lugar abierto en Studio tenía un catálogo anterior al del repositorio y aún carecía de `Rifle`, `Bate` y `Machete`.

Las siluetas se generaron desde los GLB del proyecto. El rifle de la vista de ejemplo usa las tres mallas del modelo existente. El Starter Pack militar de Pixarts permite usar sus iconos en el juego y restringe la redistribución de los archivos en repositorios públicos. [Ficha del pack](https://pixartsstore.itch.io/free-military-game-icons-starter-pack) · [Licencia de Pixarts](https://pixarts.store/licenses)

## Conexión con la tienda existente

1. Usar el archivo como plantilla del `ShopClient` y clonar una vez en `PlayerGui` con el nombre `Shop`. El nombre permite que `FirstPersonClient` libere el cursor al abrirla. El GUI se entrega deshabilitado con `PreviewOnly` activo y seis filas de ejemplo. El controlador elimina solo las filas con `Demo = true` y cambia `PreviewOnly` al conectarla.
2. Mostrar `Canvas.Wide` en horizontal y `Canvas.Compact` en vertical según el tamaño disponible. Cada una tiene su propia relación de aspecto. Comparten las rutas `Header.Funds.Balance`, `Header.Close`, `CatalogPanel.Filters`, `CatalogPanel.Items`, `Showcase` y `Detail`. Las pestañas están en `Wide.Header.Tabs` y `Compact.Tabs`. La compra está en `Wide.Detail.Purchase` o `Compact.Purchase`.
3. Recorrer `ShopState.items` para crear las filas con `Templates.WideRow` o `Templates.CompactRow`. Enviados por el servidor, `id`, `name`, `level`, `maxLevel` y `price` determinan la oferta y el precio. En la UI, clasificar como arma cuando `Config.Inventory.Items[id].Weapon` existe, como mejora si `kind == "Upgrade"` y como suministro en los demás casos. Filtrar armas por `Category`. El catálogo crece con `UIListLayout` y `AutomaticCanvasSize.Y`.
4. En la selección, llenar `Detail.ItemName`, `Detail.Description` y hasta tres filas de `Detail.Stats`. Cada fila tiene `Label`, `Value` y `Track.Fill`. Para armas de fuego, leer `Damage`, `Range` y `MagSize` en `Config.Weapons[def.Weapon]`. Para escopeta, presentar daño por perdigón y cantidad. Para cuerpo a cuerpo, presentar daño, alcance y objetivos y reutilizar el espacio del cargador. Ocultar las filas sin datos en suministros y usar `level` y `maxLevel` para mejoras. `CatalogPanel.Equipped` en escritorio usa los IDs del inventario actual y se actualiza cuando cambia `Inventory`.
5. Asignar `Showcase.Preview.CurrentCamera` a `SceneCamera` tras clonar la UI. Reemplazar el `PreviewAsset` de ejemplo por una copia visual del modelo de `ReplicatedStorage.WeaponModels`, con el encuadre recalculado a partir de sus dimensiones. `Catalog` y `Templates.Icons` permiten usar una silueta disponible cuando el modelo está ausente. La ficha incluye `EmptyPreview` para artículos sin arte. [Documentación de ViewportFrame](https://create.roblox.com/docs/ui/viewport-frames)
6. Conectar `Purchase.Buy.Activated` a `RequestPurchase` con el ID seleccionado. Actualizar saldo y catálogo a partir del estado de respuesta. `Purchase.Status` tiene espacio para mostrar el resultado o la causa de bloqueo. Desactivar temporalmente el botón mientras responde el servidor y cuando el artículo no está disponible. Cerrar mediante `Header.Close` o `X` con el flujo actual.

## Añadir armas

La vista se genera a partir de la oferta vigente. Agregar un arma a `Config.Inventory.Items` con `Weapon`, `Category` y un precio válido en el servidor basta para crear una fila con su nombre y precio en el diseño. El ID debe resolver su ficha de combate en `Config.Weapons`. La plantilla tiene un icono de respaldo para IDs nuevos.

`Shop.Catalog` contiene metadatos visuales opcionales por ID. Los atributos `Description`, `Code`, `Order` e `IconKey` sobre un `Configuration` permiten personalizar la presentación. Una silueta adicional puede seguir la estructura de `Templates.Icons`. Las plantillas de iconos y filas se guardan ocultas y se hacen visibles al clonarlas. El modelo 3D y la descripción se pueden añadir después sin tocar la estructura de la lista.

## Prueba de la entrega

Se abrió la interfaz en un Play de Studio y se revisaron las dos orientaciones con las mallas reales del rifle. En la variante móvil se clonaron 30 filas de prueba y se pudo desplazar el catálogo hasta la fila 36. El enlace de la plantilla al controlador de compras sigue pendiente.

## Conexión hecha (29/11, Claude)

- **Plantilla:** `ShopClient` clona `ReplicatedStorage.Shared.TiendaParada`, una copia de la exportación servida por Rojo. En la copia, la propiedad heredada `Font` (Builder Sans Bold, valor 48) está convertida a `FontFace`, porque Rojo 7.7 la rechazaba.
- **Camera:** las `Camera` no se replican al cliente, así que la `SceneCamera` se crea desde el script.
- **Vista 3D:** el `ViewportFrame` no se redibuja al terminar de cargar las mallas, por eso el modelo se vuelve a insertar a los 0,1 s y a los 0,6 s.
- **Comprobado en Play:**
  - Las composiciones `Wide` y `Compact`.
  - Las filas generadas desde `ShopState`, con iconos, selección, estado «TUYA» y el panel `Equipped`.
  - Las estadísticas, la vista 3D del arma de perfil y la compra real con dinero (Rifle: 1000 → 700 y luego `ALREADY_OWNED`).
- **Sin probar:** pulsar el botón con el ratón, porque mis pruebas no pueden hacer clic.
