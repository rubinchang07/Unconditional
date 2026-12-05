# Unconditional: the first shore

A small pixel-art game set in the world of the Unconditional app. A small light finds a hollow, heavy suit of armor on a night beach and learns to walk in it. The armor is protection. It isn't the enemy, and it isn't who the light really is.

This is the first slice: one beach level that runs from night to sunrise.

## Play

Open `index.html` in a browser. It needs no build step and no server. It works on phones (touch controls show up after the first touch, in portrait or landscape) and on desktop.

| | Keyboard | Touch |
|---|---|---|
| Walk | ← → or A D | ◀ ▶ (slide your thumb between them) |
| Jump | ↑, W, Z or Space | ▲ |
| Let your light out | X, J or K | ✦ |
| Leave a breathing rest | Esc | "skip ›" in the corner |

Progress saves in the browser at each rest, and so do your footprints.

## What's in it

- **The armor** is slow and heavy at first. Each rest makes it a little easier to move in.
- **Echoes** are smeared copies of the armor that repeat harsh words ("fraud", "too late", "behind"). Letting your light out clears them, and a kinder phrase rises from where each one was ("still learning", "not over", "on your own path").
- **The Ledger** is a floating book with teeth. It throws tally marks and keeps a running count of what it says you owe. When it's gone, the count reads "nothing owed".
- **The Tide** washes in, slows you and pulls you backward. Footprints under the water darken like wet sand and then dry off. As in the app's "one step at a time", the tide never erases a step.
- **Warm stones** are restpoints. They heal you and save your progress. A breathing ring grows for 4 seconds and settles for 6, the same breath the app's orb uses. You tap when it turns. Every tap restores some light, and a missed tap costs nothing.
- **There is no game over.** When your light runs out the armor kneels, rests, and tries again from the last warm stones.
- **Sunrise.** The sky gets lighter as you walk. At the end the sun comes up, and the light steps a little way out of the armor to see it.

## Look

The palette comes from the app: the Midnight orb (`#4F7BE0`, `#141B3A`, `#9CC2FF`), the sand and print colors from "one step at a time", the Tide water, Ember for warmth, and Dusk lavender for the Echoes. Everything is drawn at 200×112 pixels and scaled up. Words are drawn at full resolution in a serif, like the app's headings.

## Files

- `index.html`: the page, menus and touch pads
- `style.css`: layout for phone and desktop
- `game.js`: the whole game in plain JavaScript on a canvas, with no dependencies
