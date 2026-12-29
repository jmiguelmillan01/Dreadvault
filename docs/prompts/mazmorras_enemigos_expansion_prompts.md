# Dreadvault — Prompts de Contenido: 5 Mazmorras, Ambientación y Hordas de Enemigos (Opción C)

Este documento reúne los prompts completos para generar **18 nuevos enemigos y jefes de bioma**, **22 props/trampas de ambientación única por mazmorra** y **13 iconos de UI/mazmorra**, diseñados para dar identidad visual y jugable a cada una de las 5 mazmorras por rango de nivel (**Opción C + Modo Pesadilla**).

---

## 0. Reglas de Estilo y Carpetas de Destino

### A) Enemigos y Jefes 3D (optimizados para Image-to-3D tipo Meshy / Tripo -> Blender Auto-Rig)
> **Importante para evitar deformaciones al poner esqueletos:** Mantén postura neutra de frente, **brazos separados del torso**, arma principal en la **mano derecha** cuando corresponda y sin hilos o cadenas muy finas sueltas.

* **Carpeta para imágenes de referencia:** `c:\proyectos\Dreadvault\imagenes\mazmorras\enemigos\`
* **Carpeta si exportas `.glb` directo para riggear:** `c:\proyectos\Dreadvault\nuevo\`
* **Prefijo 3D Personajes:**
  `Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp armor and bone geometry, distinct separated limbs in standing A-pose, weapon held cleanly in right hand away from body and legs,`
* **Sufijo 3D Personajes:**
  `solid watertight low-poly forms easy to rig and animate, no thin dangling chains, no floating detached parts, front facing 3/4 view toward camera, full body centered with wide margins, neutral soft studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark`
* **Negative Prompt (3D):**
  `tiny fragile chains, overlapping arms and cape, messy floating cloth strips, weapon touching legs, blurry, photorealistic noise, cropped feet, side profile only, multiple characters, text, watermark`

### B) Ambientación 3D, Trampas y Props por Mazmorra
* **Carpeta para imágenes de referencia:** `c:\proyectos\Dreadvault\imagenes\mazmorras\ambientacion\`
* **Carpeta si exportas `.glb` directo:** `c:\proyectos\Dreadvault\nuevo\props\`
* **Prefijo 3D Props:**
  `Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted stone iron and wood geometry, strong weathered silhouette, readable hand-painted style textures,`
* **Sufijo 3D Props:**
  `clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark`

### C) Iconos 2D (Selector de Mazmorras, Nivel, Pesadilla y Peligros)
* **Carpeta destino:** `c:\proyectos\Dreadvault\imagenes\mazmorras\iconos\` *(luego pasarán a `assets/icons/dungeons/` y `assets/icons/ui/`)*
* **Prefijo Icono 2D:**
  `Dark Gothic Fantasy RPG game UI icon, rich grimdark painted fantasy illustration, crisp iconic silhouette, weathered iron and stone with dramatic rim lighting,`
* **Sufijo Icono 2D:**
  `centered composition filling 80% of square frame, isolated on pure dark obsidian mist background (#0c0b0e), glowing atmospheric accents, no card border, no UI frame, no text, no watermark`

---

## 1. Nuevos Enemigos y Jefes Propios por Mazmorra (18 Modelos 3D)

### 1.1. Mazmorra 1 — *Cripta del Hierro Oxidado* (Nv. 1–10)

#### `enemy_crypt_hound.png` — Sabueso de Hueso *(bestia veloz que embiste)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp bone beast geometry, skeletal undead crypt hound dog standing alert on four sturdy bone legs facing forward, jagged ribbed spine and dark rusted iron collar with short broken spike ring, glowing pale orange eyes inside angular wolf skull, taut leathery dark rags draped subtly over back, solid watertight low-poly forms easy to rig and animate, no thin dangling chains, front 3/4 view, full body centered with wide margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

#### `enemy_iron_halberdier.png` — Alabardero Oxidado *(infantería de alcance medio)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp armor and bone geometry, distinct separated limbs in standing A-pose, weapon held cleanly in right hand away from body and legs, undead armored crypt halberdier skeleton soldier wearing a corroded rusted iron kettle helmet and weathered dark steel breastplate over ragged chainmail skirt, holding a tall rusted iron polearm halberd vertically in right hand clearly clear of shoulder and leg, carrying a small battered iron buckler shield on left forearm, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

#### `enemy_jailer_acolyte.png` — Carcelero Menor *(aplica lentitud con golpe pesado)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp armor geometry, distinct separated limbs in standing A-pose, weapon held cleanly in right hand away from body and legs, hunched gothic dungeon jailer minion wearing a rusted iron cage-mask hood with glowing amber slit eyes, heavy dark leather coat and iron shoulder plates, holding a chunky studded iron mace-club in right hand out to the side, small glowing iron padlock lantern sculpted rigidly on left hip belt, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

---

### 1.2. Mazmorra 2 — *Catacumbas Pestilentes* (Nv. 10–20)

#### `enemy_plague_zombie.png` — Cadáver Pestilente *(explota en gas verde al morir)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp undead geometry, distinct separated limbs in standing A-pose, bloated undead plague corpse walker with decaying grey-green skin, glowing toxic emerald pustules across chest and hunched shoulders, torn brown burial cloth trousers, thick clawed arms held out slightly from ribs without touching torso, glowing green eyes and slack grim jaw, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

#### `enemy_blight_spitter.png` — Escupidor de Plaga *(artillería tóxica a distancia)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp dark fantasy geometry, distinct separated limbs in standing pose, sinister hunched plague cultist archer-alchemist wearing a tattered moss-green plague doctor hood and pointed beaked bronze mask with glowing toxic green lenses, bulbous glowing green bile tank strapped tightly to back, holding a compact dark iron poison-alchemist flask launcher in right hand out to side, sturdy boots, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

#### `enemy_plague_priest.png` — Sacerdote de Pústulas *(cura/potencia aliados cercanos)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp robe and armor geometry, distinct separated limbs in standing pose, weapon held cleanly in right hand away from body and legs, corrupted catacomb plague priest in torn olive-black vestments with thick bronze shoulder pauldrons and skull necklace fused to collar, veiled bone face with glowing neon green third eye, holding a solid crooked gnarled wood staff topped with an iron lantern cage enclosing a bright toxic green skull in right hand, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

#### `boss_ossuary_lord.png` — **Jefe Acto 2: Señor del Osario** *(Piso 20)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp bone and armor geometry, distinct separated limbs in imposing standing A-pose, weapon held cleanly in right hand away from body and legs, towering undead ossuary skeleton warlord boss wearing an ornate crown of jagged yellowed rib bones and skulls, massive pauldrons built from fused giant skulls and tarnished bronze plates, tattered dark green and bone-grey war cape behind back clear of arms, holding a gigantic twin-bladed bone-and-iron ossuary greataxe-scythe in right hand out to side, glowing sickly green chest core ribs, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

---

### 1.3. Mazmorra 3 — *Claustro de Ceniza* (Nv. 20–30)

#### `enemy_ember_knight.png` — Caballero de Ceniza *(ataques rápidos que queman)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp armor geometry, distinct separated limbs in standing A-pose, weapon held cleanly in right hand away from body and legs, charred soot-black undead crusader knight with glowing molten orange ember seams cracked across chest armor and closed pointed visor helmet, ash-grey short tabard between legs, holding a glowing red-hot volcanic steel broadsword upright in right hand clearly separate from shoulder, left arm in spiked gauntlet pose, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

#### `enemy_pyre_acolyte.png` — Piromante del Claustro *(lanza ráfagas de fuego y brasas)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp robe geometry, distinct separated limbs in standing pose, weapon held cleanly in right hand away from body and legs, dark cloister fire pyromancer cultist wearing cinder-grey robes trimmed with burnt crimson-orange hem and tall iron-crowned hood, burned blackened mask face with bright fiery orange eyes, holding a heavy iron brazier-tipped fire scepter glowing bright orange-yellow in right hand well away from robe, left hand raised in ember cast gesture, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

#### `enemy_cinder_golem.png` — Gólem de Basalto y Magma *(tanque lento con golpe sísmico)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp stone geometry, distinct separated massive limbs in wide A-pose, hulking jagged dark basalt rock monster golem formed of thick interlocking obsidian stone slabs with bright glowing molten lava veins inside joints and a fiery orange furnace core in its chest, blocky horned stone head with glowing orange eyes, enormous boulder fists held clear of hips, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

#### `boss_ash_warden.png` — **Jefe Acto 3: Guardián de Ceniza** *(Piso 30)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp armor geometry, distinct separated limbs in imposing standing A-pose, weapon held cleanly in right hand away from body and legs, colossal volcanic iron sentinel boss knight clad in dark scorched bronze-black plate armor with flaming glowing orange vents on pauldrons, tall horned greathelm with blazing furnace visor, wide charred crimson-black cape hanging strictly straight down behind back well clear of elbows, holding a massive glowing molten greatsword-maul in right hand out from body, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

---

### 1.4. Mazmorra 4 — *Abismo Carmesí* (Nv. 30–40)

#### `enemy_blood_cultist.png` — Fanático Carmesí *(asesino veloz con corte sangrante)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp cloth and blade geometry, distinct separated limbs in athletic standing A-pose, weapon held cleanly in right hand away from body and legs, agile crimson abyssal blood assassin cultist wearing tight dark red and black leather armor with pointed blood-red cowl mask and glowing ruby eyes, holding a cruel curved crimson jagged ritual kris dagger out to the right side, sturdy dark boots, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

#### `enemy_crimson_vampire.png` — Caballero Vampiro *(se cura al golpearte si no bloqueas/esquivas)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp armor geometry, distinct separated limbs in standing A-pose, weapon held cleanly in right hand away from body and legs, aristocratic gothic crimson vampire death knight wearing ornate dark gunmetal and blood-red segmented plate armor with high bat-winged collar, pale skeletal vampire face with glowing red eyes, dark velvet cape hanging neatly behind back clear of arms, holding a sleek crimson runed longsword in right hand away from thigh, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

#### `enemy_flesh_abomination.png` — Carnicero Abismal *(embiste pesado y arroja onda sangrienta)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp monster geometry, distinct separated limbs in wide A-pose, weapon held cleanly in right hand away from body and legs, terrifying hulking crimson abyss butcher brute with dark bruised sinew skin stitched with iron staples and spiky bone plates fused on shoulders, bolted iron face mask with single red eye glow, wielding a colossal notched blood-stained iron cleaver axe out to the right clear of body, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

#### `boss_crimson_executioner.png` — **Jefe Acto 4: Verdugo Carmesí** *(Piso 40)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp armor geometry, distinct separated limbs in imposing standing A-pose, weapon held cleanly in right hand away from body and legs, towering crimson abyss executioner boss lord clad in thick blood-tempered black iron armor etched with glowing scarlet runes, pointed angular steel executioner mask-hood with glowing bright red eyes, spiked shoulder plates and heavy dark red waist skirt, holding an enormous brutal two-handed crimson-edged executioner greataxe vertically in right hand clear of torso, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

---

### 1.5. Mazmorra 5 — *Trono del Dreadvault + Modo Pesadilla* (Nv. 40–50+)

#### `enemy_void_sentinel.png` — Centinela del Vacío *(guardia elitista con escudo/lanza arcana)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp armor geometry, distinct separated limbs in standing A-pose, weapon held cleanly in right hand away from body and legs, elite abyssal royal throne guard knight wearing pitch-black obsidian plate armor glowing with vibrant violet-purple rune trims, faceted angular horned helm with glowing purple visor slit, holding a crisp geometric dark spear tipped with glowing violet void crystal in right hand clearly separate from arm and leg, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

#### `enemy_abyss_mage.png` — Archimago del Abismo *(dispara anillos arcanos y teletransporta/invoca)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp robe geometry, distinct separated limbs in standing pose, weapon held cleanly in right hand away from body and legs, high void warlock archmage hovering slightly in regal dark indigo-purple layered robes with high spiky obsidian shoulder collar, horned dark skull crown face with three glowing magenta eyes, holding a tall twisted void-iron staff crowning a floating glowing violet gem in right hand away from robe, left hand casting purple arcane sparks, solid watertight low-poly forms easy to rig and animate, front facing 3/4 view, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

#### `enemy_shadow_stalker.png` — Acechador Sombrío *(variante Pesadilla ultrarrápida)*
```text
Stylized low-poly 3D game character model, Dark Gothic Fantasy RPG aesthetic, bold chunky clean silhouette, sculpted crisp phantom armor geometry, distinct separated limbs in floating pose, hovering void nightmare assassin wraith wearing shredded pitch-black and deep violet tattered cloak with crisp angular points, obsidian horned demon-skull mask with piercing bright magenta eyes, armored claws on left hand, holding a glowing deep-violet crescent spectral scythe-blade cleanly in right hand out from cloak, solid watertight low-poly forms easy to rig and animate, front pose, full body centered with margins, neutral studio lighting on flat dark charcoal background (#1e1e22), no ground plane, no cast shadows, no text, no watermark
```

---

## 2. Ambientación y Peligros Únicos por Mazmorra (22 Modelos 3D)

### 2.1. Cripta del Hierro Oxidado (`ambientacion\`)
* **`prop_crypt_sarcophagus.png`** — Sarcófago de piedra rota *(cobertura en pasillos/cámaras)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted stone and iron geometry, weathered grey gothic stone crypt sarcophagus tomb with heavy cracked stone lid slightly shifted ajar showing pitch-black interior seam, carved simple cross emblem on top, rusted iron corner brackets, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_iron_cage_stand.png`** — Jaula de hierro en poste sólido *(adorno perimetral)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted iron geometry, tall medieval dungeon rusted iron gibbet stand post with thick solid iron arm holding a chunky square dark iron prisoner cage with small skeleton skull inside, sturdy stone base plinth, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_crypt_brazier.png`** — Brasero de pie clásico *(iluminación cálida de cripta)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted iron and stone geometry, heavy medieval dungeon standing forged iron fire brazier tripod bowl resting on dark stone base, filled with charred wood coals and glowing stylized amber-orange stylized flames, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_crypt_weapon_rack.png`** — Armero oxidado *(prop destructible/decorativo)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted wood and iron geometry, weathered dark oak crypt rack holding three crooked rusted iron spears and two dented metal shields, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```

### 2.2. Catacumbas Pestilentes (`ambientacion\`)
* **`prop_ossuary_pillar.png`** — Pilar de cráneos del osario *(columna temática Acto 2)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted stone and bone geometry, tall gothic dungeon square stone pillar embedded cleanly with sculpted pale bone skulls along all four recessed sides and mossy green grime at base, topped with weathered stone capital, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_plague_cauldron.png`** — Caldero de bilis tóxica *(destructible: explota dañando con veneno a quien esté cerca!)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted rusted iron geometry, stout round dark rusted iron plague cauldron pot resting on short thick legs, brimming with bright glowing toxic green bubbling sludge and corroded skull rim ornament, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_poison_vent_tile.png`** — Baldosa emisora de veneno *(peligro ambiental de suelo en Catacumbas)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted stone and iron geometry, square modular catacomb stone floor tile (2x2 meter dungeon tile proportions) featuring a recessed rusted iron sewer grate cracked around bright glowing neon-green toxic slime vents, flat low-profile hazard trap tile, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_bone_mound_altar.png`** — Osario funerario *(ambientación de esquina)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted bone and stone geometry, low weathered grey stone catacomb niche altar piled solidly with sculpted skulls, large bones and a burning pale green tallow candle, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```

### 2.3. Claustro de Ceniza (`ambientacion\`)
* **`prop_magma_vent_tile.png`** — Baldosa volcánica eruptiva *(peligro ambiental en Claustro: estalla cada pocos segundos)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted volcanic stone geometry, flat square modular basalt dungeon trap floor tile deeply split with glowing bright orange-red molten lava fissures and scorched iron border studs, low-profile floor trap asset, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_ash_pyre_brazier.png`** — Pira ceremonial de ceniza *(iluminación intensa naranja)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted basalt and bronze geometry, wide octagonal soot-black stone furnace pedestal cradle holding bright blazing molten coals and heavy bronze horn prongs, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_charred_statue.png`** — Estatua calcinada de caballero *(decoración monumental de sala)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted volcanic stone geometry, weathered cracked soot-black gothic statue of a hooded paladin knight broken diagonally across shoulder on a sturdy stone plinth, faint glowing ember cracks around base ash pile, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_cloister_bell_shrine.png`** — Campana agrietada de ceniza *(prop ceremonial de pasillo/sala)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted stone and bronze geometry, heavy cracked tarnished dark bronze cloister bell mounted solidly inside a stout charred stone archway frame with embers below, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```

### 2.4. Abismo Carmesí (`ambientacion\`)
* **`prop_crimson_totem.png`** — Tótem de Sangre enemigo *(estructura rompible en combate: potencia enemigos cercanos hasta que lo destruyes!)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted obsidian and bone geometry, jagged dark basalt ritual monolith obelisk wrapped in dark iron bands holding a large pulsing glowing blood-crimson shard crystal at top, ominous red rune carvings on shaft, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_blood_fountain.png`** — Fuente Carmesí *(prop central de cámara)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted dark marble geometry, gothic crimson dungeon stone fountain basin carved with gargoyle spouts pouring flat glowing bright blood-red liquid into an octagonal lower pool, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_blood_rune_tile.png`** — Sello rúnico sangriento *(peligro en el suelo de Abismo)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted obsidian stone geometry, flat square black granite dungeon floor tile inlaid with glowing crimson ritual triangle circle runes and small iron floor spikes at corners, low-profile floor trap tile, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_bone_barricade.png`** — Barricada de hueso y hierro *(cobertura táctica destructible)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted bone and iron geometry, crude gothic dungeon defensive barricade wall built of thick crossed pale giant bones bound by rusted iron bands and heavy stone base blocks, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```

### 2.5. Trono del Dreadvault + Modo Pesadilla (`ambientacion\`)
* **`prop_dread_throne.png`** — Trono del Soberano *(fondo de la arena final en Piso 50)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted obsidian and iron geometry, monumental gothic demon overlord throne sculpted from jagged black obsidian slabs and dark iron spikes, featuring a huge glowing crimson-violet crystal emblem set into the tall high backrest atop wide stepped stone dais, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_void_obelisk.png`** — Obelisco del Vacío *(descarga arcana periódica en Piso 41–50)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted obsidian geometry, tall sharp four-sided pitch-black crystal void obelisk tower anchored in cracked purple-runed pedestal base, blazing neon violet energy lines running up corners toward glowing apex shard, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_void_crystal_cluster.png`** — Cúmulo de cristales del Abismo *(iluminación violeta ambiental)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted crystal and rock geometry, cluster of five sharp faceted glowing deep violet-magenta abyssal crystals erupting out of jagged dark obsidian dungeon rock base, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_arcane_floor_seal.png`** — Baldosa de sello arcano *(peligro en sala del Trono)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted obsidian and gold geometry, flat square black marble throne room floor tile etched with bright glowing purple-magenta arcane summoning runes and tarnished gold trim, low-profile floor trap tile, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_nightmare_monolith.png`** — Monolito de Pesadilla *(prop en Menú/Santuario para activar modo Pesadilla)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted iron and obsidian geometry, ominous skull-crowned cursed basalt nightmare difficulty pillar bound with glowing crimson-purple rune chains and floating fiery scarlet crystal heart inside open ribcage top, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```
* **`prop_level_waystone.png`** — Estela Rúnica de Maestría *(objeto interactivo en Salas Seguras que muestra progreso de Nivel/XP)*:
```text
Stylized low-poly 3D dungeon environment prop, Dark Gothic Fantasy RPG asset, chunky sculpted stone and gold geometry, ancient upright gothic hero level waystone stele engraved with bright glowing golden-cyan upward chevron runes inside circular bronze halo frame, sturdy stepped mossy stone base, clean solid modular game prop, isometric 3/4 front view, centered full object with margins, isolated on solid flat dark charcoal background (#1e1e22), soft studio lighting, no cast shadows, no text, no watermark
```

---

## 3. Iconos 2D para el Selector de Mazmorras, Nivel del Héroe y Modificadores (13 Iconos)

Guardar en `c:\proyectos\Dreadvault\imagenes\mazmorras\iconos\`:

### 3.1. Emblemas de las 5 Mazmorras (Menú Selector por Niveles)
* **`dungeon_crypt.png`** *(Cripta del Hierro Oxidado — Nv. 1–10)*:
```text
Dark Gothic Fantasy RPG game UI icon, rich grimdark painted fantasy illustration, crisp iconic silhouette, weathered iron and stone with dramatic rim lighting, heavy rusted iron dungeon archway gate crowned with an iron prisoner skull crest and warm flickering torch embers behind bars, centered composition filling 80% of square frame, isolated on pure dark obsidian mist background (#0c0b0e), warm amber rim glow, no card border, no UI frame, no text, no watermark
```
* **`dungeon_catacombs.png`** *(Catacumbas Pestilentes — Nv. 10–20)*:
```text
Dark Gothic Fantasy RPG game UI icon, rich grimdark painted fantasy illustration, crisp iconic silhouette, weathered bone and bronze with dramatic rim lighting, ancient catacomb skull crest wreathed in toxic emerald plague smoke rising around mossy broken tomb arch, centered composition filling 80% of square frame, isolated on pure dark obsidian mist background (#0c0b0e), eerie green glow, no card border, no UI frame, no text, no watermark
```
* **`dungeon_cloister.png`** *(Claustro de Ceniza — Nv. 20–30)*:
```text
Dark Gothic Fantasy RPG game UI icon, rich grimdark painted fantasy illustration, crisp iconic silhouette, charred volcanic stone and forged iron with dramatic rim lighting, cracked black basalt cathedral arch engulfed in blazing molten orange-red embers and glowing volcanic shield crest, centered composition filling 80% of square frame, isolated on pure dark obsidian mist background (#0c0b0e), fiery orange aura, no card border, no UI frame, no text, no watermark
```
* **`dungeon_abyss.png`** *(Abismo Carmesí — Nv. 30–40)*:
```text
Dark Gothic Fantasy RPG game UI icon, rich grimdark painted fantasy illustration, crisp iconic silhouette, blood obsidian and jagged iron with dramatic rim lighting, spiked crimson gothic crown and overflowing blood chalice crest framed by dark red mist fissures, centered composition filling 80% of square frame, isolated on pure dark obsidian mist background (#0c0b0e), deep scarlet glow, no card border, no UI frame, no text, no watermark
```
* **`dungeon_throne.png`** *(Trono del Dreadvault — Nv. 40–50)*:
```text
Dark Gothic Fantasy RPG game UI icon, rich grimdark painted fantasy illustration, crisp iconic silhouette, royal obsidian gold and crystal with dramatic rim lighting, dark demon king spiked throne crest housing a blazing violet and blood-crimson soul diamond above crossed halberds, centered composition filling 80% of square frame, isolated on pure dark obsidian mist background (#0c0b0e), majestic purple-crimson glow, no card border, no UI frame, no text, no watermark
```

### 3.2. Sistema de Nivel del Héroe, Dificultad Pesadilla y Peligros
* **`icon_hero_level.png`** *(Emblema de Nivel del Caballero)*:
```text
Dark Gothic Fantasy RPG game UI icon, rich grimdark painted fantasy illustration, crisp iconic silhouette, gold and steel knight helm crest behind upward radiant golden sword wings inside hexagonal medallion, centered composition filling 80% of square frame, isolated on pure dark obsidian mist background (#0c0b0e), warm golden radiance, no card border, no UI frame, no text, no watermark
```
* **`icon_xp_orb.png`** *(Orbe / Esencia de Experiencia)*:
```text
Dark Gothic Fantasy RPG game UI icon, rich grimdark painted fantasy illustration, crisp iconic silhouette, luminous faceted arcane cyan-gold soul crystal orb swirling with upward spirit light trails inside delicate antique bronze ring, centered composition filling 80% of square frame, isolated on pure dark obsidian mist background (#0c0b0e), bright gold-cyan glow, no card border, no UI frame, no text, no watermark
```
* **`badge_nightmare.png`** *(Sello de Dificultad Pesadilla)*:
```text
Dark Gothic Fantasy RPG game UI icon, rich grimdark painted fantasy illustration, crisp iconic silhouette, terrifying horned crimson iron demon skull emblem wreathed in blazing purple and blood-red hellfire aura, centered composition filling 80% of square frame, isolated on pure dark obsidian mist background (#0c0b0e), fierce red-violet aura, no card border, no UI frame, no text, no watermark
```
* **`badge_skull_danger.png`** *(Indicador de Peligro: Nivel Insuficiente)*:
```text
Dark Gothic Fantasy RPG game UI icon, rich grimdark painted fantasy illustration, crisp iconic silhouette, fractured crimson bone skull backed by two crossed jagged rusted daggers warning sigil, centered composition filling 80% of square frame, isolated on pure dark obsidian mist background (#0c0b0e), ominous red glow, no card border, no UI frame, no text, no watermark
```
* **`hazard_poison_cloud.png`** *(Modificador: Gas Pestilente de Catacumbas)*:
```text
Dark Gothic Fantasy RPG game UI icon, rich grimdark painted fantasy illustration, crisp iconic silhouette, cracked iron plague grate oozing bright toxic emerald mist tendrils and green skull vapor wisps, centered composition filling 80% of square frame, isolated on pure dark obsidian mist background (#0c0b0e), toxic green mist aura, no card border, no UI frame, no text, no watermark
```
* **`hazard_magma_tile.png`** *(Modificador: Erupciones del Claustro)*:
```text
Dark Gothic Fantasy RPG game UI icon, rich grimdark painted fantasy illustration, crisp iconic silhouette, shattered obsidian volcanic floor slab erupting bright orange molten lava flames and glowing cinders, centered composition filling 80% of square frame, isolated on pure dark obsidian mist background (#0c0b0e), fierce ember glow, no card border, no UI frame, no text, no watermark
```
* **`hazard_blood_totem.png`** *(Modificador: Tótems de Sangre del Abismo)*:
```text
Dark Gothic Fantasy RPG game UI icon, rich grimdark painted fantasy illustration, crisp iconic silhouette, cursed stone blood obelisk radiating pulsing scarlet blood aura rings over dark iron spikes, centered composition filling 80% of square frame, isolated on pure dark obsidian mist background (#0c0b0e), crimson blood glow, no card border, no UI frame, no text, no watermark
```
* **`hazard_void_pillar.png`** *(Modificador: Descargas del Trono)*:
```text
Dark Gothic Fantasy RPG game UI icon, rich grimdark painted fantasy illustration, crisp iconic silhouette, obsidian void pylon discharging blazing neon-violet arcane lightning bolts across jagged crystal tip, centered composition filling 80% of square frame, isolated on pure dark obsidian mist background (#0c0b0e), deep purple glow, no card border, no UI frame, no text, no watermark
```

---

## 4. Resumen de Flujo Siguiente

1. Revisa este listado y dime si te gustan estos **18 nuevos enemigos/jefes**, **22 piezas de ambientación/trampas** y **13 iconos de selector/nivel**.
2. Si quieres quitar, añadir o cambiar algún enemigo o mecánica de mazmorra, lo ajustamos antes de que empieces a generar las imágenes/modelos.
3. En cuanto apruebes el contenido (o apenas subas las primeras tandas a `nuevo/` y `imagenes/mazmorras/`), procedemos a implementar la **Opción C completa**:
   * **Sistema de Nivel del Héroe (Nv. 1–50)** con barra de **XP** en HUD, subida de nivel en combate con curación/estallido de luz y stats persistentes.
   * **Selector visual de las 5 Mazmorras por Nivel** + advertencia de nivel recomendado + **Modo Pesadilla** desbloqueable por acto.
   * **Reglas ambientales únicas por mazmorra** e integración automática de todos los nuevos enemigos, jefes, props y trampas cuando estén listos.
