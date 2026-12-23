// Signed shapes use the apparent radius of the disc as their unit.
float id6Fill(float distance, float aa) {
    return 1.0 - smoothstep(-aa, aa, distance);
}

// A prominence curls back into the limb. Offset the inner ellipse to
// taper the hook at the tip instead of drawing concentric hoops.
float id6Curl(vec2 p) {
    float outer = length((p - vec2(0.97, 0.0)) * vec2(1.38, 1.0)) - 0.215;
    float inner = length((p - vec2(0.946, 0.027)) * vec2(1.42, 1.0)) - 0.176;
    return max(outer, -inner);
}

vec3 id6Sun(vec3 sky, vec2 p, float r, float aa, float altitude, float elevation) {
    float sunset = 1.0 - smoothstep(0.01, 0.34, altitude);
    vec3 gold = mix(vec3(1.0, 0.734, 0.208), vec3(1.0, 0.395, 0.126), sunset);
    vec3 ink = mix(vec3(0.86, 0.458, 0.115), vec3(0.775, 0.216, 0.123), sunset);
    vec3 cream = mix(vec3(1.0, 0.993, 0.873), vec3(1.0, 0.922, 0.586),
                     sunset * (1.0 - smoothstep(-0.06, 0.14, elevation)));
    float air = max(r - 1.0, 0.0);
    float haze = 0.34 * exp2(-2.55 * air * air) + 0.38 * exp2(-6.4 * air);
    sky = mix(sky, mix(gold, cream, 0.46), haze);
    if (r > 1.34) return sky;

    // Short asymmetric tongues of plasma, one on each side of the sun.
    vec2 a = mat2(0.8, -0.6, 0.6, 0.8) * p;
    vec2 b = mat2(-0.96, 0.28, -0.28, -0.96) * p;
    float flare = min(id6Curl(a), id6Curl((b - vec2(1, 0)) * vec2(1.42, -0.79) + vec2(1, 0)));
    flare = min(flare, length((a - vec2(1.172, -0.14)) * vec2(1.5, 0.86)) - 0.038);
    flare = min(flare, length((b - vec2(1.073, 0.245)) * vec2(1.0, 0.7)) - 0.021);
    sky = mix(sky, gold, id6Fill(flare - 0.018, aa));
    sky = mix(sky, cream, id6Fill(flare + 0.004, aa));

    // Harmonics vary the width of the amber line and inner brush stroke.
    vec2 u = p / max(r, 0.001);
    vec2 v = vec2(u.x*u.x - u.y*u.y, 2.0*u.x*u.y);
    vec2 w = vec2(v.x*v.x - v.y*v.y, 2.0*v.x*v.y);
    float curl = dot(v, w.yx) + 0.56 * (w.x*w.x - w.y*w.y);
    float edge = r - 1.0 - 0.007 * curl;
    float band = length(p - vec2(-0.032, 0.044)) - 0.024 * curl;
    vec3 color = mix(cream, mix(cream, gold, 0.45), smoothstep(0.27, 1.0, band));
    color = mix(color, mix(gold, cream, 0.29), smoothstep(0.86 - aa, 0.86 + aa, band));
    color = mix(color, gold, id6Fill(-edge - 0.103 - 0.014 * curl, aa));
    color = mix(color, ink, id6Fill(-edge - 0.032, aa));
    return mix(sky, color, id6Fill(edge, aa));
}

// Compress craters along their radial axis near the limb. The offset
// basin leaves a bright lip opposite the deeper edge of the impact.
vec3 id6Crater(vec3 rock, vec2 p, vec2 center, float size, float aa) {
    vec2 q = p - center;
    q += center * dot(q, center) * 1.12;
    float d = length(q) - size;
    vec3 lip = mix(vec3(0.925, 0.986, 1.0), vec3(0.392, 0.549, 0.782),
                   smoothstep(-0.35, 0.42, (q.y - q.x * 0.47) / size));
    rock = mix(rock, lip, id6Fill(d, aa));
    float bowl = length(q - vec2(-0.06, 0.115) * size) - 0.75 * size;
    return mix(rock, vec3(0.538, 0.695, 0.874), id6Fill(bowl, aa));
}

