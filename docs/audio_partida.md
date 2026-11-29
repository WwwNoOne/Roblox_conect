# Música y ambiente de partida (29/11/2026)

Decisión del usuario: pistas nuevas de `Workspace.sonidos.Musica_background`, todo a volumen muy bajo. Se retira «Acid Factory» de los niveles (borrada del lugar). `MusicClient` reproduce dos capas en bucle con fundido de 2,5 s. Nombres y volúmenes en `Config.Audio`.

| Momento | Música (vol. 0,10) | Ambiente (vol. 0,05) |
| --- | --- | --- |
| Lobby | `Lobby` (pista nueva; la antigua «Horror Atmosphere» quedó como `Lobby_Antiguo_HorrorAtmosphere`) | — |
| Ascensor bajando | `Elevator Loop V2.02` | — |
| Parada | `Cozy Shop` | `COD Zombies perk machine humming loop` |
| Level_1 y Level_4 | `Facility (Loop)` | `Core loop sound` |
| Level_2 y Level_5 | `Liminal Space` | `Core loop sound` |
| Level_3 | `Task Loop` | `Core loop sound` |

Un `Sound` puede llevar el atributo `MixGain` para subir o bajar solo esa pista. Verificado en Play: lobby → viaje → Level_1 → viaje → Parada, con sus fundidos.

Cambios del lugar (hay que guardar en Studio): `lobby` renombrado a `Lobby`, la antigua renombrada, todas las pistas de `Musica_background` con `Looped`, carpeta `musica_niveles` borrada.
