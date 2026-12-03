# Privacy and security

[← README](../README.md)

There is no Dayblink server. The app connects directly to Google with your own OAuth client.

- **Tokens:** Dayblink keeps the Google tokens only in the macOS Keychain (service `se.niska.dayblink`).
- **Cache:** The cache of events and tasks is on your Mac, in `~/Library/Containers/se.niska.dayblink/Data/Library/Application Support/se.niska.dayblink/`. **Disconnect and Clear Cache** deletes the cache and the tokens, and revokes the access at Google.
- **Access to Google:** Calendar access is read-only. For Tasks, Dayblink only reads, adds and changes tasks. Dayblink never deletes a task.
- **Network:** The sign-in uses a temporary listener on `127.0.0.1` only. All other connections go to Google over HTTPS.
- **Logs:** Dayblink does not write event titles, task titles, tokens, or request bodies to the system log. For each Google request, it writes the endpoint with the IDs replaced by `*`, the names of the query parameters (not the values), the HTTP status and the time. For a failed request, it also writes Google's error reason and message. Calendar and task list IDs are written as private data, so macOS hides them.
- **Sandbox:** The app runs in the App Sandbox with network access only.

To see the logs:

```sh
log stream --predicate 'subsystem == "se.niska.dayblink"' --level debug
```
