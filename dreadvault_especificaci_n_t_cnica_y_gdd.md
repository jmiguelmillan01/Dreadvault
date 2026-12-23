# Dreadvault — Especificación Técnica y GDD (MVP)

## 1. Visión General

* **Título:** Dreadvault
* **Género:** Roguelike / *Dungeon Crawler* isométrico de acción rápida.
* **Motor:** Godot 4.3+ (GDScript con tipado estático).
* **Dirección de Arte:** **Fantasía Oscura Gótica / Retro PS1-PS2** (referencias: *Diablo I/II*, *Dread Delusion*, *Vagrant Story*).
* **Flujo de Arte:** Generación asistida con Antigravity (Prompts de imágenes de referencia $\rightarrow$ Modelos 3D `.glb`).
* **Objetivo del MVP:** Un bucle jugable de exploración por salas: entrar a una sala $\rightarrow$ derrotar enemigos $\rightarrow$ abrir cofre / elegir 1 de 3 mejoras $\rightarrow$ cruzar la puerta hacia la siguiente sala (con pantalla de *Game Over* y reinicio rápido de partida).

## 2. Estructura de Carpetas del Proyecto

```
dreadvault/
├── project.godot
├── dreadvault_asset_prompts.md  # Archivo a generar por Antigravity con los prompts de imágenes
├── assets/
│   ├── models/
│   │   ├── modular/     # Pisos, muros, puertas, columnas (.glb)
│   │   ├── props/       # Cofres, trampas, rocas, antorchas (.glb)
│   │   └── characters/  # Héroe, enemigos, armas (.glb)
│   ├── audio/           # Golpes, dash, cofres, puertas
│   └── materials/       # Materiales rápidos para placeholders
├── scenes/
│   ├── Main.tscn        # Escena principal, gestor de salas y cámara
│   ├── Player.tscn      # Jugador con combate y dash
│   ├── Enemy.tscn       # Enemigo base (cuerpo a cuerpo)
│   ├── Room.tscn        # Plantilla de sala con puntos de spawn y puertas
│   ├── Chest.tscn       # Cofre interactuable que otorga mejoras
│   └── HUD.tscn         # Barra de vida, sala actual y panel de mejoras
└── scripts/
    ├── GameManager.gd   # Estado de la partida (sala actual, mejoras, reinicio)
    ├── Player.gd        # Movimiento, rotación al cursor, ataque y dash
    ├── Enemy.gd         # IA básica (perseguir, atacar, recibir daño)
    ├── Room.gd          # Control de oleadas y desbloqueo de puertas
    ├── Chest.gd         # Interacción y disparo del menú de mejoras
    └── HUD.gd           # Vida, contador de salas y tarjetas de mejora
```

## 3. Controles y Cámara (`project.godot`)

Configurar en el `InputMap`:

* `move_up`: `W` / Flecha Arriba
* `move_down`: `S` / Flecha Abajo
* `move_left`: `A` / Flecha Izquierda
* `move_right`: `D` / Flecha Derecha
* `attack`: Clic Izquierdo / `J`
* `dash`: `Espacio` / `Shift`
* `interact`: `E` (abrir cofres o cruzar puertas)

**Cámara:** `Camera3D` en perspectiva o proyección ortogonal con ángulo isométrico (rotación aproximada `-45°` en X y `45°` en Y) siguiendo suavemente al jugador mediante interpolación (`lerp`).

**Escala del mundo:** `1 unidad de Godot = 1 metro`. El kit modular de salas trabaja sobre una cuadrícula de **2x2 metros** por baldosa.

## 4. Mecánicas del MVP

### 4.1. Jugador (`Player.tscn`)

* **Nodo raíz:** `CharacterBody3D`.
* **Movimiento:** Desplazamiento en 8 direcciones relativo a la cámara isométrica.
* **Apuntado:** El personaje rota hacia la posición del cursor en el plano del suelo (usando *raycast* desde la cámara) o hacia la dirección de movimiento.
* **Combate:** Ataque cuerpo a cuerpo rápido usando un `Area3D` frontal (Hitbox) que se activa brevemente al atacar, aplica daño y un pequeño empuje (*knockback*) a los enemigos.
* **Dash:** Impulso corto con tiempo de recarga (*cooldown* de ~1.2s) e invulnerabilidad momentánea para esquivar ataques o trampas.
* **Estadísticas base:** Vida máxima (`100`), Daño (`20`), Velocidad (`6.0`).

### 4.2. Enemigos (`Enemy.tscn`)

* **Nodo raíz:** `CharacterBody3D` (con soporte opcional para `NavigationAgent3D` o persecución directa en salas abiertas para el MVP).
* **Máquina de estados simple:**
  1. `IDLE`: Espera hasta que el jugador entra a la sala.
  2. `CHASE`: Persigue al jugador a velocidad constante.
  3. `ATTACK`: Al estar a distancia de golpe, hace una breve pausa de aviso (*telegraph* visual cambiando de color) y ataca.
* **Feedback de daño:** Parpadeo blanco breve y retroceso al recibir un golpe; al llegar a `0` de vida desaparece y avisa a `Room.gd`.

### 4.3. Sistema de Salas y Progresión (`Room.gd` y `GameManager.gd`)

* Al iniciar una sala, las puertas se cierran y aparecen entre 3 y 6 enemigos en los `Marker3D` de *spawn* (escalando la cantidad según el número de sala).
* Cuando todos los enemigos de la sala son derrotados:
  * Aparece un **Cofre (`Chest.tscn`)** en el centro (o se habilita el que ya estaba).
  * Se desbloquea la **Puerta de Salida** hacia la siguiente sala.
