# Google Calendar

[Español](google-calendar.es.md)

Optional, and read only: the island asks for your events and the names of your calendars, and cannot change them. Without it the calendar is the plain month.

An event is announced, in a card at the top right corner, when its notifications in Google Calendar are due; one with none, or only e-mails, is not. `eventNotices` in the [configuration](configuration.md) changes it. The island syncs every few hours and when you open the calendar, so an event you have just created may not be known yet.

In the account's page, click a calendar to make its days and events stand out. A right click on any day of the month gives it the colour of one of your calendars; each click turns to the next one, and after the last it has none. Both are kept in `~/.local/state/island-shell/marks.json`.

Google has no key to share for this, so you make your own, once, in about five minutes:

1. Install `secret-tool` (package `libsecret`; `libsecret-tools` on Debian and Ubuntu) and have a keyring running: GNOME Keyring, or any other with the Secret Service.
2. Open Google's [Personal mode page](https://console.cloud.google.com/auth/overview/personal) with the account whose calendar you want to see. Leave the project it suggests (`personal-mode-app`), choose **Desktop app**, accept the terms and press **Continue**; then **Download JSON**. Keep that file to yourself. Only you can sign in with it, and it needs no verification. (An external project in testing also works, but Google ends its session every seven days.)
3. Enable the [Google Calendar API](https://console.cloud.google.com/flows/enableapi?apiid=calendar-json.googleapis.com) in that same project.
4. From the island's folder, hand over the file you downloaded:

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
