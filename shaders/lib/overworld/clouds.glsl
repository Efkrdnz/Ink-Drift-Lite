#if CLOUD_ART == 1
vec3 seedAt(vec2 cell) {
    vec3 p = fract(vec3(cell.xyx + vec3(17.3, 6.2, 3.4)) * vec3(0.1031, 0.11369, 0.13787));
    p += dot(p, p.yzx + 19.19);
    return fract((p.xxy + p.yzz) * p.zyx);
}

// Intersect in unit-sphere space. Save the nearest visible surface, its
// ellipsoid normal and the projected distance inside the silhouette.
void puff(vec3 ro, vec3 rd, vec3 center, vec3 radii,
          inout float nearest, inout vec3 normal, inout float inset) {
    vec3 invR = 1.0 / radii;
    vec3 q = (ro - center) * invR;
    vec3 d = rd * invR;
    float invA = 1.0 / dot(d, d);
    float mid = -dot(q, d) * invA;
    vec3 closest = q + d * mid;
    float chord = 1.0 - dot(closest, closest);
    if (chord <= 0.0) return;
    float span = sqrt(chord * invA);
    float t = mid - span;
    if (t < 0.0) t = mid + span;
    if (t <= 0.0 || t >= nearest) return;
    nearest = t;
    normal = normalize((q + d * t) * invR);
    inset = 0.5 * chord / max(length(closest * invR), 0.0001);
}

