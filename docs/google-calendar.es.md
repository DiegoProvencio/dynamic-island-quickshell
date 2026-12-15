# Conectar Google Calendar

[English](google-calendar.md)

Se hace una sola vez, en unos cinco minutos. La isla solo **lee** tu calendario: no puede cambiar ni borrar nada.

Avisa de un evento, con una tarjeta arriba a la derecha, a la hora de sus notificaciones en Google Calendar; si no tiene ninguna, o solo correos, no avisa. Se cambia con `eventNotices` en la [configuración](configuration.md). La isla sincroniza cada pocas horas y al abrir el calendario, así que un evento recién creado puede que aún no lo conozca.

En la página de la cuenta, pulsa un calendario para destacar sus días y eventos. Un clic derecho en cualquier día del mes le da el color de uno de tus calendarios; cada clic pasa al siguiente y, tras el último, se queda sin ninguno. Las dos cosas se guardan en `~/.local/state/island-shell/marks.json`.

**Por qué hay pasos previos:** Google exige que cada programa tenga un permiso propio, una especie de carné. Como la isla no es de ninguna empresa, el carné lo creas tú, gratis y a tu nombre.

## 1. Crea el carné

1. Abre <https://console.cloud.google.com/auth/overview/personal> con la cuenta de Google que tiene tu calendario.
2. Deja el proyecto que te propone (`personal-mode-app`).
3. En el tipo de aplicación elige **Desktop app** (aplicación de escritorio).
4. Marca la casilla de las condiciones y pulsa **Continue** (Continuar).
5. En la ventana que sale, pulsa **Download JSON**. Se descarga un archivo: ese es el carné. No se lo pases a nadie.

## 2. Activa el calendario

Abre <https://console.cloud.google.com/flows/enableapi?apiid=calendar-json.googleapis.com>, comprueba arriba que está el mismo proyecto y actívalo.

## 3. Dale el carné a la isla

En una terminal, desde la carpeta de la isla, con el nombre del archivo que descargaste:

```sh
scripts/gcal.py setup ~/Descargas/client_secret_….json
```

Queda guardado en el llavero de tu sistema (hace falta `secret-tool`, del paquete `libsecret`). Ya puedes borrar el archivo.

## 4. Inicia sesión

Abre el calendario de la isla y pulsa **Iniciar sesión**. Se abre el navegador: elige la misma cuenta y acepta. Al volver, tus eventos estarán en la isla.

## Para dejarlo

En el calendario, el icono de calendario de arriba a la derecha → **Desconectar**. Se borran la sesión y la copia de los eventos, que vive en `~/.cache/island-shell/calendar/events.json` y solo puedes leer tú.
