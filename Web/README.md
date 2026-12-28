# Meteors on the web

The Mac game, running in a browser: both pictures, sound, music, high scores, and keys or controller. The rules, screens,
effects, input and sound are the Mac game's own source, compiled to WebAssembly and drawn with WebGL 2. The download is about 2.5 MB.

```zsh
./web.sh build                      # puts the site in ~/Developer/Builds/Meteors-Web/site
./web.sh serve                      # plays it on this Mac
./web.sh test <pictures folder>     # plays it in a hidden, silent copy of Chrome
```

The tools and the page are shared by all the games and are in [BBCGameKit](https://github.com/Redbreva/BBCGameKit/tree/main/Web),
which must be cloned to `~/Developer/BBCGameKit` first. Its README says what else is needed, how to put the site on a web server, and
how the web version differs from the Mac's.

| File | What |
|---|---|
| `game.sh` | The game's name, artwork files and licence, for the shared tools |
| `look.js` | The game's own shaders, translated from Metal |
| `Export.swift` | Gives the game's artwork to the shared exporter, by the names it expects |
| `Join.swift` | What the page and the tests ask of the game, and its names for what the shared code calls something else |
| `test.mjs` | What the shared test needs to know about the game |

Neil Raine's licence for the original goes with the site, as `LICENSE.txt`.
