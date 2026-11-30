# Opciones de integración externa

Este archivo documenta la integración de Hyprland que ya está instalada en tu configuración. El bloque correspondiente está separado y marcado dentro de `~/.config/hypr/modules/input.lua`.

## Estado de esta instalación

El seguimiento continuo está instalado en `~/.config/hypr/modules/input.lua`, dentro del bloque visible `ISLAND DINÁMICA — GESTOS DEL TOUCHPAD`. Edita ese bloque para cambiar dedos, direcciones o frecuencia. El resto del archivo no forma parte de los controles del island. Para cambiar la distancia mínima necesaria para pasar de pista, busca `56` en `EarbudIsland.qml` dentro de `finishSwipe`.

## Seguimiento continuo del gesto horizontal

La isla limita el desplazamiento recibido al ancho del panel, aplica una máscara redondeada y desvanece el contenido al llegar al borde. También ignora actualizaciones `swipeTo` recibidas después de `swipeFinish`/`swipeCancel`. El bloque externo sigue enviando actualizaciones cada 25 ms con un proceso `qs` por actualización; si en gestos rápidos aparecen saltos por llamadas fuera de orden, la solución completa es coalescer el envío y adjuntar un identificador de secuencia por gesto dentro del bloque marcado. Esa optimización pertenece a la configuración de Hyprland y requiere editar ese archivo externo.

Esta es la configuración instalada por si quieres consultarla o reconstruirla:

```lua
local islandSwipe = { distance = 0, lastSent = 0 }
local islandDownDistance = 0
local islandDownExpandThreshold = 140
local islandUpDistance = 0
local islandUpHideThreshold = 140
local islandSwipeUpdateMs = 25 -- Menor = movimiento más fluido y más mensajes IPC.
local islandSwipeFingers = 3

hl.gesture({
    fingers = islandSwipeFingers,
    direction = "horizontal",
    action = {
        start = function(event)
            islandSwipe.distance = 0
            islandSwipe.lastSent = event.time_ms
            hl.exec_cmd("qs -n -p /home/fokus/island-shell ipc call island swipeStart")
        end,
        update = function(event)
            islandSwipe.distance = islandSwipe.distance + event.delta.x
            if event.time_ms - islandSwipe.lastSent >= islandSwipeUpdateMs then
                islandSwipe.lastSent = event.time_ms
                hl.exec_cmd("qs -n -p /home/fokus/island-shell ipc call island swipeTo " .. math.floor(islandSwipe.distance))
            end
        end,
        finish = function(event)
            if event.cancelled then
                hl.exec_cmd("qs -n -p /home/fokus/island-shell ipc call island swipeCancel")
            else
                hl.exec_cmd("qs -n -p /home/fokus/island-shell ipc call island swipeFinish " .. math.floor(islandSwipe.distance))
            end
            islandSwipe.distance = 0
        end
    },
})

hl.gesture({ fingers = islandSwipeFingers, direction = "down", action = {
    start = function(event) islandDownDistance = 0 end,
    update = function(event) islandDownDistance = islandDownDistance + math.max(0, event.delta.y) end,
    finish = function(event)
        if not event.cancelled then
            local command = islandDownDistance >= islandDownExpandThreshold and "expandFully" or "expand"
            hl.exec_cmd("qs -n -p /home/fokus/island-shell ipc call island " .. command)
        end
        islandDownDistance = 0
    end,
} })

hl.gesture({ fingers = islandSwipeFingers, direction = "up", action = {
    start = function(event) islandUpDistance = 0 end,
    update = function(event) islandUpDistance = islandUpDistance + math.max(0, -event.delta.y) end,
    finish = function(event)
        if not event.cancelled then
            local command = islandUpDistance >= islandUpHideThreshold and "hide" or "collapse"
            hl.exec_cmd("qs -n -p /home/fokus/island-shell ipc call island " .. command)
        end
        islandUpDistance = 0
    end,
} })

-- Conserva el cambio de espacio de trabajo con cuatro dedos.
hl.gesture({ fingers = 4, direction = "horizontal", action = "workspace" })
```

El gesto horizontal de tres dedos cambia pistas y anima el contenido dentro de la isla. Hacia abajo, un gesto corto muestra la isla compacta y uno de al menos 140 unidades la expande; hacia arriba, uno corto pliega y luego oculta, y uno largo (140 unidades) la oculta directamente. El gesto horizontal de cuatro dedos conserva el cambio de espacio de trabajo. Hyprland admite acciones Lua con `start`, `update` y `finish`; consulta su [documentación oficial](https://wiki.hypr.land/configuring/core/binds/gestures/) antes de adaptar la configuración.

## Inicio automático

Si quieres que Quickshell se inicie con Hyprland, añade manualmente esta línea a tu módulo de inicio y cambia la ruta por la ubicación del clon:

```lua
hl.exec_cmd("qs -n -p /ruta/a/island-shell")
```
