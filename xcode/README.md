# FullControlX - Xcode Mac App

This is the Xcode Mac App project. It is just a "wrapper app" that includes `fcxd` and `fcx-web` and exposes a minimal UI for the end user.
It is an App without Dock icon, but with a status bar menu.

On launch it starts the `fcx-web` release with `fcxd` from the app bundle
(see `FullControlX/AppDelegate.swift`), storing its data in
`~/Library/Application Support/<bundle id>/`. The menu opens the web app
(`http://localhost:4000/`) or quits, which also stops the server.

Known issue: `AppDelegate.swift` hard-codes `SECRET_KEY_BASE`, so every install
shares the same secret. It should be generated once per install (see
`../tasks/windows-user-app.md`, which plans the same app for Windows).
