# Dreadvault — Prompts de Imágenes de Referencia para Assets 3D (MVP)

Este documento reúne los **prompts maestros, consistentes y listos para copiar** para generar las imágenes de referencia de las **10 piezas del kit modular, props y personajes** del MVP de **Dreadvault**, pensados específicamente para su posterior conversión de **Imagen $\rightarrow$ Modelo 3D (`.glb`)** e importación directa en **Godot 4.3+**.

---

## 1. Dirección de Arte y Reglas de Consistencia

* **Estilo Oficial:** Fantasía Oscura Gótica / Retro PS1-PS2 (*Diablo I/II*, *Dread Delusion*, *Vagrant Story*).
* **Paleta de Colores Base:**
  * Piedra húmeda oscura: `#2E2B29` / `#3D3834`
  * Hierro oxidado: `#4A3026` / `#6E4332`
  * Madera vieja: `#3B261A`
  * Tela rojo sangre seco: `#731717`
  * Oro envejecido / botín: `#A37D36`
  * Hueso desgastado: `#B5A88F`
  * Fuego de antorcha: `#FF7B24` / `#FFC266`

### Prefijo y Sufijo Maestro (Compartido por TODOS los Prompts)

* **Prefijo:**
  `Dark Gothic Fantasy, retro PS1/PS2 low-poly 3D game asset, Diablo aesthetic, muted grimdark color palette, weathered stone and rusted iron,`
* **Sufijo técnico (optimizado para Imagen $\rightarrow$ 3D):**
  `clean 3/4 isometric studio view, centered full object fully visible with margins, isolated on a solid flat dark charcoal neutral background (#1e1e22), soft even diffuse studio lighting, no harsh cast shadows, no ground plane, no floor reflections, crisp low-poly silhouette, chunky retro geometry, gritty low-resolution painted textures, no text, no watermark`
* **Negative Prompt recomendado (si tu generador lo soporta):**
  `photorealistic, ultra high poly, modern sci-fi, neon colors, anime, bright cartoon, cluttered background, dungeon scene background, strong directional shadows, motion blur, cropped edges, multiple objects, text, UI, watermark, vignette`

---

## 2. Reglas Técnicas Obligatorias al Convertir a `.glb` (Godot 4.3+)

Cuando conviertas las imágenes aprobadas a modelos 3D, valida siempre:

1. **Formato:** `.glb` (glTF 2.0 binario con texturas embebidas).
2. **Origen (`Origin` / Pivote):** En la **base inferior central (`0, 0, 0`)** para apoyar exacto sobre el suelo (`y = 0`).
3. **Escala real:** `1 unidad = 1 metro`, con transformaciones aplicadas (`Scale = 1, 1, 1`). Cuadrícula modular de **2m × 2m**.
4. **Orientación:** El frente del personaje, cofre o arco debe mirar hacia **`-Z`** (estándar de Godot).
5. **Texturas retro:** Al importar en Godot, puedes ajustar el filtro de textura a *Nearest Mipmap* si deseas un acabado PS1 aún más crujiente.

---

## 3. Prompts del Kit Modular (`assets/models/modular/`)

### 3.1. `floor_tile.glb` — Baldosa de Piso Modular
* **Destino:** `assets/models/modular/floor_tile.glb`
* **Dimensiones objetivo:** `2.0m × 2.0m`, grosor `0.2m` (cara superior en `y = 0.0` o base en `y = 0.0` ajustando la malla).
* **Prompt (Copiar y pegar):**
```text
Dark Gothic Fantasy, retro PS1/PS2 low-poly 3D game asset, Diablo aesthetic, muted grimdark color palette, weathered stone and rusted iron, single square modular dungeon floor tile slab made of cracked dark grey-brown flagstones with deep mortar seams, subtle damp dark moss in the crevices, chipped bevelled stone edges, thick solid rectangular stone slab base, clean 3/4 isometric studio view, centered full object fully visible with margins, isolated on a solid flat dark charcoal neutral background (#1e1e22), soft even diffuse studio lighting, no harsh cast shadows, no ground plane, no floor reflections, crisp low-poly silhouette, chunky retro geometry, gritty low-resolution painted textures, no text, no watermark
```

