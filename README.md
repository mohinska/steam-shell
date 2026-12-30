<p align="center"><img src="assets/icon.png" alt="" width="112"></p>

<h1 align="center">Steam Shell</h1>

<p align="center">
  My Steam library on a Mac, fast and driven by the keyboard.<br>
  <a href="#install">Install</a> · <a href="#keys">Keys</a> · <a href="#docs">Docs</a>
</p>

A native macOS app that stands in front of Steam: the library opens at once from a saved copy, achievements are one key away, and the store is a search without ads. Steam itself stays installed and still downloads and runs the games.

## Features

- **Library** as cards, last played first, with hours and achievements of every game
- **Games without Steam** that are on this Mac, from the App Store or anywhere else, start from here too; those of the App Store have their description, photos and rating
- **Wishlist** below them, the biggest discounts first; `W` adds and removes a game
- **Discover:** games like those in the wishlist; what is like several of them comes first; the page of a game shows similar ones too
- **Achievements:** what was unlocked and when, and what is left, the most common first; each one up close, with how rare it is
- **One panel for everything:** `⌘K` searches the library and the store together
- **About a game:** the systems it runs on and their requirements, who made it, ways to play, controller, languages, DLC, its site and channels
- **Studios:** the developer and the publisher of a game lead to all their games
- **Reviews:** how many players like a game, and what the most helpful ones say
- **Store pages** with photos and the price of your region; buying opens Steam
- **Light and dark** theme; the library is there without a connection too

## Install

Needs macOS 14 and Xcode 16 or later.

```
make app       # build, put into /Applications and open
make test      # run the tests
make sample    # look around with made-up games, no key needed
```

After that it updates itself: GitHub builds every push to `main`, and the app offers the new version with one button.

On the first start the app asks for a free [Steam Web API key](https://steamcommunity.com/dev/apikey). It is kept in a file on this Mac that only you can read, and sent only to Steam.

## Keys

| | |
|---|---|
| `⌘K` | panel: `↩` open, `⌘↩` play, `⌥↩` achievements |
| arrows or `H` `J` `K` `L` | move through the cards |
| `←` `→` | next and previous game, achievement or photo when one is open |
| `↩` | open the card, achievement or photos |
| `⌘↩` | play, install or buy |
| `A` | achievements |
| `W` | add to the wishlist or remove; `⌥↩` in the panel |
| `⌘1` `⌘2` `⌘3` | library, discover, account |
| `⌘B` | show or hide the sidebar |
| `⌘R` | sync with Steam; in Discover other games |
| `Esc` or a swipe to the right | back |
| `⌃⌥S` | show or hide the app from anywhere (can be changed) |

Hold `⌘` to see the keys on the buttons. They work in every keyboard layout.

## Docs

| | |
|---|---|
| [Architecture](docs/architecture.md) | how the parts fit together, and why |
| [Data sources](docs/data-sources.md) | what comes from where, and what may break |
| [Design](docs/design.md) | the look |
| [To do](docs/todo.md) | what comes next |

<sub>A personal project, not affiliated with Valve. Steam is a trademark of Valve Corporation.</sub>
