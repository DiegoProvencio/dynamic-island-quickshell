# Isla dinámica para Hyprland

Tu música, tus auriculares y tus ajustes rápidos en una píldora en lo alto de la pantalla, que crece cuando la necesitas, con sus avisos en tarjetas arriba a la derecha. Hecha con [Quickshell](https://quickshell.org).

[English](README.md) · **Español**

![La isla pasa de píldora a reproductor, centro de control y calendario](docs/images/hero.webp)

## Qué hace

- **Música.** Portada, título y letra sincronizada en la píldora; controles, espectro y la letra entera al abrirla. Funciona con cualquier reproductor MPRIS.
- **Auriculares.** Una tarjeta al conectarse, la carga de cada uno y una katana que parte la isla en dos cuando se van.
- **Centro de control.** Wi-Fi, Bluetooth, salida de sonido, energía, volumen, brillo (pantallas integradas), luz nocturna, no molestar y un temporizador. La cuenta atrás va en una cápsula junto a la isla que se vacía con el tiempo: púlsala para pausarla, o pasa el puntero para añadir minutos o cancelarla.
- **Calendario.** El mes de un vistazo, con páginas que se pasan. Conecta [Google Calendar](docs/google-calendar.es.md) para ver tu agenda al lado y elige qué calendarios y días destacan.
- **Indicadores.** Volumen, brillo, cargador y espacio de trabajo, sin otro programa.
- **Espacios de trabajo.** Puede vivir en el centro de tu barra y mostrarlos, y abrirse en una vista general con cada pantalla en pequeño.
- **Privacidad.** Un punto naranja si algo escucha por el micrófono y uno violeta si algo graba la pantalla. Púlsalos para ver qué aplicaciones escuchan y silenciar el micrófono.
- **Próximo evento.** Con Google Calendar conectado, un aviso a la hora de la notificación del evento, con un botón para unirse a su videollamada.
- **Educada.** Se aparta cuando una ventana llena la pantalla, y en reposo gasta un 0 % de CPU.

<p align="center">
  <img src="docs/images/player.webp" width="32%" alt="El reproductor">
  <img src="docs/images/control.webp" width="32%" alt="El centro de control">
  <img src="docs/images/calendar.webp" width="32%" alt="El calendario">
  <img src="docs/images/earbuds.webp" width="97%" alt="Los auriculares: puestos, uno en la caja y los dos dentro">
  <img src="docs/images/pills.webp" width="97%" alt="La píldora: espacios, reloj, auriculares, música, letra y temporizador">
</p>

## Instalación

Necesitas **Hyprland**, **Quickshell 0.3** o posterior (con Qt 6 y Qt5Compat) y **Python 3**.
Con Hyprland 0.57 o posterior funciona todo; con 0.56 o anterior [faltan algunas cosas](docs/hyprland.md#hyprland-056-or-earlier).
Lo demás es opcional: lo que no tengas se atenúa o no aparece, y el resto funciona.

```sh
git clone https://github.com/DiegoProvencio/dynamic-island-quickshell island-shell
cd island-shell
./install.sh            # comprueba qué tienes y enlaza la isla en ~/.config/quickshell
qs -c island-shell      # pruébala
```

Para que arranque con la sesión, añade a `~/.config/hypr/hyprland.lua` ([Hyprland 0.56 o anterior](docs/hyprland.md#start-it-with-the-session)):

```lua
hl.on("hyprland.start", function()
    hl.exec_cmd("qs -c island-shell")
end)
```

No necesitas ninguna barra. Si usas Waybar, deja vacío su `"modules-center"` para que la isla se ponga ahí ([cómo](docs/hyprland.md#next-to-your-bar)).

<details>
<summary>Arch Linux: todos los paquetes, opcionales incluidos</summary>

```sh
sudo pacman -S --needed quickshell hyprland qt6-5compat qt6-svg qt6-imageformats python \
  bluez bluez-utils pipewire wireplumber cava imagemagick matugen networkmanager upower \
  power-profiles-daemon brightnessctl hyprsunset libsecret inter-font noto-fonts-cjk
```

Activa los servicios `bluetooth`, `NetworkManager` y `power-profiles-daemon`. No molestar usa SwayNC, dunst o mako: añade `swaync` solo si no tienes ninguno.
</details>

**Actualizar:** `git pull` en esa carpeta; la isla se recarga sola.

**Quitarla:** `scripts/gcal.py disconnect --forget` (si conectaste Google), `qs kill -c island-shell`, `./install.sh --uninstall`, y borra tu línea de Hyprland y la carpeta; los ajustes quedan en `~/.config/island-shell`.

## Qué sale a la red

Las letras ([LRCLIB](https://lrclib.net) se entera de lo que suena, vídeos del navegador incluidos; `"lyrics": false` lo apaga), las portadas y Google Calendar si lo conectas. [El detalle](docs/configuration.md#what-goes-on-the-network).

## Primeros pasos

| Haz esto | Y la isla |
|---|---|
| Clic en la píldora | abre el panel de lo que está mostrando |
| Clic derecho | abre el centro de control, o cierra el panel abierto |
| Aparta el puntero | se pliega |
| Rueda sobre ella | cambia el volumen |
| Clic central | reproduce o pausa |
| Deja el puntero encima | cuenta un poco más |

Dale una tecla a tu panel favorito, en `hyprland.lua` ([Hyprland 0.56 o anterior](docs/hyprland.md#keys)):

```lua
local island = "qs -c island-shell ipc call island "
hl.bind("SUPER + D", hl.dsp.exec_cmd(island .. "controlCenter"))
hl.bind("SUPER + C", hl.dsp.exec_cmd(island .. "calendar"))
```

Hay [muchas más órdenes](docs/ipc.md), y también [gestos del panel táctil](docs/hyprland.md#touchpad-gestures).

Conecta tu Google Calendar personal con la [guía de configuración](docs/google-calendar.es.md).

## A tu gusto

Pon solo lo que quieras cambiar en `~/.config/island-shell/config.json`. Se aplica al guardar.

```json
{ "theme": "tide", "barMode": true, "workspaceLabels": "dots" }
```

| Opción | Qué hace |
|---|---|
| `barMode` | `true`: siempre visible, arriba en el centro, haya barra o no. `false`: sale cuando tiene algo que decir |
| `idleClock` | Sin modo barra, descansa como un reloj pequeño en vez de ocultarse |
| `shape` | `"pill"`, una píldora en la barra, o `"notch"`, una muesca pegada al borde de arriba |
| `theme` | `"tide"`, cristal oscuro, o `"matugen"`, los colores de tu fondo de pantalla |
| `workspaceLabels` | `"numbers"`, `"kanji"`, `"dots"` o tu propia lista |
| `barScale` | Tamaño de la píldora, de 0.8 a 1.6 |
| `language` | `"auto"`, `"en"` o `"es"` |
| `monitor` | Su pantalla, como `"DP-1"` de `hyprctl monitors`; vacío, elige Hyprland |

[Todas las opciones](docs/configuration.md), una por línea (en inglés, como casi toda la documentación).

## Si algo va mal

- `make doctor` (o `./tests/doctor.sh`) dice qué falta y para qué sirve. No cambia nada.
- `qs log -c island-shell` muestra de qué se queja la isla.
- **Tapa mi barra.** Deja vacío el centro de la barra ([cómo](docs/hyprland.md#next-to-your-bar)) o pon `"barMode": false`.
- **Solo veo un nivel de batería.** Es lo único que dicen casi todas las marcas. [Cuáles dicen más](docs/earbuds.md).

¿Sigue sin ir? Abre una incidencia con la salida de las dos órdenes.

## Para saber más

[Configuración](docs/configuration.md) · [Hyprland y tu barra](docs/hyprland.md) · [Órdenes](docs/ipc.md) · [Auriculares](docs/earbuds.md) · [Cómo está hecha](docs/architecture.md) · [Contribuir](CONTRIBUTING.md)

## Gracias

A [Tide Island](https://github.com/enhaoswen/Tide-Island-New), que inspiró el aspecto y varias ideas; a [Gadgetbridge](https://gadgetbridge.org/gadgets/headphones/oppo/), que documentó el protocolo de los auriculares; a [LRCLIB](https://lrclib.net) y [spotifast](https://github.com/crmne/spotifast) por las letras; y a [Quickshell](https://quickshell.org), que lo hace posible.

[Licencia MIT](LICENSE).
