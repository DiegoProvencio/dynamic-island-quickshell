# Opciones de integración externa

Este archivo documenta la integración de Hyprland que ya está instalada en tu configuración. El bloque correspondiente está separado y marcado dentro de `~/.config/hypr/modules/input.lua`.

## Estado de esta instalación

El seguimiento continuo está instalado en `~/.config/hypr/modules/input.lua`, dentro del bloque visible `ISLAND DINÁMICA — GESTOS DEL TOUCHPAD`. Tres dedos en horizontal cambian la vista de la isla plegada (una sola orden `viewSwipe` al terminar el gesto); Super + tres dedos en horizontal cambian de canción, solo con la isla en la vista de música o en el reproductor. Edita ese bloque para cambiar dedos, direcciones o frecuencia. El resto del archivo no forma parte de los controles del island. Para cambiar la distancia mínima necesaria para pasar de pista, edita `trackSwipeThreshold` (56) en `EarbudIsland.qml`; la del cambio de vista es `viewSwipeThreshold` (60).

## Seguimiento continuo del gesto horizontal

La isla limita el desplazamiento recibido al ancho del panel, aplica una máscara redondeada y desvanece el contenido al llegar al borde. También ignora actualizaciones `swipeTo` recibidas después de `swipeFinish`/`swipeCancel`. El gesto de Super + tres dedos sigue enviando actualizaciones cada 25 ms con un proceso `qs` por actualización (el de tres dedos sin Super solo envía una orden al final); si en gestos rápidos aparecen saltos por llamadas fuera de orden, la solución completa es coalescer el envío y adjuntar un identificador de secuencia por gesto dentro del bloque marcado. Esa optimización pertenece a la configuración de Hyprland y requiere editar ese archivo externo.

Esta es la configuración instalada por si quieres consultarla o reconstruirla:

```lua
local islandSwipe = { distance = 0, lastSent = 0 }
local islandDownDistance = 0
local islandDownExpandThreshold = 140
local islandUpDistance = 0
local islandUpHideThreshold = 140
local islandSwipeUpdateMs = 25 -- Menor = movimiento más fluido y más mensajes IPC.
local islandSwipeFingers = 3

local islandView = { distance = 0 }

hl.gesture({
	fingers = islandSwipeFingers,
	direction = "horizontal",
	action = {
		start = function(event)
			islandView.distance = 0
		end,
		update = function(event)
			islandView.distance = islandView.distance + event.delta.x
		end,
		finish = function(event)
			if not event.cancelled then
				hl.exec_cmd("qs -n -p ~/island-shell ipc call island viewSwipe " .. math.floor(islandView.distance))
			end
			islandView.distance = 0
		end,
	}
})

hl.gesture({
	fingers = islandSwipeFingers,
	direction = "horizontal",
	mods = "SUPER",
	action = {
		start = function(event)
			islandSwipe.distance = 0
			islandSwipe.lastSent = event.time_ms
			hl.exec_cmd("qs -n -p ~/island-shell ipc call island swipeStart")
		end,
		update = function(event)
			islandSwipe.distance = islandSwipe.distance + event.delta.x
			if event.time_ms - islandSwipe.lastSent >= islandSwipeUpdateMs then
				islandSwipe.lastSent = event.time_ms
				hl.exec_cmd("qs -n -p ~/island-shell ipc call island swipeTo " .. math.floor(islandSwipe.distance))
			end
		end,
		finish = function(event)
			if event.cancelled then
				hl.exec_cmd("qs -n -p ~/island-shell ipc call island swipeCancel")
			else
				hl.exec_cmd("qs -n -p ~/island-shell ipc call island swipeFinish " .. math.floor(islandSwipe.distance))
			end
			islandSwipe.distance = 0
		end,
	}
})

hl.gesture({
	fingers = islandSwipeFingers,
	direction = "down",
	action = {
		start = function(event)
			islandDownDistance = 0
		end,
		update = function(event)
			islandDownDistance = islandDownDistance + math.max(0, event.delta.y)
		end,
		finish = function(event)
			if not event.cancelled then
				if islandDownDistance >= islandDownExpandThreshold then
					hl.exec_cmd("qs -n -p ~/island-shell ipc call island expandFully")
				else
					hl.exec_cmd("qs -n -p ~/island-shell ipc call island expand")
				end
			end
			islandDownDistance = 0
		end,
	},
})
hl.gesture({
	fingers = islandSwipeFingers,
	direction = "up",
	action = {
		start = function(event)
			islandUpDistance = 0
		end,
		update = function(event)
			islandUpDistance = islandUpDistance + math.max(0, -event.delta.y)
		end,
		finish = function(event)
			if not event.cancelled then
				if islandUpDistance >= islandUpHideThreshold then
					hl.exec_cmd("qs -n -p ~/island-shell ipc call island hide")
				else
					hl.exec_cmd("qs -n -p ~/island-shell ipc call island collapse")
				end
			end
			islandUpDistance = 0
		end,
	},
})

-- Mantén el cambio de espacio de trabajo en cuatro dedos.
hl.gesture({ fingers = 4, direction = "horizontal", action = "workspace" })
-- ================================================================
```

El gesto horizontal de tres dedos cambia pistas y anima el contenido dentro de la isla. Hacia abajo, un gesto corto muestra la isla compacta y uno de al menos 140 unidades la expande; hacia arriba, uno corto pliega y luego oculta, y uno largo (140 unidades) la oculta directamente. El gesto horizontal de cuatro dedos conserva el cambio de espacio de trabajo. Hyprland admite acciones Lua con `start`, `update` y `finish`; consulta su [documentación oficial](https://wiki.hypr.land/configuring/core/binds/gestures/) antes de adaptar la configuración.

## Inicio automático

Si quieres que Quickshell se inicie con Hyprland, añade manualmente esta línea a tu módulo de inicio y cambia la ruta por la ubicación del clon:

```lua
hl.exec_cmd("qs -n -p /ruta/a/island-shell")
```
