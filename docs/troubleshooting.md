# Troubleshooting

[← README](../README.md)

| Problem | Cause and solution |
|---|---|
| The shortcut does nothing. | A different app uses the same shortcut. Set a different shortcut in **Settings › General**. |
| "This build has no Google client ID." | You built from source and `Config/Secrets.xcconfig` is missing or empty. Do the steps in [Set up Dayblink](setup.md), then run `mise run gen && mise run build`. |
| "Google hasn't verified this app". | This is expected for your own OAuth app. Click **Advanced › Go to Dayblink (unsafe)**. See [4. Sign in](setup.md#4-sign-in). |
| "Access blocked" at sign-in. | Your OAuth app is in Testing and your account is not a test user, or your Workspace administrator blocks apps that are not verified. See [2. Configure the consent screen](setup.md#2-configure-the-consent-screen) and [4. Sign in](setup.md#4-sign-in). |
| Dayblink asks you to sign in again each week. | Your OAuth app is External and in Testing. Click **Publish app** to move it to **In production**. See [2. Configure the consent screen](setup.md#2-configure-the-consent-screen). |
| "Offline – changes are disabled". | Dayblink has no network connection. You can read the cached data. Task changes are possible again when the connection comes back. |
| macOS asks for Keychain access after each build. | Debug builds are signed ad hoc. See [Signing for development](development.md#signing-for-development). |
| UI tests fail with "Panel did not open". | The screen is locked. Unlock the screen and run the tests again. |
