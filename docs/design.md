# Design

A quiet macOS app with a few details from old displays. [The mockup](https://claude.ai/artifact/C777m9abou5uzZqyvBB8dg) (private).

- **Colours of the system:** both themes, the accent and the sidebar come from macOS. Red marks only the last achievement.
- **Dots.** The wide picture of a game is drawn as a dot matrix: ink on paper in the light theme, light on black in the dark one. A game without a picture gets a drawn scene.
- **Numbers** that matter (hours, achievements) are on a dot-matrix display, 5 by 7 dots, drawn by the app.
- **Icons** are SF Symbols. The systems of a game are an apple, four panes and a terminal; the name shows under the pointer.
- **The strip:** one line for every achievement, dark when unlocked. The lines are equally far apart for all games, so its length shows how many there are.
- **Colour stays** in the covers of the cards, so that a game is found at a glance.
- **The sidebar** has only the search and the sections; games are cards.
- **Every action has a key,** and the key is written on its button.
- **Motion** answers every press, by mouse or by key: buttons give way and spring back, icons bounce, screens and cards fade and grow in. One spring for all (`Animation.bounce`), under half a second, nothing loops, and all of it is off with "reduce motion".
- **Sizes and buttons** are in `Look.swift`.
