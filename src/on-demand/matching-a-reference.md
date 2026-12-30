---
trigger: tool :: figma :: . :: context
trigger: prompt :: figma|clone of|recreate|replica|remake|pixel.?perfect|side by side|like (in |on )?the original|(match|matches|identical to|exactly like|same as) (the|in|on) (original|design|reference|real|ps[1-5]|app)|reference (app|design|image|picture|photo)|take reference|(work|behave|feel)s? (exactly|just) like|alkuperäis|samanlai(nen|seksi|sta) kuin
trigger: prompt :: widget|vimpai|(replace|swap|korvaa|vaihda)[^.?!]{1,40}(with|for|to|tilalle)|alternative to|instead of (the )?(app|client|program)
trigger: tool :: ^(Write|Edit|MultiEdit|Bash)$ :: import WidgetKit|StaticConfiguration|AppWidgetProvider|GlanceAppWidget :: context
---

# Something built to match a reference

- Something built to match a reference, such as an app, a design or an original game, starts from a
  list of everything in the reference. The result is compared with it side by side, in size,
  position, text, count, order and timing, and the reply names whatever still differs.
- The comparison takes in the whole of it, never only the part the user last named: "the widget is
  still not the same as the official one" [2026-12-29], said after a session had matched the graph
  of an app's widget and left its title, label, figure, units and background as they were. Claude's
  reading: both stand on one screen with the same data, such as in a simulator that runs the
  original too, in each size and state the user sees, and every part is measured before the reply
  calls it done.
- A match is measured, never judged by eye: "almost. you should probably take screenshots until it
  matches exactly" [2026-12-29], said after a session had called that widget the same from looking
  at two pictures. Claude's reading: each round photographs both, enlarges them and measures in
  pixels where every edge, letter and colour falls, changes what differs and photographs again,
  until nothing differs. The data it is measured with holds the hardest cases, such as the thinnest
  and closest parts of a graph in every row, made up where the user's own data lacks them, since a
  match on one easy night said nothing about the next. The last round is on the user's own device,
  and a reply before it says the match is seen only in a simulator.
- The reference is the original on the same device and in the same place, never its version for
  another device: "watch dont show [a label] also color is not same bg" [2026-12-30], said after a
  session had laid out its watch widget like the original's phone widget, since the simulated watch
  did not offer the original there. Claude's reading: an original the simulator does not offer is
  first run another way, such as a system widget from its framework in a throwaway copy of the app,
  or photographed on the user's device, before the new one is built. Until it is seen, the reply
  that hands the new one over says in its first lines that it was not compared with the original.
- Before a comparison of two pictures counts, it shows that they are two different ones, such as by
  a title or an order only one of them has: a scroll that did not move once compared a widget with
  itself and found no difference.

# Something that replaces what the user looks at

- A program made to replace something the user already looks at, such as an app's widget, goes where
  the old one stands, each of those places and no other: "swap it to only places where i already use
  the widget" [2026-12-29], said after a session put its widget on a new Home Screen page and offered
  the Lock Screen and a watch face, none of which held the old one. Claude's reading: the session
  first reads where the old one stands, on an iPhone the Home Screen pages, Today View and Lock
  Screen, on a watch the Smart Stack and faces, swaps it there and removes what it put elsewhere.
- A program made to replace something the user already looks at shows everything the old one showed
  besides what it adds: "it does not give the same graph as officila [the old app] does"
  [2026-12-29], said after a session swapped an app's widget for its own, which had the figure the
  user asked for and no graph. Claude's reading: before the old one goes, the session lists from a
  picture of it each thing it shows, such as a figure, a graph, its colours and its labels, builds
  each into the new one, and compares the two pictures side by side. What it cannot build it asks
  about before the swap.
