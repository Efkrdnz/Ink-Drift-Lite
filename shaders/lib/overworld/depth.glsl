float distanceToCamera(float depth) {
    return abs(gbufferProjection[3][2] /
        max(abs(depth * 2.0 - 1.0 + gbufferProjection[2][2]), 1e-6));
}
float relativeEdge(ivec2 pixel, ivec2 size, float centerDistance) {
    float d = texelFetch(depthtex2, clamp(pixel, ivec2(0), size - 1), 0).r;
    return (distanceToCamera(d) - centerDistance) / max(centerDistance, 1.0);
}
