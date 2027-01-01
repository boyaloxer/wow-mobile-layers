# WoW Mobile: Layers

Move to another layer, or call for defense when your town is attacked. An app for [WoW Mobile](https://github.com/boyaloxer/wow-mobile), in World of Warcraft: Forever.

![Layers: when you were last moved, and a call for defense](docs/layers.jpg)

- **Move with one press.** Players in your zone are asked for an invite. Accept it, and the game moves you to their layer.
- **Leaves the group for you.** After the move, if you like.
- **Your last move.** When the game put you on another layer, and how long until it does so again.
- **Help others.** Turn it on, and players here who ask get an invite from you. It's off until then.
- **Request defense.** Helpers in your zone hear where you are and how many enemies your game has seen. Who comes is invited by itself, and lands on your layer.
- **Assist defense.** When somebody calls, you ask for an invite by yourself. Accept it, and the fight is marked on your map.

## Install

1. Install [WoW Mobile](https://github.com/boyaloxer/wow-mobile).
2. Press **Code**, then **Download ZIP**. Put the folder from it in `World of Warcraft/_forever_/Interface/AddOns` and rename it to `WoWMobile_Layers`.
3. Restart the game, type `/phone` and open Layers.

## Good to know

- **It minds its manners.** No requests in a fight, dead, on a flight path, in an instance, a queue or a group. At most ten moves an hour in a zone, and nobody is asked twice within 15 minutes.
- **No layer numbers.** The game has scrambled them since November 2026, so no addon can tell which layer you're on. This one only shows what the game confirms.
- **Defense isn't a way to hop.** You can only call when your game has seen an enemy player in the last three minutes, and four times an hour. You help at most six times an hour, never in a group or a fight.
- **What others get to see.** A request for a layer holds your zone. A call for defense also holds where you stand, for as long as you call.
- **Something isn't working?** The button at the top right opens a log of what the app did and what the game answered. It stays on your computer.

## For developers

`python3 tools/test.py` runs the app in a simulated game. It needs [wow-mobile](https://github.com/boyaloxer/wow-mobile) in the folder beside this one.

## License

Copyright (C) 2026 boyaloxer. Free software under the [GPL-2.0-only](LICENSE).

Forks are welcome. The license asks you to keep the copyright notices, say what you changed, and share your version's source under the same license.
Please also link back here and give your version a name and an icon of its own, so nobody mistakes it for this one.

Not affiliated with Blizzard Entertainment.
