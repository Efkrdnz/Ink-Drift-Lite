// Replace the sky dome boundary with a continuous fog-to-zenith ramp.
// Retain luminous details from Minecraft's celestial textures and sunset.
// Sun altitude keeps the transition continuous across the clock rollover.
float twilight(vec3 sun) {
    return (1.0 - smoothstep(-0.32, 0.025, sun.y)) * (1.0 - 0.84 * rainStrength);
}
vec3 horizon(vec3 scene, vec3 ray, vec3 sun) {
    vec3 ramp = mix(fogColor, skyColor, smoothstep(-0.035, 0.42, ray.y));
    float blend = smoothstep(-0.32, -0.08, ray.y) * (1.0 - smoothstep(0.18, 0.46, ray.y));
    vec3 baseline = max(skyColor, fogColor);
    vec3 detail = max(scene - baseline, vec3(0.0));
    float hot = max(detail.r, max(detail.g, detail.b));
    float disk = smoothstep(0.975, 0.991, abs(dot(ray, sun)));
    float luminous = smoothstep(0.025, 0.17, hot);
    vec3 sky = mix(scene, ramp, blend * (1.0 - max(luminous, disk * smoothstep(0.0, 0.04, hot))));
    float night = twilight(sun);
    if (night > 0.0) {
        float altitude = smoothstep(-0.07, 0.67, ray.y);
        vec3 indigo = mix(vec3(0.245,0.162,0.422), vec3(0.038,0.055,0.186), altitude);
        float moon = max(0.0, -dot(ray, sun));
        float glow = smoothstep(0.78, 1.0, moon);
#if CELESTIAL_ART == 1
        // Earthshine falls away toward the new moon.
        float phaseLight = abs(float(moonPhase) - 4.0) * 0.25;
        indigo += vec3(0.055,0.085,0.155) * glow * glow * phaseLight;
#else
        indigo += vec3(0.10,0.16,0.30) * glow * glow;
#endif
        // Screen blend leaves the brightest stars and moon pixels intact.
        sky += (1.0 - sky) * indigo * night * smoothstep(-0.36, -0.02, ray.y);
    }
    // The broad vanilla sunset fan crosses the sky dome boundary. Rebuild
    // its low-frequency glow continuously while retaining the solar sprite.
    float sunset = (1.0 - smoothstep(0.145, 0.32, abs(sun.y))) * (1.0 - rainStrength);
    if (sunset > 0.0) {
        float facing = dot(ray, sun);
        float fan = smoothstep(-0.4, 0.81, facing);
        float fade = 1.0 - smoothstep(0.035, 0.37, abs(ray.y));
        float halo = smoothstep(0.94, 1.0, facing);
        vec3 ember = mix(ramp, vec3(0.83,0.315,0.185), 0.75 * fan);
        ember += vec3(0.25,0.18,0.057) * halo * halo;
        float solar = smoothstep(0.63,0.86,scene.g) * smoothstep(0.99,0.997,facing);
        sky = mix(sky, ember, sunset * fan * fade * (1.0 - solar));
    }
    return sky;
}
