#version 130

#define CELESTIAL_ART 1 // [0 1]
#define INK_LEVEL 2 // [0 1 2 3]
#define CLOUD_ART 1 // [0 1]
#define INK_WIDTH 1 // [1 2 3 4]
#define CLOUD_SIZE 100 // [60 70 80 90 100 110 120 130 140]
#define CLOUD_DENSITY 80 // [10 20 30 40 50 60 70 80 90 100]
#define CLOUD_HEIGHT 304 // [272 288 304 320 336 352 368 384 400 416 432]
#define COLOR_BANDS 1 // [0 1]
#define TERRAIN_VIBRANCE 50 // [0 10 20 30 40 50 60 70 80 90 100]
#define FOLIAGE_LIFT 60 // [0 10 20 30 40 50 60 70 80 90 100]

uniform sampler2D colortex0;
uniform sampler2D depthtex0;
uniform sampler2D depthtex2;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform int isEyeInWater;
in vec2 uv;

uniform vec3 fogColor;
uniform vec3 skyColor;
uniform vec3 sunPosition;
uniform float viewHeight;
#if CELESTIAL_ART == 1
uniform int moonPhase;
#include "/lib/overworld/bodies.glsl"
#endif

#include "/lib/overworld/depth.glsl"
#include "/lib/overworld/sky.glsl"
#include "/lib/overworld/clouds.glsl"
#include "/lib/overworld/terrain.glsl"

void main() {
    vec3 scene = texture(colortex0, uv).rgb;
    vec3 outColor = scene;
    ivec2 size = textureSize(depthtex2, 0);
    ivec2 p = clamp(ivec2(uv * vec2(size)), ivec2(0), size - 1);
    float front = texelFetch(depthtex0, p, 0).r;
    float opaque = texelFetch(depthtex2, p, 0).r;
    if (isEyeInWater == 0) {
        bool covered = front < opaque;

        if (opaque < 1.0 && !covered) {
#if COLOR_BANDS == 1
            float lum = dot(scene, vec3(0.2126, 0.7152, 0.0722));
            float band = (floor(lum * 7.0) + 0.5) / 7.0;
            outColor *= clamp(1.0 + (band - lum) * 0.55, 0.91, 1.09);
#endif
#if TERRAIN_VIBRANCE > 0 || FOLIAGE_LIFT > 0
            if (distanceToCamera(opaque) > 0.65) {
                vec3 lightDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
                outColor = terrainColor(outColor, lightDir.y);
            }
#endif
#if INK_LEVEL > 0
            float z = distanceToCamera(opaque);
            float edge = max(max(relativeEdge(p + ivec2(INK_WIDTH, 0), size, z),
                                 relativeEdge(p - ivec2(INK_WIDTH, 0), size, z)),
                             max(relativeEdge(p + ivec2(0, INK_WIDTH), size, z),
                                 relativeEdge(p - ivec2(0, INK_WIDTH), size, z)));
            float ink = smoothstep(0.065, 0.27, edge) * (1.0 - smoothstep(90.0, 190.0, z));
            vec3 tintedInk = outColor * vec3(0.32, 0.39, 0.51);
            outColor = mix(outColor, tintedInk, ink * (0.23 + 0.20 * float(INK_LEVEL)));
#endif
        }
    }
    if (isEyeInWater == 0 && front >= opaque) {
        vec4 view = gbufferProjectionInverse * vec4(uv * 2.0 - 1.0, 1.0, 1.0);
        vec3 ray = normalize(mat3(gbufferModelViewInverse) * view.xyz);
        vec3 sun = normalize(mat3(gbufferModelViewInverse) * sunPosition);
        if (opaque >= 1.0) outColor = horizon(scene, ray, sun);
        else if (sun.y < 0.025 && distanceToCamera(opaque) > 0.65) {
            // Keep highlights and warm local light out of the cool shadow tint.
            float y = dot(scene, vec3(0.213,0.715,0.072));
            float warm = smoothstep(0.025, 0.20, scene.r - scene.b);
            float shadow = smoothstep(0.0,0.17,y) * (1.0 - smoothstep(0.23,0.62,y));
            vec3 cool = outColor * vec3(0.97,0.94,1.06) + vec3(0.038,0.047,0.128) * shadow;
            vec3 amber = outColor * vec3(1.065,1.008,0.94);
            outColor = mix(outColor, mix(cool, amber, warm), twilight(sun));
        }
        float transmission = 1.0;
#if CLOUD_ART == 1
        float limit = opaque >= 1.0 ? 1631.0 : distanceToCamera(opaque) * length(view.xyz) / abs(view.z);
        if (limit > 3.0) outColor = cloudBanks(outColor, ray, sun, limit, transmission);
#endif
#if CELESTIAL_ART == 1
        if (opaque >= 1.0 && transmission > 0.0 && abs(dot(ray,sun)) > 0.93 && ray.y > -0.09)
            outColor = mix(outColor, paintBodies(outColor,ray,sun,moonPhase,rainStrength), transmission);
#endif
    }
    gl_FragData[0] = vec4(clamp(outColor, 0.0, 1.0), 1.0);
}