---

### 3.2. `wall_straight.glb` — Muro Recto Gótico
* **Destino:** `assets/models/modular/wall_straight.glb`
* **Dimensiones objetivo:** `2.0m` ancho × `2.5m` alto × `1.0m` grosor.
* **Prompt (Copiar y pegar):**
```text
Dark Gothic Fantasy, retro PS1/PS2 low-poly 3D game asset, Diablo aesthetic, muted grimdark color palette, weathered stone and rusted iron, single straight modular gothic dungeon wall segment, heavy rough-hewn dark stone masonry blocks stacked with cracked mortar, carved stone plinth at the base and subtle gothic cornice trim at the top, dark damp stains and slight crumbling cracks, clean 3/4 isometric studio view, centered full object fully visible with margins, isolated on a solid flat dark charcoal neutral background (#1e1e22), soft even diffuse studio lighting, no harsh cast shadows, no ground plane, no floor reflections, crisp low-poly silhouette, chunky retro geometry, gritty low-resolution painted textures, no text, no watermark
```

---

### 3.3. `wall_corner.glb` — Esquina de Muro Gótico
* **Destino:** `assets/models/modular/wall_corner.glb`
* **Dimensiones objetivo:** `2.0m × 2.0m` en planta (forma de L) × `2.5m` alto.
* **Prompt (Copiar y pegar):**
```text
Dark Gothic Fantasy, retro PS1/PS2 low-poly 3D game asset, Diablo aesthetic, muted grimdark color palette, weathered stone and rusted iron, single L-shaped 90-degree corner modular gothic dungeon wall piece with reinforced heavy stone corner quoin pillar, weathered dark stone masonry blocks, carved stone base molding and upper gothic ledge, damp grime and cracks, clean 3/4 isometric studio view, centered full object fully visible with margins, isolated on a solid flat dark charcoal neutral background (#1e1e22), soft even diffuse studio lighting, no harsh cast shadows, no ground plane, no floor reflections, crisp low-poly silhouette, chunky retro geometry, gritty low-resolution painted textures, no text, no watermark
```

---

### 3.4. `doorway.glb` — Arco Gótico de Salida + Reja Separada
* **Destino:** `assets/models/modular/doorway.glb`
* **Dimensiones objetivo:** `2.0m` de apertura útil (marco total ~`2.6m` ancho × `2.8m` alto).
* **Nota de producción:** Como la reja (`Portcullis`) se anima deslizándose hacia arriba en `Room.gd`, conviene generar el **marco del arco vacío** y la **reja de hierro** como referencias separadas (para unirlas en un `.glb` con 2 nodos hijos o usarlas como dos mallas independientes).

#### A) Marco de Arco Gótico (`doorway_frame`)
```text
Dark Gothic Fantasy, retro PS1/PS2 low-poly 3D game asset, Diablo aesthetic, muted grimdark color palette, weathered stone and rusted iron, single pointed gothic stone archway doorframe, open empty passage inside with no door, heavy carved weathered dark stone pillars on both sides, cracked keystone at the top of the pointed arch, iron ring mounts bolted to the stone, clean 3/4 isometric studio view, centered full object fully visible with margins, isolated on a solid flat dark charcoal neutral background (#1e1e22), soft even diffuse studio lighting, no harsh cast shadows, no ground plane, no floor reflections, crisp low-poly silhouette, chunky retro geometry, gritty low-resolution painted textures, no text, no watermark
```

