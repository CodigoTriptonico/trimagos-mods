# Reglas del Pack Trimagos (para Agentes IA)

Estas son las reglas de diseño, UX y comportamiento que deben respetarse al modificar mods, configs o scripts de este repositorio (`CodigoTriptonico/trimagos-mods`).

## 1. UX, Menús y JEI
- **No llenar el juego de teclas nuevas:** siempre que sea posible, integrar las opciones dentro de los menús existentes de Minecraft (por ejemplo, el mezclador de sonidos dentro de *Música y Sonidos*) en lugar de exigir teclas separadas para cada mod.
- **Clic en slots vacíos restringidos (`jei-favoritos-servidor-26.3.jar`):** al hacer clic en un slot vacío que solo acepta ítems específicos (como *Upgrades* / mejoras), **NO** abrir la ventana de receta de crafteo encima. En su lugar, **filtrar la lista derecha de JEI** (usando `IIngredientFilter.setFilterText`) para mostrar ahí los ítems válidos que pueden entrar en ese slot.
- **Sin espacio muerto junto a JEI (`jei-favoritos-servidor-26.3.jar`):** los botones auxiliares de Tom's Storage (basurero / expulsor) deben ir dentro del hueco debajo del scroll de la terminal, sin registrar áreas de exclusión laterales cuando la papelera está cerrada para no recortar columnas de JEI.
- **Mensajes claros en lugar de errores genéricos:**
  - En *Advanced Wireless Terminal* (`Trimagos-Idiomas.zip` y botón WiFi en `jei-favoritos-servidor-26.3.jar`): mostrar `"Interfaz no conectada"` con la instrucción de vincularla (`Shift + Clic derecho` en el Crafting Terminal), nunca `"Invalid block"`.
  - En *Guía de Controles* (`guia-controles-26.3.jar`): al abrir conflictos `[!]`, mostrar **todos** los controles en conflicto de todas las categorías, evitar subtítulos cortados con `...` y mantener el arrastre del scroll con clic izquierdo sostenido.
- **Mezclador de Sonidos (`sonidos-trimagos-26.3.jar`):** organizar siempre en pestañas **Sonando ahora** (en vivo), **Por Mod** (con ícono real de ítem de cada mod, slider maestro por mod y sliders individuales) y **Modificados**. No usar listas planas sin agrupar.
- **Create Goggles (`goggles-procesado-26.3.jar`):** mostrar progreso de ventilador solo en ítems que realmente se estén procesando (`processedBy != null && processingTime > 0`) y posicionar el ícono sin tapar el nombre del ítem.

## 2. Gameplay y Servidor
- **Zonas seguras (`creepertweaks-26.3.jar` + `dificultad-centro-26.3.jar`):** las zonas seguras bloquean el *spawn* dentro, explosiones y destrucción de bloques, pero **NO deben borrar ni desaparecer enemigos o vehículos que spawnearon afuera y logren entrar** — si entran, el jugador los defiende normalmente.
- **Guerra del Heraldo (`dificultad-centro-26.3.jar`):**
  - Informar siempre las condiciones exactas al caer el Heraldo y el motivo exacto si se cancela.
  - Mostrar barra de progreso (`BossBar`) con enemigos restantes y estado del vehículo enemigo, aplicar *Glowing* a los últimos 3 enemigos y anunciar claramente la victoria o finalización de la guerra.
- **Hole Filler (`progreso-relleno-26.3.jar`):** debe mantenerse sincronizado en cliente y servidor (`mods/` y `servidor/mods/`). Debe evitar bloques `BlockCuring` huérfanos y curar automáticamente (y al clic derecho con mano vacía) cualquier bloque huérfano en tierra.

## 3. Actualizador y Manifiestos
- **Compatibilidad PowerShell 5.1 / 7:** `Actualizar-Trimagos-UI.ps1` y `Actualizar-Trimagos.ps1` deben normalizar el formato JSON a 2 espacios al verificar `config/jade/jade.json` (sin `history`) y `config/litematica.json` para no fallar la verificación final en Windows PowerShell 5.1.
- **Preservar esquema de manifiestos:** al editar `servidor/manifest.json`, conservar siempre los campos `id` y `version` de cada entrada además de `path`, `sha256` y `size`.