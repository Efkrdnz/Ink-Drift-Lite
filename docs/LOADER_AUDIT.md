# Iris loader compatibility audit

Ink Drift Lite 1.0, source commit `036310699fd6f147fb6fdd50cd405bd2058ae894`.

This audit downloaded official Fabric Iris release JARs from the [Iris release API](https://api.modrinth.com/v2/project/iris/version), verified the published SHA-1 checksums, and inspected the actual Java class archives for the shaderpack parser, final/composite renderer, shader transformation classes, and buffer/uniform names. It is a loader-interface audit, **not** an in-game launch or compatibility certification.

| Minecraft | Iris release | Official release | SHA-1 |
|---|---|---|---|
| 1.16.5 | 1.4.5 | [1turazSM](https://modrinth.com/mod/iris/version/1turazSM) | `acb756a485f35d1d34682eb89009555284951b99` |
| 1.18.2 | 1.6.11 | [ogIRhnAJ](https://modrinth.com/mod/iris/version/ogIRhnAJ) | `974ebb9ca30bf433d3533d385c461839e8adfbf2` |
| 1.19–1.19.2 | 1.6.11 | [LgOJIpIS](https://modrinth.com/mod/iris/version/LgOJIpIS) | `90d8f8c0a209373dfc300deb03c0d2d9bd309b8a` |
| 1.20.1 | 1.7.6 | [s5eFLITc](https://modrinth.com/mod/iris/version/s5eFLITc) | `880c0b9ce38bb4997645793407c1801df83f4233` |
| 1.21.1 | 1.8.14-beta.1 | [bAo1Qhte](https://modrinth.com/mod/iris/version/bAo1Qhte) | `6776c0340845887477bfa463acc736ce7fcb6de5` |
| 1.21.11 | 1.10.8 | [ka9PDlsN](https://modrinth.com/mod/iris/version/ka9PDlsN) | `acfbe6d065b6c35d85c14da04d35e073363f3acf` |
| 26.1–26.1.2 | 1.11.4 | [sZbVsl2Q](https://modrinth.com/mod/iris/version/sZbVsl2Q) | `6a345caf8850e38dccd076f984cf02d6ec39ed83` |

All seven archives contained the final/composite pipeline, shaderpack/program set and transformation classes. Relevant sampler/uniform class constant pools contain `colortex0`, `depthtex0`, `depthtex2`, `cameraPosition`, `frameTimeCounter`, `rainStrength`, `isEyeInWater`, `skyColor`, `fogColor`, `sunPosition`, `viewHeight`, and `moonPhase`. The 1.18.2 and later archives also expose the legacy world paths and named dimension property. The older 1.16.5 loader uses legacy routing, predating Iris 1.6.5's [named dimension feature](https://modrinth.com/mod/iris/version/1.6.5%2B1.20.1); see the [dimension documentation](https://shaders.properties/current/reference/miscellaneous/dimension_properties/). The 1.16.5 and 1.18.2 archives contain base gbuffer model-view and projection names and an inverse-name suffix; actual matrix binding was not invoked.

The loader patchers themselves were not executed, and real-world rendering, dimensions, options, and GPU/driver behavior remain untested in these different game versions. The separately documented 77 links per OpenGL context and 11 exact pixel regressions used Mesa and synthetic scene inputs. Only 0.8 was previously game-tested on Minecraft 1.21.1 with Iris/NeoForge. Vulkan-based Iris builds are outside this audit.

The broader target range includes matching Iris releases for 1.16.5, 1.18.2, 1.19.x, 1.20.x and 1.21.x through 1.21.11; release availability is not proof of pack behavior. Treat other families and exact patches as intended compatibility pending real gameplay checks. See [COMPATIBILITY.md](COMPATIBILITY.md) for the runtime verification checklist.
