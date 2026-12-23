# Compatibility notes

## Tested and intended support

- **Prior in-game baseline:** version 0.8, Minecraft Java Edition 1.21.1, NeoForge and Iris. This evidence belongs to 0.8, not a fresh 1.0 game launch.
- **1.0 source verification:** actual desktop OpenGL compatibility-context shader compilation/linking and fixed color/depth buffer comparison against the 0.8 release. The attached report records the driver, checked options, and pixel differences.
- **Additional game versions / OptiFine:** targeted using documented common shaderpack paths and uniforms. No individual version certification until tested in a real game installation.
- **Not measured:** FPS/performance or the end user's GPU, as well as macOS, VR, Sodium forks, custom rendering pipelines, and specific modpacks.

This release does not depend on an Iris-exclusive rendering stage, geometry shaders, compute shaders, custom texture assets, loader-specific feature flags, or a shadow program. It uses a full-screen final pass and conventional buffers. GLSL 1.30 is the source-language floor (OpenGL 3.0 on compatible drivers), not a claim that unpatched compatibility-profile shaders work on a core-only driver. Loaders may perform their own legacy GLSL transformations.

## Measured headless results

| Context | GLSL reported | Compile/link variants | Pixel comparison |
|---|---|---:|---|
| Mesa llvmpipe 4.5 compatibility | 4.50 | 77/77 | 11/11, exact RGBA match against 0.8 |
| Mesa llvmpipe constrained to 3.0 | 1.30 | 77/77 | Not run (0.8 requires GLSL 3.30) |

Reports: [OpenGL 4.5](validation/mesa-gl45.json), [OpenGL 3.0](validation/mesa-gl30.json).
The comparisons were rendered at 96×64 from deterministic synthetic inputs and
cover day, midnight, sunset, rain, submerged camera, high clouds, disabled
Overworld options, ring animation at two times, frozen ring and disabled End
sky. These are shader-level regression checks, not Minecraft screenshots or
performance measurements.

## Dimension routing

The standard legacy folder names `world0`, `world1` and `world-1` allow loaders that understand dimension-number overrides to locate the programs. Current Iris maps the same folders explicitly to `minecraft:overworld`, `minecraft:the_end` and `minecraft:the_nether`; the fallback pass preserves the input scene. Legacy loaders can treat additional dimensions as the Overworld, according to their routing rules.

The language filenames use the documented lowercase locale convention (`en_us.lang`, `tr_tr.lang`), matching contemporary Minecraft and shader loaders. Historical loader builds may display raw option names if they require older locale conventions.

The Overworld samples `depthtex0` and `depthtex2`, which the reference pipeline exposes for scene and opaque-without-held-items depth. A loader that does not implement these buffers cannot provide full ink and transparency behavior.

## Runtime matrix for future confirmation

Test each candidate with a matching, installed loader build; do not install an arbitrary loader release across game versions.

| Game family | Loader | Status |
|---|---|---|
| 1.21.1 | Iris / NeoForge | 0.8 previously game-tested; 1.0 pending in-game |
| Older Iris-supported releases | Matching Iris | Intended; pending in-game |
| Newer Iris-supported releases | Matching Iris | Intended; pending in-game |
| OptiFine-supported Java releases | Matching OptiFine | Legacy layout implemented; pending in-game |
| Shader-loader forks, core-only drivers, macOS | Varies | Not verified |

For each tested combination, verify loading the pack without an error, day and midnight skies, sunrise/sunset, cloud controls, foliage sliders, water/held items, End ring motion, Nether, dimension switching, and shader reload. Record the exact Minecraft and loader build and a log or capture.

## API references

- [Iris documentation: dimension.properties and legacy world folders](https://shaders.properties/current/reference/miscellaneous/dimension_properties/)
- [Iris documentation: final program](https://shaders.properties/current/reference/programs/final/)
- [Iris documentation: depth buffers](https://shaders.properties/current/reference/buffers/depthtex/)
- [Iris documentation: shader options](https://shaders.properties/current/reference/shadersproperties/shader_settings/)
- [OptiFine shader-pack properties and legacy overrides](https://github.com/sp614x/optifine/blob/master/OptiFineDoc/doc/shaders.properties)
- [OptiFine shader-pack uniform documentation](https://github.com/sp614x/optifine/blob/master/OptiFineDoc/doc/shaders.txt)
