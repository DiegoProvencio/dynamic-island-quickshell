# Google Calendar

Optional, and read only: the island asks for your events and the names of your calendars, and cannot change them. Without it the calendar is the plain month.

Google has no key to share for this, so you make your own, once:

1. Install `secret-tool` (package `libsecret`) and have a keyring running: GNOME Keyring, or any other with the Secret Service.
2. In the [Google Cloud console](https://console.cloud.google.com/apis/credentials), with the account whose calendar you want to see, create an OAuth client for a **desktop app**. If Google offers the **Personal** mode, take it: only you can sign in, and it needs no verification. With an external project in testing, Google ends the session every seven days.
3. Enable the [Google Calendar API](https://console.cloud.google.com/apis/library/calendar-json.googleapis.com) in that same project.
4. Download the client's JSON and, from the island's folder, hand it over:

   ```sh
   scripts/gcal.py setup ~/Downloads/client_secret_….json
   ```

   It goes to your keyring; you can delete the file.
5. Open the island's calendar and press **Sign in**. Your browser opens for Google's permission.

| What | Where |
|---|---|
| The client and the session | Your keyring |
| A copy of the events, to see them offline | `~/.cache/island-shell/calendar/events.json`, readable only by you |

It asks Google when you open the calendar, if what it has is over five minutes old, and otherwise every six hours. **Disconnect**, on the account page, revokes the permission and deletes the session and the copy. `scripts/gcal.py disconnect --forget` deletes the client too.
