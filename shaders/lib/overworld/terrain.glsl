#if TERRAIN_VIBRANCE > 0 || FOLIAGE_LIFT > 0
// Work on the banded surface before the ink is applied. Both operations
// fade near black and leave neutral snow and the brightest colors alone.
vec3 terrainColor(vec3 c, float sunHeight) {
    float high = max(c.g, max(c.r, c.b));
    float low = min(c.g, min(c.r, c.b));
    float chroma = (high - low) / max(0.10, high);
    float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
    float daylight = smoothstep(-0.23, 0.22, sunHeight);
    float rangeWeight = smoothstep(0.045, 0.165, luma) * (1.0 - smoothstep(0.54, 0.93, high));
    float weight = rangeWeight * mix(0.16, 1.0, daylight);
    vec3 room = max(c * (1.0 - c), vec3(0.0));
    vec3 result = c;
#if TERRAIN_VIBRANCE > 0
    // Expand muted hues most. Taper each channel before it reaches a limit.
    float muted = smoothstep(0.035, 0.18, chroma) * (1.0 - 0.84 * smoothstep(0.23, 0.78, chroma));
    float amount = float(TERRAIN_VIBRANCE) * 0.0042 * muted * weight;
    result += amount * room * (4.0 * (c - luma) + 0.16);
#endif
#if FOLIAGE_LIFT > 0
    // Select the green hue family continuously, including cool spruce and
    // yellow-green grass. Keep each biome's tint instead of assigning one.
    float green = min(c.g - c.b, c.g - c.r + 0.10 * (c.g - c.b));
    float mask = smoothstep(0.025, 0.235, green / max(0.10, high));
    float gain = float(FOLIAGE_LIFT) * 0.0062 * weight * mask;
    gain *= 1.0 - 0.26 * smoothstep(0.48, 0.90, chroma);
    result += gain * room * vec3(0.64, 1.0, 0.48);
#endif
    return result;
}
#endif
