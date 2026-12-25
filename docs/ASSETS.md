# Assets and licences

| Asset | Source | Licence |
|---|---|---|
| Models, icons | `tools/blender/` in this repository | same as the project |
| Sound and music | `tools/audio/synth.py`, synthesized from nothing | same as the project |
| `tools/art/scans/` | Packed by `tools/art/pack_textures.py` from [Poly Haven](https://polyhaven.com): concrete_wall_003, blue_metal_plate, rusty_metal_02, rock_face_03, cliff_side, brown_leather, sandstone_cracks, sand_01 | CC0 |
| `assets/textures/` | Built from those scans by `tools/art/textures.py`, which adds everything finer than a scan pixel. `noise`, `cloth`, `ripple` and `pan` are generated from nothing | CC0 |
| `assets/fonts/Inter.ttf` | [rsms/inter](https://github.com/rsms/inter) | SIL OFL 1.1, text beside the file |
| `assets/fonts/Saira.ttf` | [Omnibus-Type/Saira](https://github.com/Omnibus-Type/Saira), from [Google Fonts](https://fonts.google.com/specimen/Saira) | SIL OFL 1.1, text beside the file. The letters of the interface |
| `assets/fonts/SairaStencilOne.ttf` | [Google Fonts](https://fonts.google.com/specimen/Saira+Stencil+One) | SIL OFL 1.1, text beside the file. Titles |
| `assets/fonts/Jost.ttf` | [Google Fonts](https://fonts.google.com/specimen/Jost) | SIL OFL 1.1, text beside the file. Numbers painted on machines and the trailer |
| Voice in the trailer, not in the repository | [Kokoro](https://github.com/thewh1teagle/kokoro-onnx) speech model, a mix of two of its British voices | Apache 2.0 |
| `assets/fonts/Symbols.ttf` | four signs (◎ ✦ ✕ →) cut from [DejaVu Sans](https://dejavu-fonts.github.io) and renamed | Bitstream Vera licence, text beside the file |
| Body and face proportions of people | base mesh of [MakeHuman](http://www.makehumancommunity.org), brought in by `tools/blender/human_import.py`, shaped and dressed in `people.py` | CC0 |
| Voice codec | [unsafe-libopus](https://crates.io/crates/unsafe-libopus) 0.2, Opus 1.3.1 turned into Rust. With it: arrayref, num-complex, num-traits, autocfg | BSD 3-clause (Xiph.Org, Skype and others). arrayref BSD 2-clause, the rest MIT or Apache 2.0 |
| Zhurakh, the desert tongue | `native/src/tongue.rs`, spoken from nothing. Words and sounds are our own | same as the project |
| Shrine monkey | Blender's built-in Suzanne mesh | free to use |

The setting is inspired by desert science fiction in general and by the look of recent films. Houses, characters and texts are original. *Lissan al-Gaib* is used at the project owner's request. If this is ever sold, have someone qualified check that title and the marketing against existing trademarks.
