# Lion Slayer score

The game uses 17 stereo Ogg Vorbis files at 44.1 kHz in `assets/music`. All tracks are included in the project. Playing the game requires no network connection or Python installation.

| Scene | File | Length | Arrangement |
| --- | --- | --- | --- |
| Title | title | 1m 47s | Cello statement, horn answer, strings and flute |
| Sunlit Savanna | savanna | 2m 40s | Marimba, flute and harp |
| Twilight Canyon | canyon | 2m 32s | Bowed and plucked low strings with uneven accents |
| Pride Citadel | citadel | 2m 48s | Low brass and tremolo strings |
| Sun-Mane Warden | warden | 2m | Horn calls over hand drums |
| Obsidian Jaguar | jaguar | 2m | Syncopated short strings and percussion |
| Lion Emperor | emperor | 2m 33s | Processional low brass and descending theme |
| Bloodmoon Ascendant | bloodmoon | 2m | Faster strings, horns and drums at 128 BPM |

Each act has a matching `_combat` track. Godot runs both parts on a shared playback clock and fades in percussion and short bowed strings over 1.25 seconds. Opening the map or inspecting a deck leaves the music alone. Bosses take over the score, and the Emperor's transformation switches to Bloodmoon. Victory, defeat and hero unlocks each have an eight-second musical ending. The three `_air` tracks run independently for 69, 77 and 85 seconds. Music mute preserves the playback position and leaves the ambience and effects controls independent.

## Credits and rebuilding

The melodies, arrangements and procedural soundscapes were made for Lion Slayer. The sampled instruments come from [VS Chamber Orchestra Community Edition](https://github.com/sgossner/VSCO-2-CE/tree/440300901dfe9275fd84e0b7763af1f8443ae62e) under [CC0 1.0](https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/LICENSE). Recording credits go to Sam Gossner and Simon Dalzell, with editing by Elan Hickler of Soundemote. Only rendered mixes ship in the game.

The source arrangements are in `tools/score/render.py`. The downloader checks individual recordings against the pinned repository revision. Set `VSCO_CACHE` to change the sample cache from `~/.cache/lion-slayer-vsco`. To regenerate all music, run these commands from the project root in a Python environment with curl available.

```sh
python3 -m pip install numpy==2.0.2 scipy==1.13.1 soundfile==0.13.1
python3 tools/score/samples.py
python3 tools/score/render.py
python3 tools/score/ambience.py
godot --headless --editor --import
godot --headless --script res://tools/verify_music.gd
```

To revise one piece, pass the filename without its extension to the renderer, for example `python3 tools/score/render.py canyon`. An act automatically regenerates its synchronized combat part. Looping is set at playback in AudioManager so the three endings play only once.

## Listening checks

The automated mixer test checks transitions, combat layer isolation, independent mute, stingers and rapid changes. The next listening pass should assess fatigue over a complete run on headphones and laptop speakers, particularly when combat effects and percussion coincide.
