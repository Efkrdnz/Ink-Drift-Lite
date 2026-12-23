# Ink Drift Lite

A painterly Minecraft: Java Edition shader pack that keeps the world familiar while adding an illustrated atmosphere. Version **1.0** preserves the 0.8 Fresh Greens look and makes the shader layout easier to maintain and more portable across shader loaders.

![Ink Drift Lite — Fresh Greens](media/hero-fresh-greens.jpg)

**[Download Ink Drift Lite 1.0](downloads/Ink%20Drift%20Lite%201.0.zip)** · [Checksum](downloads/SHA256SUMS.txt) · [Compatibility](docs/COMPATIBILITY.md)

## Gallery

| Midnight | Painted sun |
| --- | --- |
| ![Midnight sky over water](media/overworld-midnight.jpg) | ![Painted sun and cloud banks](media/painted-sun.jpg) |
| ![Moonrise](media/painted-moon.jpg) | ![Sunset](media/sunset.jpg) |

### The End

![Animated fractured celestial ring](media/end-ring.gif)

### Fresh Greens

![Terrain Vibrance and Foliage Lift comparison](media/fresh-greens-toggle.gif)

These are genuine development-stage game captures, not fresh 1.0 Minecraft tests. See [gallery provenance](media/PROVENANCE.md) for versions and footage details.

## Features

- Fine screen-space ink outlines with adjustable width and strength.
- Procedural three-dimensional cloud banks with individually adjustable size, density and altitude.
- A seamless twilight gradient, vibrant midnight skies and painted celestial bodies that follow the sun and lunar phases.
- Independent Terrain Vibrance and Foliage Lift controls.
- A painted End nebula with an animated, fractured celestial ring.
- No custom shadow-map pass. The Overworld and End each use a single final pass.

## Installation

1. Install a shader loader compatible with your Minecraft version. [Iris](https://irisshaders.dev/) is the recommended loader.
2. Download `Ink Drift Lite 1.0.zip` and leave it zipped.
3. Open the game's shader pack folder and place the ZIP inside it.
4. Select **Ink Drift Lite 1.0** from Shader Packs or Shaders in the Video Settings menu, then apply it.
5. Open Shader Pack Settings to adjust the appearance.

Keep 0.8 installed separately if you want a rollback. Version 1.0 uses the same option names and defaults.

## Settings

| Setting | Default | Controls |
|---|---|---|
| Terrain Vibrance | 50% | Expands muted colors on visible opaque surfaces. |
| Foliage Lift | 60% | Brightens green hues without replacing biome tints. |
| Outline Thickness | 1 px | Terrain sampling distance and cloud contour width. |
| Outline Strength | Medium | Darkness of terrain ink; Off also removes cloud ink. |
| Painted Clouds (3D) | On | Enables the procedural cloud banks. |
| Cloud Size | 100% | Overall bank width and thickness. |
| Cloud Density | 80/100 | How often seeded groups form, not opacity. |
| Cloud Height | Y 304 | Minimum center altitude of the lowest layer. |
| Toon Color Bands | On | Subtle illustrated terrain shading. |
| Painted Sun & Moon | On | Painted discs, including all eight lunar phases. |
| End Sky | 100% | Custom nebula and broken ring strength. |
| Ring Speed | 100% | Rotation and shard motion; Off freezes them. |

Set both color sliders to Off for the classic palette. The color controls respond to opaque surface colors rather than block IDs, so green blocks other than foliage can also respond. The Nether and unlisted modern Iris dimensions use a neutral pass-through.

## Compatibility

Minecraft Java Edition only. This is a shader pack, not a resource pack or a mod. Use the shader loader release appropriate for your game version.

The previous 0.8 release was game-tested on Minecraft 1.21.1 with Iris/NeoForge. Version 1.0 ships standard legacy `world0`, `world1` and `world-1` paths alongside current Iris dimension routing, GLSL 1.30 shaders using compatibility built-ins, and the documented shared final-pass uniforms. These choices are intended to make it usable across more Iris and OptiFine-compatible loaders, including older and newer Minecraft versions, but are **not** a guarantee that every version works.

See [the compatibility notes](docs/COMPATIBILITY.md) for actual checks, test boundaries and reporting guidance. GPU-specific performance, macOS, VR, modded renderer interactions, and further game versions are not certified.

## Source layout

```
shaders/
  dimension.properties  # modern Iris dimension IDs
  shaders.properties    # exposed options and global settings
  final.*               # neutral fallback
  world0/final.*        # Overworld
  world1/final.*        # End
  world-1/final.*       # Nether, neutral
  lib/common/           # shared full-screen vertex stage
  lib/overworld/        # sky, clouds, terrain, outlines and celestial bodies
  lib/end/              # painted nebula and ring
  lang/                 # English and Turkish settings labels
tools/
  validate.py           # layout and real headless OpenGL link checks
  build.py              # deterministic shaderpack ZIP
```

To build locally, use Python 3.9 or later:

```sh
python tools/build.py
```

To compile and link the shader programs using a Linux Mesa compatibility context:

```sh
python tools/validate.py --json validation.json
```

With an unchanged copy of the previous release, you can also run a headless pixel comparison:

```sh
python tools/validate.py --stable "/path/to/Ink Drift Lite 0.8.zip"
```

The validator uses simulated color/depth buffers and the actual shader source. It does not start Minecraft.

## Feedback

If you encounter missing skies, errors, or incorrect colors, please include the Minecraft version, shader loader and version, operating system, GPU/driver, and the relevant shader log or screenshot.
