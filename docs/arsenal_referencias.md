# Armería de La Parada

Treinta modelos low poly con mira, anclajes para las manos y animaciones editables en primera persona. El HK G11 se cuenta una vez. G36 y G36C conservan sus perfiles separados. La referencia corta rotulada SA80 se entregó como `SA80Compacta_LowPoly` y la silueta larga como `L85A2_LowPoly`.

[Vista de la armería](../assets_build/exports/arsenal/Vista_Arsenal.jpg) · [Vista en primera persona](../assets_build/exports/arsenal/Vista_Primera_Persona.jpg) · [Clips en movimiento](../assets_build/exports/arsenal/Clips_Primera_Persona.mp4)

## Paquetes importables

| Familia | Modelos | Archivo |
| --- | --- | --- |
| Pistola | Browning BDA, Colt Python, FN Five-seveN, HK P7, Colt 2000, 1911, Gyrojet | [Armas_Pistolas.rbxmx](../assets_build/exports/arsenal/Armas_Pistolas.rbxmx) |
| Subfusil | 9A-91, SA80 compacta, FN P90, AR9, MP5 SD5 | [Armas_Subfusiles.rbxmx](../assets_build/exports/arsenal/Armas_Subfusiles.rbxmx) |
| Rifle | G36, XM8, SAR-80, M4A1, AK-47, G36C, SCAR-L | [Armas_Rifles.rbxmx](../assets_build/exports/arsenal/Armas_Rifles.rbxmx) |
| Bullpup | Groza, HK G11, Steyr AUG, L85A2 | [Armas_Bullpups.rbxmx](../assets_build/exports/arsenal/Armas_Bullpups.rbxmx) |
| Escopeta | ACS, Benelli M4, Striker 12, Saiga 12, AA-12 | [Armas_Escopetas.rbxmx](../assets_build/exports/arsenal/Armas_Escopetas.rbxmx) |
| Apoyo | M249 SAW | [Armas_Apoyo.rbxmx](../assets_build/exports/arsenal/Armas_Apoyo.rbxmx) |
| Precisión | NTW-20 | [Armas_Precision.rbxmx](../assets_build/exports/arsenal/Armas_Precision.rbxmx) |

[Catálogo con identificadores, escalas, duración de los clips y nombres de sonido](../assets_build/exports/arsenal/Catalogo_Arsenal.json)

## Montaje en el juego

1. Importar los paquetes de modelos dentro de `ServerStorage.GameAssets.Weapons`. Cada carpeta agrupa los modelos por familia y `Assets.Find` los localiza por nombre. Conservar los identificadores `*_LowPoly` del catálogo para `Config.Weapons.<id>.Model`.
2. Las plantillas incluyen `ViewmodelRoot` como `PrimaryPart`, `Frame` como anclaje principal y un `Motor6D` por pieza animada. `Aim` y `Muzzle` miran hacia −Z. `Frame.RightGripAttachment` y, cuando aplica, `Frame.SupportGripAttachment` colocan las manos. `ReloadGripAttachment` queda disponible en el conjunto animado o en el punto de recarga para futuras poses de la mano de apoyo.
3. `Idle`, `Fire` y `Reload` usan el reproductor existente y sus marcadores `MuzzleFX`, `MagazineOut` y `MagazineIn`. El Benelli M4 tiene un `ReloadBeat` por clip para la recarga por cartucho. El NTW-20 incluye `Cycle` con `CycleBeat`. Cada modelo incluye `Inspect` como clip editable para una futura acción de inspección. La mira es geométrica y se alinea con la cámara mediante `Aim`. El zoom dedicado queda a cargo del controlador.
4. Usar `ViewScale`, `HipX`, `HipY`, `HipZ` y `AimZ` de la plantilla como punto de partida al configurar la cámara. `ReloadSeconds` contiene la duración autora del clip. Los modelos incluyen las piezas animadas del arma. En juego, `WeaponClient` genera los brazos.
5. Registrar el ID del arma y su entrada de inventario para activarla. La tienda de La Parada toma su oferta del servidor cuando se añade un precio. Definir daño, cadencia, coste y disponibilidad en el código del proyecto y probar encuadre, compra, recarga y equipamiento en Play.

