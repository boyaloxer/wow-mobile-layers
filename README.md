# WoW Mobile: Layers

See which layer you are on, and swap to another one. An app for [WoW Mobile](https://github.com/boyaloxer/wow-mobile), in World of Warcraft: Forever.

**Not tried with other players yet.** It passes its tests in a simulated game; the first real swap is still to come.

- **Your layer.** Read from the creatures around you.
- **Swap layer.** Asks players in your zone for an invite. Accept it, and the game moves you. Then you leave the group by yourself, if you like.
- **Help others swap.** Off until you turn it on: then players here who ask get an invite from you.

## Install

1. Install [WoW Mobile](https://github.com/boyaloxer/wow-mobile).
2. Press **Code**, then **Download ZIP**. Put the folder from it in `World of Warcraft/_forever_/Interface/AddOns` and rename it to `WoWMobile_Layers`.
3. Restart the game. If you have LayerSwap, turn it off in the game's addon list: while it is on, Layers only shows your layer.

## Works with LayerSwap

Many players use the addon LayerSwap, by Adam5288. Layers sends and understands the same in-game messages, so you can swap with them. It isn't made or
approved by LayerSwap's author, and has none of its code, texts or art.

A request says that the sender keeps LayerSwap's rules, and Layers does keep them: none in a fight, dead, on a flight path, in an instance, a queue or a group;
at most ten swaps an hour in a zone; nobody asked twice within 15 minutes; out of the host's group after the swap. `tools/test.py` checks each one.

What others get to see: a request holds your zone and your layer, and goes to players in your zone as a hidden whisper. Where exactly you stand is never sent.
With "Help others swap" off, Layers answers nobody.

Are you LayerSwap's author, and is something here not right? Please [open an issue](https://github.com/boyaloxer/wow-mobile-layers/issues).

## For developers

`python3 tools/test.py` runs the app in a simulated game. It needs [wow-mobile](https://github.com/boyaloxer/wow-mobile) in the folder beside this one.
All that is said to other addons is in `Wire.lua`.

## License

Copyright (C) 2026 boyaloxer. Free software under the [GPL-2.0-only](LICENSE).

Forks are welcome. The license asks you to keep the copyright notices, say what you changed, and share your version's source under the same license.
Please also link back here and give your version a name and an icon of its own, so nobody mistakes it for this one.

Not affiliated with Blizzard Entertainment.
