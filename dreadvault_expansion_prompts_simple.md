# Dreadvault — Prompts Simplificados de Imágenes para la Expansión (50 Pisos)

Este documento contiene los **prompts optimizados para modelado 3D sencillo** de los **8 assets de la expansión** (`imagenes/expansion/`).

A diferencia de los conceptos hiperdetallados anteriores, estos prompts generan referencias con **estética auténtica Retro PS1 / *Dread Delusion* / *Quake***: siluetas icónicas y legibles, formas geométricas limpias, bloques de color claros y **sin micro-detalles difíciles de modelar** (sin filigranas diminutas, sin cadenas colgantes, sin dedos individuales ni dientes diminutos). Así el modelo 3D en Blender quedará prácticamente **1:1 respecto a la imagen**.

---

## 1. Reglas de Estilo Compartidas (Low-Poly Fácil de Modelar)

* **Carpeta destino de las imágenes generadas:** `c:\proyectos\Dreadvault\imagenes\expansion\`
* **Presupuesto visual objetivo:** 150–450 triángulos (enemigos y props) / 500–800 triángulos (jefes).
* **Prefijo maestro:**
  `Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail,`
* **Sufijo maestro:**
  `simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 front studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark`
* **Negative Prompt (Copiar siempre si el generador lo admite):**
  `high poly, intricate filigree, tiny chains, individual fingers, realistic teeth, complex wrinkles, ornate carvings, micro-details, photorealistic, realistic metal scratches, cluttered background, shadows, motion blur, cropped, text, watermark`

---

## 2. Prompts de los 4 Enemigos Regulares

### 2.1. `enemy_archer.jpg` — Esqueleto Arquero (Low-Poly Simple)
* **Por qué es fácil de modelar:** Capucha cónica simple, caja torácica estilizada en un bloque limpio, carcaj cilíndrico y arco curvo de una sola pieza.
* **Prompt (Copiar y pegar):**
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, stylized undead skeleton archer character, simple angular dark pointed hood, stylized bone skull with two glowing green square eyes and simple solid jaw without tiny teeth, simple boxy stylized ribcage torso, cylindrical leather quiver with three simple arrow shafts on back, simple curved wooden bow held in left hand, simple solid bone arms and legs, neutral standing A-pose, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 front studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 2.2. `enemy_necromancer.jpg` — Nigromante de la Cripta (Low-Poly Simple)
* **Por qué es fácil de modelar:** Túnica en forma de cono limpio, capucha triangular lisa, máscara de calavera simple y báculo recto con orbe verde octogonal.
* **Prompt (Copiar y pegar):**
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, dark gothic cultist necromancer character, simple smooth cone-shaped dark purple-black hooded robe with clean angular hem, simple triangular pointed hood framing a smooth stylized bone skull mask with glowing green eyes, two simple angular rusted iron shoulder pads, simple mitten hands, holding a straight dark wooden staff topped with a single faceted glowing green crystal orb in right hand, neutral standing pose, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 front studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 2.3. `enemy_brute.jpg` — Verdugo de Hierro (Low-Poly Simple)
* **Por qué es fácil de modelar:** Torso y hombreras en bloques biselados robustos, yelmo cilíndrico con 3 barrotes, delantal plano y mazo rectangular pesado.
* **Prompt (Copiar y pegar):**
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, bulky heavy gothic executioner brute character, wide sturdy low-poly proportions, simple cylindrical rusted iron helmet with three thick vertical visor bars, large clean beveled rectangular iron shoulder pads with one thick spike each, simple dark rusted chestplate, plain tattered beige apron with dark red stains, thick solid arms and blocky fists, holding a massive chunky rectangular iron warhammer on a straight wooden handle in right hand, neutral standing A-pose, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 front studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 2.4. `enemy_wraith.jpg` — Espectro Segador (Low-Poly Simple)
* **Por qué es fácil de modelar:** Silueta icónica de fantasma encapuchado flotante en cono simple, rostro negro vacío con 2 ojos cian y guadaña limpia de 2 piezas.
* **Prompt (Copiar y pegar):**
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, hovering phantom reaper wraith character, simple floating dark blue-grey tattered cloak shaped like a clean angular cone with jagged bottom points, deep simple pointed hood with pitch-black shadow face and two bright glowing cyan eyes, simple flared cloak sleeves with stylized pale hands, holding a clean low-poly curved iron scythe on a straight wooden pole in right hand, neutral floating pose, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 front studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

## 3. Prompts de los 2 Jefes

### 3.1. `boss_warden.jpg` — Carcelero del Abismo (Jefe Pisos 10 / 20 / 30 / 40)
* **Por qué es fácil de modelar:** Armadura geométrica pesada sin cadenas pequeñas, yelmo simple con 2 cuernos gruesos, capa lisa y mandoble ancho con una franja naranja brillante.
* **Prompt (Copiar y pegar):**
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, imposing armored undead dark knight boss character, thick sturdy retro low-poly plate armor in dark weathered iron, simple angular greathelm with T-shaped dark visor, glowing orange eyes, and two thick simple upward-curved horns, broad beveled geometric shoulder pads, simple flat dark crimson back cape, solid gauntleted hands, holding a wide chunky dark steel greatsword with a single glowing orange line down the center of the blade in right hand, neutral standing heroic A-pose, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 front studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 3.2. `boss_dreadlord.jpg` — El Soberano del Dreadvault (Jefe Final Piso 50)
* **Por qué es fácil de modelar:** Corona simple de 3 puntas gruesas, calavera estilizada sin dientes diminutos, coraza limpia con 1 cristal rojo brillante al centro, alas de murciélago geométricas de 3 paneles planos y alabarda de formas limpias.
* **Prompt (Copiar y pegar):**
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, towering gothic demon overlord final boss character, stylized angular demon skull head with glowing red eyes and simple solid jaw without detailed individual teeth, bold simple three-pronged iron crown with two thick curved side horns, chunky dark iron chestplate with a single large glowing crimson crystal embedded in the center of the chest, broad angular shoulder armor, pair of clean low-poly bat-like wings made of simple flat dark brown angular panels and thick bone edges, solid armored boots, holding a clean geometric gothic iron halberd with a large simple axe blade and spear tip in right hand, neutral imposing standing A-pose, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 front studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

## 4. Prompts de los 2 Props de Recompensa e Interacción

### 4.1. `chest_epic.jpg` — Cofre de Reliquia Real (Low-Poly Simple)
* **Por qué es fácil de modelar:** Mismo volumen geométrico limpio que el cofre normal, pero en madera negra, 2 bandas doradas lisas y 1 gema roja grande en el centro (sin calaveras ni filigranas finas).
* **Prompt (Copiar y pegar):**
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single royal gothic relic treasure chest, clean rectangular dark ebony wood box with a simple arched low-poly lid, two thick smooth antique tarnished gold bands wrapping across the chest, simple golden front clasp holding a single large faceted glowing ruby red gem, chunky sturdy game prop proportions, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 isometric studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

### 4.2. `blood_shrine.jpg` — Altar de Sangre (Low-Poly Simple)
* **Por qué es fácil de modelar:** Pedestal cuadrado escalonado limpio, cáliz octogonal de hierro simple con sangre roja brillante y 4 velas cilíndricas en las esquinas.
* **Prompt (Copiar y pegar):**
```text
Authentic retro PS1 low-poly 3D game model, Dread Delusion and Quake 1 aesthetic, Dark Gothic Fantasy, simple chunky geometric shapes, clean flat-shaded polygons, bold readable silhouette, minimal surface detail, single gothic dungeon blood shrine altar prop, clean two-step square weathered dark stone pedestal with simple beveled edges, four simple cylindrical cream candles with small glowing orange flames on the four corners of the base, topped with a simple chunky octagonal rusted iron chalice bowl filled with glowing flat dark crimson blood, simple solid forms easy to model in 3D, no tiny ornaments, no filigree, no intricate engravings, muted grimdark color palette with low-resolution painted pixel textures, clean 3/4 isometric studio view, centered full asset with margins, isolated on a solid flat dark charcoal background (#1e1e22), soft even lighting, no cast shadows, no ground plane, no text, no watermark
```

---

## 5. Checklist Rápido Antes de Modelar

1. Guarda las nuevas imágenes generadas en `c:\proyectos\Dreadvault\imagenes\expansion\` con los nombres de las secciones 2, 3 y 4.
2. Verifica que cada imagen tenga **formas grandes y limpias** (sin micro-ornamentos ni dedos/dientes diminutos).
3. Avísame cuando las tengas (o si quieres que yo mismo regenere las 8 imágenes con estos prompts simplificados) y construimos los modelos 3D en Blender exactamente fieles a cada imagen.
