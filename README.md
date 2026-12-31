# WoW Mobile: Layers

See which layer you're on, and move to another one. An app for [WoW Mobile](https://github.com/boyaloxer/wow-mobile), in World of Warcraft: Forever.

![Layers: your layer, and a move on its way](docs/layers.jpg)

- **Your layer.** Read from the creatures around you, with the ones you were on before.
- **Move with one press.** Players in your zone are asked for an invite. Accept it, and the game moves you to their layer.
- **Leaves the group for you.** After the move, if you like.
- **Help others.** Turn it on, and players here who ask get an invite from you. It's off until then.

## Install

1. Install [WoW Mobile](https://github.com/boyaloxer/wow-mobile).
2. Press **Code**, then **Download ZIP**. Put the folder from it in `World of Warcraft/_forever_/Interface/AddOns` and rename it to `WoWMobile_Layers`.
3. Restart the game, type `/phone` and open Layers.

## Good to know

- **It minds its manners.** No requests in a fight, dead, on a flight path, in an instance, a queue or a group. At most ten moves an hour in a zone, and nobody is asked twice within 15 minutes.
- **What others get to see.** A request holds your zone and your layer, and goes to players in your zone as a hidden message. Where exactly you stand is never sent.
- **Something isn't working?** The button at the top right opens a log of what the app did and what the game answered. It stays on your computer.

## For developers

`python3 tools/test.py` runs the app in a simulated game. It needs [wow-mobile](https://github.com/boyaloxer/wow-mobile) in the folder beside this one.

## License

Copyright (C) 2026 boyaloxer. Free software under the [GPL-2.0-only](LICENSE).

Forks are welcome. The license asks you to keep the copyright notices, say what you changed, and share your version's source under the same license.
Please also link back here and give your version a name and an icon of its own, so nobody mistakes it for this one.

Not affiliated with Blizzard Entertainment.