vec3 id6Moon(vec3 sky, vec2 p, float r, float aa, int phase) {
    // The lit width follows the projection of the spherical terminator.
    // Positive local X follows the moon's travel, towards the waxing limb.
    float quarter = float(phase) * 0.7853981634;
    float extent = cos(quarter);
    float beam = (1.0 + extent) * 0.5;
    float air = max(r - 1.0, 0.0);
    sky += (1.0 - sky) * vec3(0.17, 0.265, 0.34) * beam * exp2(-3.2 * air);
    if (r > 1.0 + aa) return sky;
    float boundary = extent * sqrt(max(0.0, 1.0 - p.y * p.y));
    float side = phase < 4 ? p.x : -p.x;
    float lit = phase == 0 ? 1.0 : phase == 4 ? 0.0 : id6Fill(side - boundary, aa);
    // Earthshine is opaque to background stars, even at new moon.
    vec3 shade = mix(vec3(0.079, 0.103, 0.244), vec3(0.149, 0.201, 0.376),
                     smoothstep(0.34, 1.0, r));
    vec3 rock = mix(vec3(0.919, 0.983, 1.0), vec3(0.657, 0.827, 1.0),
                    smoothstep(0.32, 1.0, length(p + vec2(0.092, -0.11))));
    // Two connected seas with a narrow cape and small satellite basins.
    float sea = min(length(p - vec2(-0.42, 0.285)) - 0.291,
                    length(p - vec2(-0.18, 0.40)) - 0.186);
    sea = min(sea, length((p - vec2(-0.616, 0.037)) * vec2(1.0, 0.714)) - 0.171);
    sea = max(sea, 0.173 - length(p - vec2(-0.255, 0.018)));
    sea = min(sea, length((p - vec2(0.257, 0.237)) * vec2(0.842, 1.1)) - 0.167);
    sea = min(sea, length(p - vec2(0.444, 0.113)) - 0.124);
    sea = min(sea, length(p - vec2(0.509, -0.056)) - 0.073);
    rock = mix(rock, vec3(0.615, 0.783, 0.941), id6Fill(sea, aa));
    rock = id6Crater(rock, p, vec2(-0.48, 0.351), 0.207, aa);
    rock = id6Crater(rock, p, vec2(-0.187, 0.616), 0.076, aa);
    rock = id6Crater(rock, p, vec2(0.622, 0.368), 0.143, aa);
    rock = id6Crater(rock, p, vec2(-0.562, -0.463), 0.091, aa);
    rock = id6Crater(rock, p, vec2(0.24, -0.512), 0.167, aa);
    rock = id6Crater(rock, p, vec2(0.481, -0.373), 0.069, aa);
    rock = mix(rock, vec3(0.943, 0.992, 1.0), smoothstep(0.884, 0.932, r));
    rock = mix(rock, vec3(0.462, 0.694, 0.952), id6Fill(0.965 - r, aa));
    vec3 color = mix(shade + (rock - 0.8) * 0.087, rock, lit);
    return mix(sky, color, id6Fill(r - 1.0, aa));
}

vec3 paintBodies(vec3 sky, vec3 ray, vec3 sun, int phase, float rain) {
    float alignment = dot(ray, sun);
    if (abs(alignment) < 0.93 || ray.y < -0.09 || rain >= 1.0) return sky;
    bool solar = alignment > 0.0;
    vec3 axis = solar ? sun : -sun;
    // The normal to Minecraft's orbital plane stays fixed through zenith.
    vec3 tangent = normalize(vec3(-axis.y, axis.x, 0.0));
    vec3 north = cross(tangent, axis);
    float radius = solar ? 0.099 : 0.095;
    vec2 p = vec2(dot(ray, tangent), dot(ray, north)) / radius;
    float r = length(p);
    float aa = 0.83 / (viewHeight * radius);
    vec3 body = solar ? id6Sun(sky, p, r, aa, axis.y, ray.y) : id6Moon(sky, p, r, aa, phase);
    float visibility = smoothstep(-0.09, 0.006, ray.y) * (1.0 - rain);
    return mix(sky, body, visibility);
}
