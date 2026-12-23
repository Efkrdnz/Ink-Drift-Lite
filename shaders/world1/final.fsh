#version 130

#define END_SKY 100 // [0 25 50 75 100 125]
#define RING_SPEED 100 // [0 50 100 150 200]
uniform vec3 cameraPosition;
uniform float frameTimeCounter;
uniform sampler2D colortex0;
uniform sampler2D depthtex0;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;
uniform int isEyeInWater;
in vec2 uv;
#if END_SKY > 0
#include "/lib/end/ring.glsl"
#endif

void main() {
    vec3 scene = texture(colortex0, uv).rgb;
#if END_SKY > 0
    ivec2 size = textureSize(depthtex0, 0);
    ivec2 p = clamp(ivec2(uv * vec2(size)), ivec2(0), size - 1);
    if (isEyeInWater == 0 && texelFetch(depthtex0, p, 0).r >= 1.0) {
        vec4 view = gbufferProjectionInverse * vec4(uv * 2.0 - 1.0, 1.0, 1.0);
        vec3 ray = normalize(mat3(gbufferModelViewInverse) * view.xyz);
        const float strength = float(END_SKY) * 0.01;
        scene = mix(scene, endSky(ray) * max(1.0, strength), min(strength, 1.0));
    }
#endif
    gl_FragData[0] = vec4(clamp(scene, 0.0, 1.0), 1.0);
}