#### B) Reja de Hierro Oxidado (`doorway_portcullis` — pieza animable)
```text
Dark Gothic Fantasy, retro PS1/PS2 low-poly 3D game asset, Diablo aesthetic, muted grimdark color palette, weathered stone and rusted iron, single rectangular medieval iron portcullis dungeon gate made of thick vertical rusted forged iron bars with pointed spear tips at the bottom and riveted horizontal iron crossbars, heavy oxidized dark iron metal, straight front-facing orthographic view, centered full object fully visible with margins, isolated on a solid flat dark charcoal neutral background (#1e1e22), soft even diffuse studio lighting, no harsh cast shadows, no ground plane, no floor reflections, crisp low-poly silhouette, chunky retro geometry, gritty low-resolution painted textures, no text, no watermark
```

---

### 3.5. `pillar.glb` — Columna Gótica Desgastada
* **Destino:** `assets/models/modular/pillar.glb`
* **Dimensiones objetivo:** `1.0m × 1.0m` base × `2.5m` alto.
* **Prompt (Copiar y pegar):**
```text
Dark Gothic Fantasy, retro PS1/PS2 low-poly 3D game asset, Diablo aesthetic, muted grimdark color palette, weathered stone and rusted iron, single square-based gothic dungeon stone pillar column, chunky octagonal fluted stone shaft with cracked weathered stonework, heavy stepped plinth base and chipped gothic capital top, iron reinforcement band bolted around the middle, subtle dark moss near the base, clean 3/4 isometric studio view, centered full object fully visible with margins, isolated on a solid flat dark charcoal neutral background (#1e1e22), soft even diffuse studio lighting, no harsh cast shadows, no ground plane, no floor reflections, crisp low-poly silhouette, chunky retro geometry, gritty low-resolution painted textures, no text, no watermark
```

---

## 4. Prompts de Props (`assets/models/props/`)

### 4.1. `torch_sconce.glb` — Antorcha de Pared de Hierro Forjado
* **Destino:** `assets/models/props/torch_sconce.glb`
* **Dimensiones objetivo:** ~`0.35m` ancho × `0.8m` alto (sin fuego modelado o con brasero vacío para colocar el `OmniLight3D` y fuego en Godot).
* **Prompt (Copiar y pegar):**
```text
Dark Gothic Fantasy, retro PS1/PS2 low-poly 3D game asset, Diablo aesthetic, muted grimdark color palette, weathered stone and rusted iron, single medieval gothic wall-mounted iron torch sconce, curved forged black rusted iron wall bracket holding a weathered dark wooden torch wrapped with iron rings and charred cloth head, unlit or minimal glowing embers without large smoke, clean 3/4 isometric studio view, centered full object fully visible with margins, isolated on a solid flat dark charcoal neutral background (#1e1e22), soft even diffuse studio lighting, no harsh cast shadows, no ground plane, no floor reflections, crisp low-poly silhouette, chunky retro geometry, gritty low-resolution painted textures, no text, no watermark
```

---

### 4.2. `chest.glb` — Cofre de Botín Gótico (Base y Tapa Separadas)
* **Destino:** `assets/models/props/chest.glb`
* **Dimensiones objetivo:** ~`1.05m` ancho × `0.75m` alto × `0.70m` profundo (frente mirando a `-Z`).
* **Nota de producción:** En `Chest.tscn`, la tapa rota sobre `LidPivot`. Genera primero la referencia cerrada principal para el volumen y separa la tapa de la base en Blender (pivote en la bisagra trasera) antes de exportar el `.glb`.
* **Prompt (Copiar y pegar):**
```text
Dark Gothic Fantasy, retro PS1/PS2 low-poly 3D game asset, Diablo aesthetic, muted grimdark color palette, weathered stone and rusted iron, single heavy gothic dungeon treasure chest made of dark aged weathered oak planks reinforced with thick riveted rusted iron straps and corner brackets, domed lid with tarnished dull antique gold padlock and keyhole plate on the front, chunky sturdy proportions, clean 3/4 isometric studio view, centered full object fully visible with margins, isolated on a solid flat dark charcoal neutral background (#1e1e22), soft even diffuse studio lighting, no harsh cast shadows, no ground plane, no floor reflections, crisp low-poly silhouette, chunky retro geometry, gritty low-resolution painted textures, no text, no watermark
```