* Al cruzar la puerta, el `GameManager` carga la siguiente sala (eligiendo al azar entre 2 o 3 diseños prearmados de `Room` para el MVP) y suma `+1` al contador de profundidad.

### 4.4. Cofres y Mejoras por Partida (`Chest.gd` y `HUD.gd`)

Al abrir un cofre, el juego se pausa brevemente y muestra **3 tarjetas aleatorias** en el HUD para elegir una:

* **Filo Afilado:** `+25%` de daño de ataque.
* **Botas Ligeras:** `+15%` de velocidad de movimiento.
* **Corazón de Piedra:** `+25` de vida máxima y cura `25` de vida actual.
* **Reflejos Rápidos:** `-25%` de enfriamiento (*cooldown*) del Dash.

## 5. Dirección de Arte y Pipeline con Antigravity $\rightarrow$ Godot

### 5.1. Estilo Visual Oficial: Fantasía Oscura Gótica / Retro PS1-PS2

* **Estética:** *Low-poly* oscuro con siluetas marcadas, proporciones ligeramente robustas y texturas de baja resolución con grano/desgaste (estilo PS1/PS2).
* **Paleta de colores:** Tonos apagados y terrosos — piedra húmeda gris oscuro, hierro oxidado, madera vieja, acentos de rojo sangre seco, fuego cálido en antorchas y verde espectral/dorado apagado para magia y botín.
* **Atmósfera en Godot (`WorldEnvironment`):**
  * Iluminación ambiental muy baja y oscura.
  * Niebla densa (`Fog` / `VolumetricFog`) oscura en los bordes de la sala para fundir el vacío.
  * Luces puntuales (`OmniLight3D`) cálidas y parpadeantes en antorchas y cofres para generar alto contraste dramático.

### 5.2. Instrucción para Antigravity (Generación de Prompts de Imágenes)

> **TAREA PREVIA AL MODELADO:** Antes de generar los modelos 3D, Antigravity debe crear un archivo llamado `dreadvault_asset_prompts.md` que contenga los **prompts detallados y consistentes** para generar las imágenes de referencia de cada uno de los *assets* listados en la sección 5.4.
>
> **Reglas para los prompts de imágenes:**
> * Todos los prompts deben compartir el mismo prefijo/sufijo de estilo (*Dark Gothic Fantasy, retro PS1/PS2 low-poly 3D game asset, Diablo aesthetic, muted grimdark color palette, weathered stone and rusted iron*).
> * Pedir fondo neutro/oscuro liso, iluminación clara sin sombras proyectadas fuertes y vista ortogonal o 3/4 limpia para facilitar la posterior conversión de imagen a modelo 3D.

### 5.3. Reglas Técnicas Obligatorias para Modelos 3D (`.glb`)

Una vez aprobadas las imágenes, al generar o exportar los modelos 3D exigir siempre:

* **Formato:** Exclusivamente `.glb` (glTF 2.0 binario con texturas embebidas).
* **Origen (`Origin`):** Siempre en la base inferior central (`0, 0, 0`) para que cada pieza apoye exacto sobre el suelo sin flotar ni enterrarse.
* **Escala real:** `1 unidad = 1 metro` (transformaciones aplicadas en `1, 1, 1`).
* **Orientación:** Frente mirando hacia `-Z` (estándar de Godot) para personajes, cofres y puertas.
* **Destino:** Guardar directo en `assets/models/modular/`, `props/` o `characters/`.

### 5.4. Lista de Piezas del Kit Modular MVP (Cuadrícula 2m x 2m)

1. `floor_tile.glb` (2m x 2m, grosor 0.2m — losas de piedra oscura agrietada con musgo/humedad).
2. `wall_straight.glb` (2m de ancho x 2.5m de alto — muro gótico de piedra desgastada).
3. `wall_corner.glb` (esquina de 2m x 2m).
4. `doorway.glb` (marco de arco gótico de 2m con reja de hierro oxidado separada para animar apertura).
5. `pillar.glb` (columna gótica rota/desgastada de 1m x 1m).
6. `torch_sconce.glb` (antorcha de pared de hierro forjado para iluminación).
7. `chest.glb` (cofre de madera oscura con herrajes de hierro oxidado; base y tapa separadas).
8. `spike_trap.glb` (trampa de piso de 2m x 2m con rejilla y púas metálicas oxidadas).
9. `hero_player.glb` (guerrero de fantasía oscura con armadura desgastada, espada y escudo — altura ~1.75m).
10. `enemy_skeleton.glb` (esqueleto guerrero oxidado con espada rota — altura ~1.75m).

## 6. Hoja de Ruta (Fases de Desarrollo)

* **Fase 1 (MVP Funcional):** Generar el proyecto en Antigravity con *placeholders* (cubos y cápsulas), combate, *dash*, 1 sala con enemigos, cofre con 3 mejoras, iluminación oscura/niebla y transición a siguiente sala.
* **Fase 2 (Prompts e Imágenes de Referencia):** Antigravity genera `dreadvault_asset_prompts.md` con todos los prompts consistentes en estilo Fantasía Oscura Gótica / PS1-PS2.
* **Fase 3 (Kit Modular 3D):** Convertir las imágenes a `.glb` respetando la escala de 2x2m, importarlas a Godot y reemplazar los *placeholders*.
* **Fase 4 (*Juice* y Sensación de Combate):** Añadir *hitstop* (pausa de 0.05s al golpear), temblor de cámara, partículas de polvo/chispas/sangre oscura, barras de vida flotantes y sonidos de impacto.
* **Fase 5 (Expansión):** Agregar un segundo tipo de enemigo (arquero o nigromante a distancia), trampas de púas activas en el suelo y una sala de Jefe al llegar a la sala 5.