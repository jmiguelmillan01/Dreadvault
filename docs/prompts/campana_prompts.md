# Dreadvault — Prompts de Imágenes para Expansión Campaña, Tienda, Espadas y Botín

Este documento reúne todos los **prompts listos para copiar y pegar** para generar las imágenes de referencia 3D (estética **Retro PS1 / *Dread Delusion* / *Quake*** fácil de modelar en Blender) y los **iconos 2D de interfaz** (estilo oscuro pintado a mano de `assets/icons/`) para la gran actualización de **Modo Campaña** de **Dreadvault**.

---

## 0. Resumen del Nuevo Diseño de Campaña (Decisiones Cerradas)

1. **Pisos Multi-Sala (Opción A):** Cada piso se expande en **2 a 4 cámaras interconectadas** por pasillos y arcos de piedra dentro de los 5 Actos (50 pisos), con cajas/barriles/urnas destructibles, emboscadas y guardián final de piso.
2. **El Mercader Errante en Salas Seguras:** Aparece en **Salas Seguras cada 3 pisos** (`3, 6, 9, 12...`) y **justo antes de cada Jefe** (`9, 19, 29, 39, 49`, o sala previa al Jefe en pisos `10, 20, 30, 40, 50`) para vender todo el botín enemigo, recargar **Frascos de Sangre (`[Q]`)**, forjar/comprar **Espadas** y adquirir reliquias específicas con Oro.
3. **Varias Espadas con estilo propio (`5` armas):** Espada del Vigía (inicial equilibrada), Mandoble de Ceniza (pesada y largo alcance), Sable Espectral (veloz y crítico), Hoja Vampírica Carmesí (robo de vida con penalización) y Espada Rúnica de Tormenta (proyectil en el 3er giro).
4. **Cofres y Dificultad Rebalanceados:**
   - No todos los pisos dan cofre de reliquia: se alternan **Cofres de Oro/Botín** con **Cofres de Reliquia** (cada 2–3 pisos o salas con enemigos Élite).
   - Límite de **6 ranuras activas de reliquias** (puedes reemplazar una antigua al coger otra) y **Reliquias Malditas** con riesgo real.
   - Enemigos **Élite** (aura dorada/púrpura, más vida y agresividad, doble botín) a partir del Acto 1 avanzado.

---

## 1. Reglas de Estilo y Carpetas de Destino

### A) Para Modelos 3D (`c:\proyectos\Dreadvault\imagenes\campana\models\`)
Genera imágenes **limpias y geométricas** para que su conversión a Blender (`.glb`) quede **1:1** sin micro-detalles imposibles:
* **Prefijo 3D Maestro:**
  `Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail,`
* **Sufijo 3D Maestro:**
  `simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 front studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark`
* **Negative Prompt (3D):**
  `high poly, intricate filigree, tiny chains, individual fingers, realistic teeth, complex wrinkles, ornate carvings, micro-details, photorealistic, realistic metal scratches, cluttered background, shadows, motion blur, cropped, text, watermark`