---

### 4.3. `spike_trap.glb` — Trampa de Púas de Piso
* **Destino:** `assets/models/props/spike_trap.glb`
* **Dimensiones objetivo:** `2.0m × 2.0m` (compatible con la cuadrícula de baldosas).
* **Prompt (Copiar y pegar):**
```text
Dark Gothic Fantasy, retro PS1/PS2 low-poly 3D game asset, Diablo aesthetic, muted grimdark color palette, weathered stone and rusted iron, single square modular dungeon floor spike trap tile, dark cracked stone frame with a heavy rusted iron grate plate in the center and rows of short deadly rusted iron spikes protruding upward through holes, dried dark blood stains and grime on the metal, clean 3/4 isometric studio view, centered full object fully visible with margins, isolated on a solid flat dark charcoal neutral background (#1e1e22), soft even diffuse studio lighting, no harsh cast shadows, no ground plane, no floor reflections, crisp low-poly silhouette, chunky retro geometry, gritty low-resolution painted textures, no text, no watermark
```

---

## 5. Prompts de Personajes (`assets/models/characters/`)

> **Consejo para conversión 3D de personajes:** Los prompts piden postura neutral simétrica / *A-pose* ligera y vista 3/4 frontal limpia con cuerpo completo visible de cabeza a pies, para que la malla 3D generada se pueda riggear o sustituir directamente sobre `VisualRoot` sin partes fusionadas.

### 5.1. `hero_player.glb` — Héroe Guerrero de Fantasía Oscura
* **Destino:** `assets/models/characters/hero_player.glb`
* **Dimensiones objetivo:** Altura `~1.75m`, pies apoyados en `y = 0.0`, mirando hacia `-Z`.
* **Prompt (Copiar y pegar):**
```text
Dark Gothic Fantasy, retro PS1/PS2 low-poly 3D game asset, Diablo aesthetic, muted grimdark color palette, weathered stone and rusted iron, full-body dark fantasy knight warrior character, chunky Vagrant Story and Diablo style proportions, battered dark gunmetal plate armor with scratched pauldrons, closed gothic iron visored helm, tattered dark dried-blood crimson cloak over shoulders, holding a sturdy medieval broadsword in right hand and a weathered iron heater shield on left arm, standing in a clear neutral heroic A-pose with arms slightly separated from body, clean 3/4 front studio view, centered full character from head to boots visible with margins, isolated on a solid flat dark charcoal neutral background (#1e1e22), soft even diffuse studio lighting, no harsh cast shadows, no ground plane, no floor reflections, crisp low-poly silhouette, chunky retro geometry, gritty low-resolution painted textures, no text, no watermark
```

---

### 5.2. `enemy_skeleton.glb` — Esqueleto Guerrero Oxidado
* **Destino:** `assets/models/characters/enemy_skeleton.glb`
* **Dimensiones objetivo:** Altura `~1.75m`, pies apoyados en `y = 0.0`, mirando hacia `-Z`.
* **Prompt (Copiar y pegar):**
```text
Dark Gothic Fantasy, retro PS1/PS2 low-poly 3D game asset, Diablo aesthetic, muted grimdark color palette, weathered stone and rusted iron, full-body undead skeleton warrior enemy character, slightly hunched menacing silhouette with chunky readable low-poly aged yellowish-grey bones, tattered rusted chainmail scraps, a single corroded iron pauldron on left shoulder, rusted iron belt buckle, wielding a jagged broken rusted iron short sword in right hand, faint dim red pinpoint glow inside eye sockets, standing in a clear neutral combat A-pose with limbs cleanly separated, clean 3/4 front studio view, centered full character from skull to feet visible with margins, isolated on a solid flat dark charcoal neutral background (#1e1e22), soft even diffuse studio lighting, no harsh cast shadows, no ground plane, no floor reflections, crisp low-poly silhouette, chunky retro geometry, gritty low-resolution painted textures, no text, no watermark
```

