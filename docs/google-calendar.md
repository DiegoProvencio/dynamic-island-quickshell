# Google Calendar

Google Calendar is optional. Create a Google Cloud project in **Personal** mode with an **installed desktop app** OAuth client, enable the Google Calendar API, download its JSON, then import it into the system keyring:

```sh
scripts/gcal.py setup FILE
```

Open the island calendar and choose **Connect**. Google opens in your browser. The app reads events and calendar names only; it stores the client and refresh token in Secret Service (`secret-tool`) and a small event cache in `~/.cache/island-shell/calendar/events.json`. You can delete the downloaded client file after setup. Choose **Disconnect** in the account page to revoke access and remove the cache and token.