## Sonidos

[Banco de sonidos importable](../assets_build/exports/arsenal/Sonidos_Arsenal.rbxmx)

Importar la carpeta `Arsenal_Referencias` del banco en `Workspace.sonidos.Armas`. El juego busca prefijos de forma recursiva. Los atributos `FireSound`, `EmptySound`, `MagOutSound`, `MagInSound`, `SlideSound`, `ShellSound` y `CycleSound` contienen los nombres que se deben copiar a los campos correspondientes de `Config.Weapons.<id>.Sounds`.

El banco contiene 150 plantillas de `Sound` con 22 recursos de audio. Reutiliza los disparos y sonidos de manipulación del proyecto y añade seis recursos de Toolbox para los perfiles de silenciador, revólver, rifle pesado, cerrojo y tapa de la M249. Los ZIP de origen quedan donde estaban. Se reutilizan los IDs de Roblox para la reproducción en el juego.

| Recurso de Toolbox | Audio |
| --- | --- |
| Silenced Gun Shot | [6978704232](https://create.roblox.com/store/asset/6978704232) |
| Mail Box Lid Open Close Metal Flap 14 (SFX) | [9116437006](https://create.roblox.com/store/asset/9116437006) |
| Mail Box Lid Open Close Metal Flap 16 (SFX) | [9116437310](https://create.roblox.com/store/asset/9116437310) |
| Revolver Close Shot | [109108727131456](https://create.roblox.com/store/asset/109108727131456) |
| Mosin Bolt 1 | [111739166387436](https://create.roblox.com/store/asset/111739166387436) |
| Kalash Shot 2 | [133565629010948](https://create.roblox.com/store/asset/133565629010948) |

## Verificación

En Studio se abrieron los siete .rbxmx y se muestrearon los 121 clips con `KeyframeClips`. Se comprobaron el pivote y escalado de cada modelo, las uniones, la dirección de la mira, el orden de los marcadores y la carga de audio de los 22 IDs. La instalación de modelos en el lugar, su alta en inventario y las compras quedan pendientes de la integración Luau.

## Integración en el juego (29/11, Claude)

- **Modelos:** los siete paquetes están en `ServerStorage.GameAssets.Weapons.Armas_<Familia>` y el banco de sonidos en `Workspace.sonidos.Armas.Arsenal_Referencias`. Son cambios del lugar: hay que guardarlo.
  - Rojo pierde el `PrimaryPart`; se repuso a mano con `ViewmodelRoot`.
  - Los paquetes se importaron de uno en uno, porque al importarlos juntos Rojo rompía las referencias de las uniones.
- **Datos:** el módulo `Shared/Arsenal.luau` guarda la base de cada familia y lo que cambia cada arma: daño, cadencia, cargador, reserva, dispersión, ruido, precio, código del HUD y descripción.
  - `Config` suma las 30 armas a `Config.Weapons` y a `Config.Inventory.Items`.
  - La vista (`Scale`, `HipOffset`, `AimOffset`) y `ReloadSeconds` salen de los atributos de la plantilla.
- **Mecánicas especiales:**
  - Benelli M4: recarga cartucho a cartucho.
  - NTW-20: usa el clip `Cycle`.
  - AA-12: escopeta automática.
  - MP5 SD5: ruido 35, silenciado.
- **Tienda:** las 30 armas aparecen en la pestaña Armas con su precio. Como no tienen ficha en `TiendaParada.Catalog`, la tienda toma la descripción y el icono de la familia de `Config.Inventory.Items`.
- **Comprobado en Play con 1 jugador:**
  - Vista en primera persona del AK-47 y del NTW-20.
  - Daño por disparo: AK-47 38, 1911 42, Benelli 8 × 20, Gyrojet 48 y NTW-20 260.
  - Recarga por cartucho de la Benelli, cargadores y HUD.
- **Pendiente:**
  - Revisar el encuadre de cada arma una por una; se usan los valores base de cada familia.
  - Ajustar el balance jugando.
