# Architecture

SwiftUI and AppKit, macOS 14 or later, one dependency: [Sparkle](https://sparkle-project.org) for the updates.

```
mac/SteamShell/Core      models and pure logic: keys, search, formats, dots, Steam's file format
mac/SteamShell/Services  Web API, store, the key, saved files, pictures, the real Steam, global shortcut
mac/SteamShell/Model     AppModel: all state and what every key does
mac/SteamShell/Views     Look (sizes, buttons), one file per screen
mac/SteamShellTests      tests of the logic, with recorded answers; never the network
```

## Decisions

- **In front of Steam, not instead of it.** Only Steam can download, run and sell games, so the app asks it to with `steam://` links.
- **The saved copy first.** The library, achievements and profile are read from disk, then replaced when Steam answers.
- **Few requests.** The counts in the list need one request per game, and only for games played since the last sync, four at a time. Pictures and shares of achievements are loaded when a game is opened.
- **A swipe is Esc.** Two fingers to the right do what `Esc` does (`Swipe.swift`), except over photos that can still scroll back.
- **Free games are saved here too.** Steam does not take every free game into its wishlist, so the app keeps those in a file of its own and shows them together with the wishlist.
- **Keys by place, not by letter.** `Shortcut.swift` looks at key codes, so `J` works in the Ukrainian layout.
- **No sandbox.** The app reads Steam's files in `~/Library/Application Support/Steam` to know the account and what is installed. It never writes there.
- **No store screen.** `⌘K` and Discover lead to the pages of the store, and the wishlist is in the library.
- **A sign-in only for the wishlist.** The key of the Web API may not change a wishlist. The person signs in on Steam's own page in a web view (`SteamSession.swift`); the app does not see the password. The session stays in the web storage of the app, goes only to the store, and "Sign out" in Account deletes it. It lasts a day; Steam renews it if "Remember me" was ticked.
- **The profile is changed on Steam's page.** The Web API cannot change a name or a picture, so "Edit" on the ticket shows `steamcommunity.com/.../edit` in a web view (`ProfilePage.swift`), with the same sign-in as the wishlist. The app reads nothing of it and asks for the new profile when it closes.
- **Steam starts hidden.** Games need it for the purchase, hours and achievements, so it runs in the background without a window.
- **Or not at all.** With "Start games without Steam" the app of the game is opened itself (`SteamClient.app`). Hours, achievements and cloud saves then need a Steam that happens to run, so it is off at first. A game that ends within four seconds, or whose app is not clear, starts through Steam.
- **Discover goes by the wishlist.** Steam names games similar to each saved one (up to 12); the app counts how often a game comes up and how high. While fewer than four are saved, the most played games help. It shows forty at a time; `⌘R` or a new day brings the next ones, then the next dozen of the wishlist, and only when all were shown they start over.
- **Updates from GitHub.** Every push to `main` is tested, built and released by `.github/workflows/release.yml`; the number of commits is the number of the build. Sparkle looks at the latest release and `UpdateBanner` offers it. `make key` once made the key that signs the updates: the private half is in the Keychain and in the secret `SPARKLE_KEY`, the public one in `mac/Info.plist`. If the private one is lost, the next version has to be installed by hand.
- **No Apple account.** The app has only a local signature: macOS warns anyone who downloads it. For the Keychain every build would be a new app and the password would be asked after each update, so the Steam key is in a file instead. The price: other programs of the same user could read it.
