# DLM Frontier

An original offline space strategy game built with DLM 0.152.1. Expand the Lumen network, fortify systems, and hold 24 systems for ten seconds or eliminate the rival empire. Fleets travel along adjacent lanes. Systems generate resources and construct ships automatically.

| Control | Action |
| --- | --- |
| Left click | Select a system or inspect a planet in the system view |
| Tab / double-click a system | Open the selected system |
| Tab / Esc in an inspection view | Return to the orbital overview or galaxy |
| Right click | Dispatch a fleet from the selected friendly system to an adjacent system |
| U | Upgrade the selected friendly system |
| Wheel / arrow keys | Zoom around the pointer / move the camera |
| Space | Pause or resume |
| F5 / F9 | Save / load the current game |
| N | Generate a new galaxy |
| Esc on the galaxy map | Exit |

Each system view shows a seeded star and four to six planets on orbits. Click a planet for a rotating close-up. The simulation pauses during inspection. Faction colours mark the system rings and lanes.

Build with DLM 0.152.1, a GCC-compatible C compiler, Python 3, pkg-config, SDL2 and Vulkan development libraries, and glslangValidator. Install a Vulkan driver to run the game.

```sh
python3 build.py --dlm /path/to/DLM/bin/dlm --test
./build/dlm-frontier
```

On Windows use UCRT64 with the corresponding SDL2, Vulkan and glslang packages. Run the generated `build/dlm-frontier.exe` next to its `shaders` directory and the bundled runtime DLLs.

The `native` DLM code owns the fixed-step simulation, AI, controls, render commands and versioned save data. SDL2 supplies window and input access. Vulkan compute advances 65,536 particles by default. Set DLM_FRONTIER_PARTICLES to a multiple of 128 from 4096 to 1048576 to tune density. The graphics pipelines draw the layered nebula, star field, planetary surfaces and tactical map into an FP16 HDR target and tone-map the result for display. The original C++ hex-grid logic used as a reference is credited in [THIRD_PARTY.txt](THIRD_PARTY.txt).
