# Assets and licences

| Asset | Source | Licence |
|---|---|---|
| Models, icons | `tools/blender/` in this repository, the pictures of the goods that raise `tools/art/goods.py` | same as the project |
| Sound effects | `tools/audio/synth.py`, synthesized from nothing | same as the project |
| Music | written and played by `tools/audio/music.py` and `keys.py`; voices, strings and the few bells are synthesized | same as the project |
| `tools/audio/clocks.flac` | ticks from freesound.org, not altered: [212181](https://freesound.org/people/OwlStorm/sounds/212181/) by OwlStorm and [339069](https://freesound.org/people/cabled_mess/sounds/339069/) by cabled_mess | CC0 |
| Piano in the music | recordings of the Salamander Grand Piano V3 by Alexander Holm ([github](https://github.com/sfzinstruments/SalamanderGrandPiano)), pitched and softened; the samples are not in the repository | CC BY 3.0: name the author in the game's credits |
| `music_blessed.ogg`, `music_throne.ogg`, `music_deliver.ogg`, `music_deliver_many.ogg`, `music_stand.ogg` | tunes and playing by `tools/audio/songs.py` | same as the project |
| The voices in them | made by `tools/audio/sing.py` with [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) v1.0 by hexgrad, in the package `kokoro-multi-lang-v1_0` of [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models). Every singer is a mixture of several of its voices. The model is not in the repository | Apache 2.0, read in the package. What it was trained on is not checked yet: read the model card before a release |
| The words in them | Daniel 2:20-22, 2:44, 6:27-28 and 7:9-10, [Westminster Leningrad Codex](https://github.com/openscriptures/morphhb), in the reading of the margin (qere) | public domain |
| `tools/art/scans/` | Packed by `tools/art/pack_textures.py` from [Poly Haven](https://polyhaven.com): concrete_wall_003, blue_metal_plate, rusty_metal_02, rock_face_03, cliff_side, brown_leather, sandstone_cracks, sand_01 | CC0 |
| `assets/textures/` | Built from those scans by `tools/art/textures.py`, which adds everything finer than a scan pixel. `noise`, `cloth`, `ripple`, `pan` and `strokes` are generated from nothing | CC0 |
| `assets/fonts/Nunito.ttf` | [Google Fonts](https://fonts.google.com/specimen/Nunito) | SIL OFL 1.1, text beside the file. Everything to read |
| `assets/fonts/Forum.ttf` | [Google Fonts](https://fonts.google.com/specimen/Forum) | SIL OFL 1.1, text beside the file. The name of the game, titles and the words of the menu |
| `assets/fonts/Jost.ttf` | [Google Fonts](https://fonts.google.com/specimen/Jost) | SIL OFL 1.1, text beside the file. The film |
| `assets/fonts/Symbols.ttf` | six signs (◎ ✦ ✕ → ▲ ▼) cut from [DejaVu Sans](https://dejavu-fonts.github.io) and renamed | Bitstream Vera licence, text beside the file |
| Body and face proportions of people | base mesh of [MakeHuman](http://www.makehumancommunity.org), brought in by `tools/blender/human_import.py`, shaped and dressed in `people.py` | CC0 |
| Voice codec | [unsafe-libopus](https://crates.io/crates/unsafe-libopus) 0.2, Opus 1.3.1 turned into Rust. With it: arrayref, num-complex, num-traits, autocfg | BSD 3-clause (Xiph.Org, Skype and others). arrayref BSD 2-clause, the rest MIT or Apache 2.0 |
| The tongue of angels | `native/src/tongue.rs`, spoken from nothing. Words and sounds are our own | same as the project |
| Shrine monkey | Blender's built-in Suzanne mesh | free to use |

The game names all of them under *Credits* in the main menu (`Menu.THANKS`) and shows the licence texts there. `tools/licences.py` collects those of the Rust crates; run it after changing `native/Cargo.toml`.

Setting, characters and creatures are original, with names and verses from the King James Bible, which is in the public domain outside the United Kingdom. There the Crown holds rights in it: have someone qualified look at the quotes and at the title before the game is sold.
