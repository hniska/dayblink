# Set up Dayblink

[← README](../README.md)

There are no binary downloads. You build Dayblink from source, and you make your own Google OAuth client one time. This is free. Your client is used only by you, so Google does not have to verify it.

- [Build the app](#build-the-app)
- [1. Make a Google Cloud project](#1-make-a-google-cloud-project)
- [2. Configure the consent screen](#2-configure-the-consent-screen)
- [3. Make an OAuth client](#3-make-an-oauth-client)
- [4. Sign in](#4-sign-in)
- [Why the client secret is in the app](#why-the-client-secret-is-in-the-app)

## Build the app

You must have macOS 14 or later, Xcode 26 or later, and [mise](https://mise.jdx.dev).

```sh
git clone https://github.com/hniska/dayblink.git
cd dayblink
mise install          # installs XcodeGen
mise run gen          # makes Dayblink.xcodeproj from project.yml
mise run build
```

To try the app with example data before you connect Google:

```sh
build/DerivedData/Build/Products/Debug/Dayblink.app/Contents/MacOS/Dayblink \
  -useMockData YES -openPanelOnLaunch YES
```

## 1. Make a Google Cloud project

1. In the [Google Cloud console](https://console.cloud.google.com), create a project with the name "Dayblink". You must have permission to create projects.
2. Enable the **Google Calendar API** and the **Google Tasks API**.

## 2. Configure the consent screen

Open **Google Auth Platform** in the Google Cloud console.

1. Set **Audience**:
   - **External**: for a personal Google account (Gmail). Also possible for Google Workspace.
   - **Internal**: only in a Google Workspace organization. Then only accounts of that organization can sign in. You do not have to do step 3 below.
2. Add these scopes:
   - `openid`
   - `email`
   - `https://www.googleapis.com/auth/calendar.calendarlist.readonly`
   - `https://www.googleapis.com/auth/calendar.events.readonly`
   - `https://www.googleapis.com/auth/tasks`
3. If the Audience is **External**, click **Publish app**. The status changes from **Testing** to **In production**. You do not have to send the app to Google for verification.

**Caution:** If you keep the app in **Testing**, you must add your Google account under **Test users**. Also, Google stops the refresh token after 7 days, and then you must sign in again each week.

## 3. Make an OAuth client

1. Create an OAuth client of type **Desktop app**.
2. Copy the example file and write your client ID and client secret in it:

   ```sh
   cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig
   ```

   **Caution:** Do not commit `Config/Secrets.xcconfig`. The file is in `.gitignore`.
3. Make the project again and build:

   ```sh
   mise run gen && mise run build
   ```

## 4. Sign in

1. Start Dayblink:

   ```sh
   open build/DerivedData/Build/Products/Debug/Dayblink.app
   ```

   Dayblink has no Dock icon. Use the menu bar icon or push `⌥⌘D`, then open **Settings › Account**.
2. Click **Connect Google Account**. Your default browser opens.
3. Sign in and give access.

**Note:** Google shows the screen "Google hasn't verified this app". This is expected, because the app is your own and Google did not verify it. Click **Advanced**, then **Go to Dayblink (unsafe)**. (Google uses the app name from your consent screen.)

**Note (only Google Workspace accounts with an External app):** Your administrator can block apps that are not verified. If Google shows "Access blocked", use an **Internal** app, or ask your administrator to trust your client ID in **Admin console › Security › Access and data control › API controls**.

## Why the client secret is in the app

Google gives a "client secret" to Desktop app clients, but a desktop app cannot keep a secret. Google knows this. The security of the sign-in comes from PKCE (S256) and a loopback redirect to `127.0.0.1`, not from the secret.
