# Google Calendar

[English](google-calendar.md)

Es opcional y de solo lectura: la isla pide tus eventos y los nombres de tus calendarios, y no puede cambiarlos. Sin él, el calendario es el mes sin más.

Un evento se avisa, en una tarjeta arriba a la derecha, a la hora de sus notificaciones en Google Calendar; si no tiene ninguna, o solo correos, no. Se cambia con `eventNotices` en la [configuración](configuration.md). La isla sincroniza cada pocas horas y al abrir el calendario, así que un evento recién creado puede que aún no lo conozca.

En la página de la cuenta, pulsa un calendario para destacar sus días y eventos. Un clic derecho en cualquier día del mes le da el color de uno de tus calendarios; cada clic pasa al siguiente y, tras el último, se queda sin ninguno. Las dos cosas se guardan en `~/.local/state/island-shell/marks.json`.

Google no tiene una clave que se pueda compartir para esto, así que creas la tuya, una sola vez, en unos cinco minutos:

1. Instala `secret-tool` (paquete `libsecret`; `libsecret-tools` en Debian y Ubuntu) y ten un llavero en marcha: GNOME Keyring u otro con Secret Service.
2. Abre la [página del modo personal](https://console.cloud.google.com/auth/overview/personal) de Google con la cuenta cuyo calendario quieres ver. Deja el proyecto que propone (`personal-mode-app`), elige **Desktop app**, acepta las condiciones y pulsa **Continue**; después, **Download JSON**. No pases ese archivo a nadie. Solo tú puedes iniciar sesión con él y no necesita verificación. (Un proyecto externo en pruebas también sirve, pero Google cierra su sesión cada siete días.)
3. Activa la [API de Google Calendar](https://console.cloud.google.com/flows/enableapi?apiid=calendar-json.googleapis.com) en ese mismo proyecto.
4. Desde la carpeta de la isla, entrega el archivo que descargaste:

   ```sh
   scripts/gcal.py setup ~/Descargas/client_secret_….json
   ```

   Se guarda en tu llavero; puedes borrar el archivo.
5. Abre el calendario de la isla y pulsa **Iniciar sesión**. Se abre el navegador para que Google te pida permiso.

| Qué | Dónde |
|---|---|
| El cliente y la sesión | Tu llavero |
| Una copia de los eventos, para verlos sin conexión | `~/.cache/island-shell/calendar/events.json`, que solo puedes leer tú |

Consulta a Google al abrir el calendario, si lo que tiene es de hace más de cinco minutos, y si no, cada seis horas. **Desconectar**, en la página de la cuenta, revoca el permiso y borra la sesión y la copia. `scripts/gcal.py disconnect --forget` borra también el cliente.
