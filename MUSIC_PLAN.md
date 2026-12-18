# Lion Slayer score

The score combines hip-hop drum patterns and syncopated bass with electric piano hooks and distorted power chords. All instruments are synthesized offline. The game plays 25 stereo Ogg Vorbis files at 44.1 kHz from `assets/music`.

| Scene | File | BPM | Length |
| --- | --- | ---: | ---: |
| Title | title | 116 | 1m 56s |
| Sunlit Savanna | savanna | 110 | 2m 37s |
| Twilight Canyon | canyon | 114 | 2m 32s |
| Moonlit Mangroves | mangroves | 112 | 2m 34s |
| The Ashen Stair | ash | 132 | 2m 11s |
| Pride Citadel | citadel | 120 | 2m 24s |
| Sun-Mane Warden | warden | 124 | 1m 48s |
| Obsidian Jaguar | jaguar | 128 | 1m 45s |
| The Jade Queen | queen | 122 | 1m 50s |
| The Crimson Executioner | marshal | 138 | 1m 37s |
| Lion Emperor | emperor | 126 | 1m 47s |
| Bloodmoon Ascendant | bloodmoon | 136 | 1m 39s |

Each act has a matching `_combat` track. Godot runs both parts on a shared playback clock and fades in the guitars, snare fills and cymbal crashes over 1.25 seconds. Opening the map or inspecting a deck leaves the music alone. Bosses take over the score, and the Emperor's transformation switches to Bloodmoon. Victory, defeat and hero unlocks each have an eight-second musical ending. The five `_air` tracks run independently for 69 to 101 seconds. Music mute preserves the playback position and leaves the ambience and effects controls independent.

## Rebuilding

The melodies, arrangements and procedural soundscapes were made for Lion Slayer. No sample downloads are needed. To regenerate all music, run these commands from the project root.

```sh
python3 -m pip install numpy==2.0.2 scipy==1.13.1 soundfile==0.13.1
python3 tools/score/render.py
python3 tools/score/ambience.py
godot --headless --editor --import
godot --headless --script res://tools/verify_music.gd
```

To revise one piece, pass the filename without its extension to the renderer, for example `python3 tools/score/render.py canyon`. An act automatically regenerates its synchronized combat part. Looping is set at playback in AudioManager so the three endings play only once.

## Listening checks

The automated mixer test checks transitions, combat layer isolation, independent mute, stingers and rapid changes. Listen for fatigue over a complete run on headphones and laptop speakers, particularly when combat effects and percussion coincide.
