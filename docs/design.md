# Design

A quiet macOS app with a few details from old displays. [The mockup](https://claude.ai/artifact/C777m9abou5uzZqyvBB8dg) (private).

- **Colours of the system:** both themes, the accent and the sidebar come from macOS. Red marks only the last achievement.
- **Dots.** The wide picture of a game is drawn as a dot matrix: ink on paper in the light theme, light on black in the dark one. A game without a picture gets a drawn scene. Under the pointer the real picture shows.
- **Numbers** that matter (hours, achievements) are on a dot-matrix display, 5 by 7 dots, drawn by the app.
- **The account is a ticket:** the avatar in dots, the numbers, the most played game faint behind them, a stub with a barcode of the Steam number. It leans towards the pointer on a loose spring, and the avatar gets its colours meanwhile. The settings are below in two groups.
- **Icons** are SF Symbols. The systems of a game are an apple, four panes and a terminal; the name shows under the pointer.
- **The strip:** one line for every achievement, dark when unlocked. The lines are equally far apart for all games, so its length shows how many there are.
- **Colour stays** in the covers of the cards, so that a game is found at a glance.
- **The library** has groups: the games of Steam, games of this Mac without Steam, the wishlist. Each folds, and stays folded.
- **The sidebar** has only the search and the sections; games are cards.
- **Waiting has a scene** (`DotScene.swift`), dot by dot like the pictures: a cat runs while the library syncs, a submarine dives while a page of the store loads, a lighthouse searches the store and Discover, a moth circles a lamp in an empty wishlist. Things glide between the dots. A new picture of a game appears dot by dot, and the strip of achievements waves until they are there. Orange is only for lights.
- **Every action has a key,** and the keys show on the buttons while `⌘` is held, on their corners, so nothing moves. They look like the keys of a keyboard and come almost at once; only a very quick `⌘K` shows nothing.
- **Motion** answers every press, by mouse or by key: buttons give way and spring back, icons bounce, screens and cards fade and grow in. One spring for all (`Animation.bounce`), under half a second; only the scenes of waiting go on, and all of it is off with "reduce motion".
- **One of each** (`Look.swift`). Nothing gets a size, a shadow or a plate of its own:
  - `page()`: everything starts 24 points from the edge of the window. `card()`: 20 inside, 14 between parts and between cards.
  - `floating()` and `Dim`: the search, an achievement up close and the news of an update have one plate, one shadow and one dimmed page under them. Photos only dim more.
  - `MainButton`, one for a screen; `SmallButton`, `LinkButton`, `ChoiceButton` and the switch of systems share `plate()`. Links in a list are `LinkLine`. In a column buttons are 160 wide.
  - Titles: 32 on a page, 24 for a window, 18 for a group, 16 in a card. Descriptions are 15, text 13, side notes 12.
- **Arrows keep to the list** a game was opened from: the wishlist, the results of a search, Discover, a studio, the similar games or the DLC.