---

## 6. Guía Rápida de Reemplazo de Placeholders en Godot

Cuando tengas los archivos `.glb` generados y guardados en `assets/models/`, la estructura actual del MVP está preparada para reemplazarlos sin romper la lógica:

| Asset `.glb` | Escena en Godot | Nodo donde colocar / reemplazar |
| :--- | :--- | :--- |
| `hero_player.glb` | `scenes/player/Player.tscn` | Ocultar mallas placeholder dentro de `VisualRoot` e instanciar el `.glb` como hijo de `VisualRoot` (pivote `0,0,0`, mirando `-Z`). |
| `enemy_skeleton.glb` | `scenes/enemies/Enemy.tscn` | Ocultar mallas placeholder dentro de `VisualRoot` e instanciar el `.glb` como hijo de `VisualRoot`. |
| `chest.glb` | `scenes/props/Chest.tscn` | Reemplazar `BaseMesh` en `VisualRoot` y la tapa dentro de `VisualRoot/LidPivot`. |
| `floor_tile.glb`, `wall_straight.glb`, `wall_corner.glb`, `pillar.glb` | `scenes/rooms/Room.tscn`, `RoomPillars.tscn`, `RoomCross.tscn` | Reemplazar las mallas dentro de `Geometry` manteniendo los `CollisionShape3D` (o creando una `GridMap` 2m × 2m). |
| `doorway.glb` | `scenes/rooms/Room*.tscn` | Reemplazar `ArchLeft/Right/Top` dentro de `ExitDoor` y la reja dentro de `ExitDoor/Portcullis`. |
| `torch_sconce.glb` | `scenes/rooms/Room*.tscn` | Reemplazar `Bracket` dentro de `Torches/Torch*` manteniendo el nodo `Light` (`TorchLight.gd`). |
| `spike_trap.glb` | `scenes/props/SpikeTrap.tscn` | Instanciado directamente en la cuadrícula `2m × 2m` por `scripts/world/Room.gd`. |

---

## 7. Expansión 50 Pisos — Nuevos Assets 3D (`.glb`)

| Asset `.glb` | Ruta en Proyecto | Descripción |
| :--- | :--- | :--- |
| `enemy_archer.glb` | `assets/models/characters/enemy_archer.glb` | Esqueleto arquero encapuchado con carcaj y arco largo (`WeaponArm` separado). |
| `enemy_necromancer.glb` | `assets/models/characters/enemy_necromancer.glb` | Cultista nigromante con máscara de cráneo y báculo con orbe espectral verde (`WeaponArm`). |
| `enemy_brute.glb` | `assets/models/characters/enemy_brute.glb` | Verdugo pesado con yelmo de jaula, armadura con pinchos y martillo gigante (`WeaponArm`). |
| `enemy_wraith.glb` | `assets/models/characters/enemy_wraith.glb` | Espectro segador flotante con sudario índigo, ojos cian y guadaña oxidada (`WeaponArm`). |
| `boss_warden.glb` | `assets/models/characters/boss_warden.glb` | Jefe Carcelero del Abismo (~2.65m), yelmo cornudo, cadenas y mandoble con runas ámbar (`WeaponArm`). |
| `boss_dreadlord.glb` | `assets/models/characters/boss_dreadlord.glb` | Jefe Final Piso 50 (~3.05m), corona de cuernos, alas óseas, núcleo carmesí y alabarda (`WeaponArm`). |
| `chest_epic.glb` | `assets/models/props/chest_epic.glb` | Cofre Real con filigranas de oro, broche de calavera con rubí brillante (`ChestBase` + `ChestLid`). |
| `blood_shrine.glb` | `assets/models/props/blood_shrine.glb` | Altar de Sangre gótico con velas encendidas y cáliz rebosante de esencia carmesí. |
