# Preview renderer

Renders the game's procedural models and launch areas in a web browser, without Roblox Studio. [Lune](https://lune-org.github.io) runs `ModelFactory` and `WorldBuilder`; the main engine methods they need (`PivotTo`, `GetPivot`, `ScaleTo`) are stubbed. The resulting parts are exported as JSON and drawn with three.js.

```sh
./preview.sh        # exports JSON into out/, then serves http://localhost:8765
```

- `index.html`: a gallery of every model.
- `index.html?f=out/world_villagewide.json&orbit=1&...`: explore a zone with the mouse. `preview.sh` prints ready-made links for the village, workshop and glacier.

Lighting, materials and particles only approximate Studio, and SurfaceGui text isn't drawn. Use it to check shapes, layout and overlaps. Use the in-game QA tour to check everything else.
