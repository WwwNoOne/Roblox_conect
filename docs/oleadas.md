# Oleadas con el zombi básico (T13, 2026-11-28)

Primer prototipo de combate del GDD (§3 «Oleadas y dificultad»). Valores de prueba en `Config.Waves`.

## Piezas
* **`Enemies`** (módulo de servidor): clona `ServerStorage.GameAssets.Creatures.<Template>`, le añade un `Humanoid` R6 y lo pone en `Workspace.Enemies`. `Enemies.Damage(model, cantidad, jugador)` es la entrada para las armas (T14). Al morir suelta una moneda de `Config.Loot.CoinsPerKill` (12), las piezas se sueltan y el cuerpo desaparece a los `CorpseSeconds`.
* **`WaveService`**: director de oleadas e IA.
  * Primera oleada `FirstDelay` s después de llegar al piso. Tamaño = `BaseCount + (oleada-1)·PerWave + (jugadores-1)·PerExtraPlayer + (nivel-1)·PerLevel`. Como mucho `MaxActive` vivos; aparecen cada `SpawnEvery`.
  * Termina cuando no queda ninguno o a los `MaxWaveSeconds`; después hay `Calm` s de respiro.
  * Aparición en `CreatureSpawn`, `PatrolN` y `TreasureSpawn`, entre `MinSpawnDistance` y `MaxSpawnDistance` del jugador más cercano, fuera de la vista de todos y nunca en el ascensor.
  * IA a 10 Hz: persigue al jugador vivo más cercano que no esté en el ascensor, escondido ni retenido. Va directo si lo ve y por `PathfindingService` si no. A `AttackRange` golpea: el daño (`Damage`) entra en el marcador `Contact` (0,28 s) si sigue a `HitRange`. Sin objetivo, deambula lejos del ascensor.
  * HUD: atributos de Workspace `WaveNumber`, `WaveLeft`, `WaveCalmUntil` → línea «OLEADA n · QUEDAN x» / «OLEADA n EN s» en el panel de energía. Aviso «OLEADA n» al empezar.
* **`EnemyAnimator`** (cliente): reproduce los clips `Idle/Walk/Run/Attack` de `ReplicatedStorage.EnemyClips.<Template>` (los `ClipsEditables` de Codex) escribiendo `Motor6D.Transform`, con fundido de 0,15 s. No hace falta subir animaciones a Roblox. El servidor elige el clip con los atributos `Anim` y `AnimAt`. `HitAt` da un destello rojo.

## Pruebas (Studio)
`ServerStorage.AdminWaves:Invoke("Info" | "Next" | "KillAll" | "Damage", n)`.

Verificado en Play con 1 cliente (2026-11-28): aparecen 5 y luego 7 zombis lejos y fuera de vista, persiguen y golpean (15 por golpe; un jugador solo murió y la partida se perdió con causa `Zombie`), animaciones en marcha, cada baja suelta 12 monedas que se recogen al pasar (+$12 al fondo común), daño parcial, y con el jugador en el ascensor no entran ni atacan.

Pendiente: probar con 2 clientes y en mapas de varias plantas; ajustar números; sonidos de zombi (Shapeforms).