### B) Para Iconos 2D de UI / Tienda / Inventario (`c:\proyectos\Dreadvault\imagenes\campana\icons\`)
Mismo estilo exacto de [sharp_edge.png](file:///c:/proyectos/Dreadvault/assets/icons/relics/sharp_edge.png) y [abyss_pact.png](file:///c:/proyectos/Dreadvault/assets/icons/relics/abyss_pact.png):
* **Prefijo Icono Maestro:**
  `Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting,`
* **Sufijo Icono Maestro:**
  `centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), subtle embers or magical aura glow, no border frame, no UI elements, no text, no watermark`
* **Negative Prompt (Iconos):**
  `white background, text, numbers, border frame, card template, hands holding object, multiple unrelated items, blurry, low contrast, watermark`

---

## 2. Prompts 3D — Mercader Errante y Salas Seguras (`imagenes\campana\models\`)

### 2.1. `npc_merchant.jpg` — El Mercader Errante (NPC con Armature para Blender)
* **Uso en juego:** Vendedor ambulante en las Salas Seguras (cada 3 pisos y antes de Jefes).
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, stylized wandering gothic dungeon merchant NPC character, wearing a chunky dark brown and burgundy hooded traveler cloak, simple brass mask with two warm glowing amber lens eyes under deep hood, oversized rectangular leather traveler backpack strapped on back with a small round pot and rolled scroll tied on top, simple lantern hanging at hip, sturdy boots, neutral standing A-pose with arms cleanly separated, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 front studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 2.2. `merchant_stall.jpg` — Puesto de Tienda y Yunque de Forja
* **Uso en juego:** Mesa/yunque junto al Mercader donde el jugador interactúa (`[E]`) para abrir la Tienda, vender botín y forjar espadas.
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, compact dungeon merchant shop table and small blacksmith anvil prop, sturdy dark weathered oak wooden counter draped with a simple dark crimson cloth runner, small brass balance scale and open wooden coin box on top of table, chunky dark iron anvil beside the table with glowing orange ember coal bucket, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 front studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 2.3. `safe_campfire.jpg` — Hoguera del Santuario Seguro
* **Uso en juego:** Punto cálido de descanso en las Salas Seguras que restaura un poco de escudo/luz ambiental.
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, compact gothic dungeon sanctuary stone campfire ring, octagonal ring of chunky grey cobblestone blocks, three crossed charred dark wooden logs in the center over flat glowing orange-red ember bed, a single short rusted iron sword planted upright beside the stones, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 front studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

## 3. Prompts 3D — Nuevas Espadas Equipables (`imagenes\campana\models\`)

> **Nota para modelado 3D:** Pide vista **frontal plana o vertical limpia**, empuñadura abajo y punta arriba para acoplarlas directo al hueso `Arm_R` del Caballero.

### 3.1. `sword_greatsword_ash.jpg` — Mandoble de Ceniza (Arma Pesada)
* **Gameplay:** Daño alto (+45%), +40% alcance, gran empuje al golpear, velocidad de ataque -18%.
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single heavy gothic two-handed ash greatsword weapon standing vertically tip pointing straight up, wide thick charred dark iron blade with two chunky notched serrations near the base and a bright glowing orange lava seam down the center, thick angular rusted iron crossguard, dark wrapped leather long grip and blocky pommel, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, straight front orthographic view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 3.2. `sword_spectral_saber.jpg` — Sable Espectral (Arma Ligera Veloz)
* **Gameplay:** Velocidad de ataque +35%, +18% Crítico, -15% alcance, estela azul cian.
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single sleek low-poly spectral phantom saber sword standing vertically tip pointing up, slightly curved slender faceted pale steel and glowing cyan energy blade, simple dark gunmetal crescent knuckle guard, compact dark leather hilt, clean geometric edges, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, straight front orthographic view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 3.3. `sword_crimson_vampire.jpg` — Hoja Vampírica Carmesí (Arma Maldita)
* **Gameplay:** Cura +2 HP por crítico y +3 HP por baja, pero reduce tu vida máxima un `-15%`.
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single gothic cursed vampire broadsword standing vertically tip pointing up, angular black forged iron double-edged blade with a glowing crimson ruby vein down the center spine, simple bat-wing shaped dark iron crossguard with a single faceted red crystal in the middle, dark red wrapped hilt, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, straight front orthographic view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 3.4. `sword_runic_storm.jpg` — Espada Rúnica de Tormenta (Arma Arcana / Jefe)
* **Gameplay:** El tercer golpe giratorio (`Attack_3`) lanza un arco eléctrico/arcano penetrante hacia adelante.
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single ornate geometric runic storm knight sword standing vertically tip pointing up, sturdy dark blue-steel broad blade featuring three simple glowing violet-purple rune diamond bars along the flat, thick tarnished antique gold angular crossguard, dark grip with diamond gold pommel, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, straight front orthographic view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

## 4. Prompts 3D — Objetos Destructibles, Drops Físicos y Piezas de Pisos Conectados (`imagenes\campana\models\`)

### 4.1. `prop_barrel.jpg` — Barril Destructible
* **Uso en juego:** Se rompe de 1 golpe de espada soltando monedas, botín vendible o polvo curativo.
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single sturdy octagonal medieval dungeon wooden supply barrel, weathered dark oak plank staves held by two thick rusted iron metal bands, simple solid flat lid, chunky low-poly proportions, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 isometric studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 4.2. `prop_urn.jpg` — Urna Funeraria Destructible
* **Uso en juego:** Se rompe con espada o dash; alta probabilidad de soltar trofeos o frascos pequeños.
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single ancient dungeon stone funerary urn pot, low-poly octagonal weathered grey-brown terracotta and stone vase with thick rimmed neck, two small chunky loop handles on sides and one simple painted dark gold band around belly, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 isometric studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 4.3. `chest_gold.jpg` — Cofre de Botín / Monedas (Para rebalanceo de pisos normales)
* **Uso en juego:** Reemplaza a las reliquias gratuitas en los pisos intermedios, dando Oro + Material para vender + probabilidad de Frasco de Sangre.
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single compact medieval bronze-trimmed wooden coin stash chest, dark aged oak box with thick dull tarnished gold corner bands and a simple open crack showing chunky shiny gold coin blocks inside, no skull lock, sturdy simple low-poly shape, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 isometric studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 4.4. `drop_coin_pouch.jpg` — Drop 3D: Bolsa de Monedas de Oro
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single chunky low-poly tied brown leather coin pouch with two thick shiny gold octagonal coins resting against the base, bright unmistakable collectible loot silhouette, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 isometric studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 4.5. `drop_loot_relic.jpg` — Drop 3D: Trofeo / Material Vendible de Enemigo
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single glowing low-poly dungeon monster trophy crystal bundle, faceted glowing amber-emerald shard strapped onto a small dark leather and brass relic satchels base, unmistakable collectible silhouette, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 isometric studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 4.6. `drop_blood_flask.jpg` — Drop 3D: Frasco de Sangre (Poción `[Q]`)
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single chunky octagonal gothic healing potion glass bottle filled with glowing bright crimson blood liquid, thick iron collar neck and blocky cork stopper, clean faceted glass geometry, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 isometric studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 4.7. `drop_boss_core.jpg` — Drop 3D: Núcleo del Guardián (Botín de Jefe)
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single imposing faceted octagonal glowing crimson boss heart core crystal encased inside two simple dark rusted iron cage rings, unmistakable high-value collectible relic prop, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 isometric studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 4.8. `corridor_segment.jpg` — Tramo de Pasillo Conectado (Pisos Multi-Sala)
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single modular gothic stone dungeon corridor bridge segment, rectangular cracked dark flagstone floor slab flanked by low thick weathered stone side walls and two chunky square stone columns at the entry, open top with no roof ceiling, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 isometric studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 4.9. `locked_gate_arch.jpg` — Arco Divisor entre Sub-Salas
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single wide gothic dungeon inner stone archway gate separating connected rooms, two thick weathered dark stone pillars supporting a pointed angular arch top with one glowing red runic keystone diamond in the center and simple thin iron barrier bars inside opening, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 front studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

## 5. Prompts de Iconos 2D para Tienda, Botín, Espadas y Reliquias Malditas (`imagenes\campana\icons\`)

### 5.1. Iconos de Botín Vendible (lo que tiran los enemigos al morir)

#### 1) `loot_skeleton_skull.png` — Cráneo Fracturado *(Drop de Esqueleto — Valor: 12 Oro)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, aged cracked yellowing human bone skull trophy wrapped with a rusted iron band and faint golden tooth glint, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), subtle embers or magical aura glow, no border frame, no UI elements, no text, no watermark
```

#### 2) `loot_archer_arrowhead.png` — Punta Rúnica *(Drop de Arquero — Valor: 18 Oro)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, sharp dark forged iron arrowhead etched with glowing emerald green wind runes and bound feathers at base, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), subtle green arcane mist glow, no border frame, no UI elements, no text, no watermark
```

#### 3) `loot_necro_tome.png` — Grimorio Rasgado *(Drop de Nigromante — Valor: 28 Oro)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, tattered ancient dark purple leather necromancer spellbook clasped in rusted iron with a glowing toxic green skull sigil on the cover, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), subtle emerald smoke wisps, no border frame, no UI elements, no text, no watermark
```

#### 4) `loot_brute_plate.png` — Placa de Acero Oscuro *(Drop de Verdugo — Valor: 35 Oro)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, heavy dented dark iron executioner shoulder plate armor piece with thick spikes and dried crimson stains, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), subtle hot forge sparks, no border frame, no UI elements, no text, no watermark
```

#### 5) `loot_wraith_essence.png` — Esencia Espectral *(Drop de Espectro — Valor: 42 Oro)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, ornate dark iron glass phylactery flask swirling inside with luminous cyan ghostly spirit smoke, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), ethereal cold blue rim glow, no border frame, no UI elements, no text, no watermark
```

#### 6) `loot_boss_heart.png` — Núcleo del Guardián *(Drop de Jefes — Valor: 150 Oro / Material de Forja)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, blazing faceted crimson boss heart ruby crystal bound inside dark spiked black iron rings radiating fiery golden sparks, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), dramatic crimson fire aura, no border frame, no UI elements, no text, no watermark
```

---

### 5.2. Iconos de Espadas para la Tienda y el HUD de Campaña

#### 1) `icon_sword_iron.png` — Espada del Vigía *(Inicial)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, classic weathered steel knight arming sword diagonally framed with sturdy iron crossguard and leather grip, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), subtle cool steel glint and warm torch sparks, no border frame, no UI elements, no text, no watermark
```

#### 2) `icon_sword_ash.png` — Mandoble de Ceniza *(Compra: 140 Oro)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, colossal blackened iron serrated greatsword glowing from within with molten orange magma veins and rising ash embers, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), fiery orange rim glow, no border frame, no UI elements, no text, no watermark
```

#### 3) `icon_sword_spectral.png` — Sable Espectral *(Compra: 165 Oro)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, razor-sharp curved ghostly saber forged from translucent ice-cyan spirit steel trailing luminous mist ribbons, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), bright cyan phantom aura, no border frame, no UI elements, no text, no watermark
```

#### 4) `icon_sword_crimson.png` — Hoja Vampírica Carmesí *(Compra: 220 Oro)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, wicked dark obsidian vampire broadsword with glowing crimson blood runic fuller and bat-wing iron guard dripping faint red energy, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), deep red mist aura, no border frame, no UI elements, no text, no watermark
```

#### 5) `icon_sword_storm.png` — Espada Rúnica de Tormenta *(Desbloqueo / Compra: 320 Oro + 1 Núcleo de Jefe)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, royal dark blue-steel greatsword inlaid with antique gold guard and three crackling purple lightning runes along the blade, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), electric violet sparks aura, no border frame, no UI elements, no text, no watermark
```

---

### 5.3. Iconos de Tienda y Reliquias Malditas (Rebalanceo Estratégico)

#### 1) `icon_blood_flask.png` — Frasco de Sangre *(Consumible `[Q]`, máx. 3 cargas)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, thick faceted dark gothic crystal potion vial brimming with luminous crimson healing elixir, iron wire collar and wax seal stopper, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), warm ruby glow, no border frame, no UI elements, no text, no watermark
```

#### 2) `icon_whetstone_forge.png` — Piedra de Afilar del Herrero *(Mejora de Espada `+1` a `+5`)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, ancient runic sharpening whetstone block glowing with amber forge runes beside two flying metallic sparks and miniature blacksmith hammer head, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), golden ember glow, no border frame, no UI elements, no text, no watermark
```

#### 3) `curse_glass_cannon.png` — Reliquia Maldita: Filo de Cristal *(`+35% Daño` / `-20% Vida Máx.`)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, cracked razor-sharp crimson-tinted glass dagger blade floating inside a broken dark iron ring dripping sparks, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), fierce crimson and white rim glow, no border frame, no UI elements, no text, no watermark
```

#### 4) `curse_heavy_gambit.png` — Reliquia Maldita: Pacto del Coloso *(`+45 Vida y +20% Armadura` / `-12% Velocidad`)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, massive chained dark iron tower shield padlock cracked with molten bronze lines and heavy iron shackles, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), heavy amber rim light, no border frame, no UI elements, no text, no watermark
```

#### 5) `curse_greed_idol.png` — Reliquia Maldita: Ídolo de Avaricia *(`+50% Oro de Drops` / `Enemigos +15% Daño`)*
```text
Dark Gothic Fantasy RPG game item icon, rich grimdark painted fantasy illustration, crisp bold silhouette, metallic iron and weathered stone textures, dramatic warm rim lighting, eerie tarnished antique gold demon coin idol statuette with glowing ruby eyes clutching golden coins, centered single object filling 75% of square frame, isolated on pure dark pitch-black obsidian mist background (#0c0b0e), ominous gold and blood-red aura, no border frame, no UI elements, no text, no watermark
```

---

## 6. Resumen Rápido de Balance y Siguientes Pasos

| Categoría | Cantidad de Prompts | Carpeta Destino |
| :--- | :---: | :--- |
| **Mercader y Sala Segura** (3D) | 3 | `imagenes\campana\models\` |
| **Nuevas Espadas** (3D) | 4 | `imagenes\campana\models\` |
| **Destructibles, Drops y Pasillos** (3D) | 9 | `imagenes\campana\models\` |
| **Botín Vendible, Espadas y Maldiciones** (Iconos 2D) | 16 | `imagenes\campana\icons\` |

1. Genera o sube las imágenes en `c:\proyectos\Dreadvault\imagenes\campana\models\` e `imagenes\campana\icons\` (o pídeme si quieres que yo mismo genere algún grupo).
2. Cuando estén listas, modelamos las piezas nuevas en Blender con animaciones NLA (Mercader, Espadas, Destructibles, Drops y Pasillos) y construimos los sistemas de **Pisos Multi-Sala (Opción A)**, **Salas Seguras + Comerciante**, **Selector/Forja de Espadas**, **Botín físico** y **Rebalanceo de Cofres y Enemigos Élite**.