vec3 cloudBanks(vec3 scene, vec3 ray, vec3 sun, float limit, out float transmission) {
    transmission = 1.0;
    const float factor = float(CLOUD_SIZE) / 100.0;
    const float spacing = max(1.0, factor);
    const float offsetY = float(CLOUD_HEIGHT - 304);
    const float tile = 400.0 * spacing;
    // Match the two 0.4 distributions exactly at 50 and 80.
    const float density = float(CLOUD_DENSITY);
    float bankCut = density <= 50.0 ? mix(1.0, 0.39, density / 50.0) :
        density <= 80.0 ? mix(0.39, 0.055, (density - 50.0) / 30.0) :
        mix(0.055, 0.0, (density - 80.0) / 20.0);
    float puffCut = density <= 50.0 ? mix(1.0, 0.75, density / 50.0) :
        density <= 80.0 ? mix(0.75, 0.22, (density - 50.0) / 30.0) :
        mix(0.22, 0.0, (density - 80.0) / 20.0);
    const float reach = 1630.0;
    vec3 eye = cameraPosition + vec3(frameTimeCounter * 0.88, 0.0, frameTimeCounter * 0.28);
    float dy = abs(ray.y) < 0.00001 ? 0.00001 : ray.y;
    vec2 slab = (vec2(232.0, 555.0) + offsetY + vec2(-68.0,126.0) * (spacing - 1.0) - eye.y) / dy;
    float entry = max(0.0, min(slab.x, slab.y));
    float stopAt = min(min(limit, reach), max(slab.x, slab.y));
    if (stopAt <= entry) return scene;

    // Traverse only tiles crossed inside the cloud band. All lobes fit
    // inside their own tile, so the first occupied tile resolves the ray.
    vec2 cell = floor((eye.xz + ray.xz * entry) / tile);
    vec2 stepDir = mix(vec2(-1.0), vec2(1.0), greaterThanEqual(ray.xz, vec2(0.0)));
    vec2 invDir = stepDir / max(abs(ray.xz), vec2(0.000001));
    vec2 next = ((cell + max(stepDir, vec2(0.0))) * tile - eye.xz) * invDir;
    float nearest = stopAt;
    vec3 normal = vec3(0.0);
    float inset = 0.0;
    for (int i = 0; i < 8; ++i) {
        vec3 h = seedAt(cell);
        vec3 b = seedAt(cell + 43.0);
        vec2 origin = (cell + 0.5) * tile;
        // Keep every surface inside its cell, even after rotating the bank.
        // Broad banks have less lateral jitter and loftier crowns.
        bool giant = h.z > 0.83;
        float scale = giant ? 3.28 + (h.z - 0.83) * 1.18 : 2.32 + h.z * 1.14;
        scale *= factor;
        float spread = 198.0 * spacing - 56.0 * scale;
        vec2 center = origin + (h.xy * 2.0 - 1.0) * spread;
        float layer = b.x < 0.37 ? 304.0 + 55.0 * b.x :
                      b.x < 0.77 ? 343.0 + 76.0 * (b.x - 0.37) :
                                   390.0 + 110.0 * (b.x - 0.77);
        if (giant) layer = 319.0 + 76.0 * b.x;
        vec3 rel = eye - vec3(center.x, layer + offsetY, center.y);
        vec3 nearPoint = rel + ray * clamp(-dot(ray, rel), entry, nearest);
        bool bank = h.z > bankCut;
        if (bank && dot(nearPoint, nearPoint) < 3600.0 * scale * scale) {
            vec2 axis = normalize(b.yz - vec2(0.499));
            mat2 rot = mat2(axis.x, -axis.y, axis.y, axis.x);
            vec3 ro = rel, rd = ray;
            ro.xz = rot * rel.xz;
            rd.xz = rot * ray.xz;
            // Overlapping low lobes, asymmetric crowns and occasional detached wisps.
            // Avoid a shared disk under every cloud.
            vec3 form = seedAt(cell + 82.0);
            float crown = 9.0 + 16.0 * form.x;
            float lift = 6.0 + 5.0 * form.x;
            float trail = 0.6 + 0.4 * form.z;
            puff(ro,rd, vec3(-7,-4,0)*scale, vec3(28,10+4*b.x,21)*scale, nearest,normal,inset);
            puff(ro,rd, vec3(-29,1,7*h.y)*scale, vec3(16+6*h.x,11+8*form.y,16)*scale, nearest,normal,inset);
            puff(ro,rd, vec3(-15+16*h.x,lift,-5)*scale, vec3(17+7*b.y,crown,20)*scale, nearest,normal,inset);
            puff(ro,rd, vec3(14,2+6*b.y,3)*scale, vec3(18,12+7*h.x,17)*scale, nearest,normal,inset);
            puff(ro,rd, vec3(30,-4,-4)*scale, vec3(25*trail,8+7*b.z,16)*scale, nearest,normal,inset);
            puff(ro,rd, vec3(1,-4,15)*scale, vec3(14,9+5*form.z,13)*scale, nearest,normal,inset);
            if (form.y > 0.45 && !giant)
                puff(ro,rd, vec3(-45,-7,-7)*scale, vec3(10,5+3*h.y,8)*scale, nearest,normal,inset);
            else
                puff(ro,rd, vec3(28,7,-12)*scale, vec3(13,11+8*form.z,14)*scale, nearest,normal,inset);
            if (nearest < stopAt) normal.xz = transpose(rot) * normal.xz;
        }
        // A small, independently seeded group occupies a different altitude.
        // Test both groups before leaving this cell. No second traversal.
        vec3 wisp = seedAt(cell + 115.0);
        bool smallGroup = wisp.z > puffCut;
        if (smallGroup) {
            float size = (1.14 + 0.84 * wisp.x) * factor;
            vec2 shift = (wisp.xy * 2.0 - 1.0) * (135.0 * spacing);
            float altitude = layer < 365.0 ? 420.0 + 60.0 * wisp.y : 334.0 + 26.0 * wisp.y;
            vec3 q = eye - vec3(origin.x + shift.x, altitude + offsetY, origin.y + shift.y);
            vec3 miss = q + ray * clamp(-dot(q, ray), entry, nearest);
            if (dot(miss, miss) < 1089.0 * size * size) {
                vec3 axis = vec3(b.z - 0.5, 0.0, b.y - 0.5);
                axis *= inversesqrt(max(dot(axis, axis), 0.00001));
                puff(q,ray, vec3(0), vec3(12,7+5*wisp.z,11)*size, nearest,normal,inset);
                puff(q,ray, (13.0*axis-vec3(0,3,0))*size, vec3(10,6,9)*size, nearest,normal,inset);
                puff(q,ray, (-23.0*axis+vec3(0,4*wisp.x,0))*size, vec3(7,4.5,6)*size, nearest,normal,inset);
            }
        }
        if (nearest < stopAt) break;
        if (min(next.x, next.y) >= stopAt) break;
        if (next.x < next.y) {
            cell.x += stepDir.x;
            next.x += tile * abs(invDir.x);
        } else {
            cell.y += stepDir.y;
            next.y += tile * abs(invDir.y);
        }
    }
    if (nearest >= stopAt) return scene;

    float pixel = 2.0 * nearest / (viewHeight * abs(gbufferProjection[1][1]));
    float rim = 1.0 - smoothstep(0.6, 1.55, inset / max(pixel * float(INK_WIDTH), 0.001));
    float day = smoothstep(-0.12, 0.22, sun.y);
    float night = twilight(sun);
    vec3 key = sun * (2.0 * smoothstep(-0.07, 0.07, sun.y) - 1.0);
    float light = dot(normal, key) * 0.63 + normal.y * 0.37;
    vec3 underside = mix(vec3(0.105,0.137,0.235),vec3(0.59,0.69,0.82),day);
    vec3 mid = mix(vec3(0.19,0.245,0.35),vec3(0.83,0.89,0.95),day);
    vec3 top = mix(vec3(0.36,0.41,0.56),vec3(1.0,0.975,0.903),day);
    vec3 ink = mix(vec3(0.045,0.06,0.11),vec3(0.22,0.31,0.46),day);
    underside = mix(underside, vec3(0.095,0.108,0.25), night);
    mid = mix(mid, vec3(0.235,0.305,0.56), night);
    top = mix(top, vec3(0.55,0.635,0.94), night);
    vec3 color = mix(underside, mid, smoothstep(-0.53,-0.46,light));
    color = mix(color, top, smoothstep(0.04,0.10,light));
    float grazing = 1.0 - clamp(-dot(normal, ray), 0.0, 1.0);
    float silver = smoothstep(0.43, 0.96, grazing) * smoothstep(-0.37, 0.45, light);
    color = mix(color, vec3(0.74,0.78,1.0), night * silver * 0.84);
#if INK_LEVEL > 0
    color = mix(color, ink, rim * (0.82 - 0.56 * night * silver));
#endif
    color = mix(color, fogColor, 0.53 * rainStrength + 0.28 * smoothstep(225.0,1440.0,nearest));
    float coverage = (1.0 - smoothstep(820.0, reach, nearest)) * smoothstep(0.1,2.5,nearest);
    // Distant banks fade into air, but still occult the sharp limbs of the discs.
    transmission = 1.0 - smoothstep(0.0, 0.52, coverage);
    return mix(scene, color, coverage);
}
#endif
