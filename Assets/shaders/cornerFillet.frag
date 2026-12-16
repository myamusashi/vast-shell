#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float corner;
    float radius;
    float shadowBlur;
    float shadowSolidity;
    float edgeHorizontal;
    float edgeVertical;
    vec2  origin;
    vec2  resolution;
    vec4  cutoutsHorizontal0;
    vec4  cutoutsHorizontal1;
    vec4  cutoutsVertical0;
    vec4  cutoutsVertical1;
    vec4  fillColor;
    vec4  shadowColor;
};

float cutoutMask(float coord, vec4 c0, vec4 c1, float aa) {
    float m = 0.0;
    if (c0.y > c0.x)
        m = max(m, smoothstep(c0.x - aa, c0.x + aa, coord) * (1.0 - smoothstep(c0.y - aa, c0.y + aa, coord)));
    if (c0.w > c0.z)
        m = max(m, smoothstep(c0.z - aa, c0.z + aa, coord) * (1.0 - smoothstep(c0.w - aa, c0.w + aa, coord)));
    if (c1.y > c1.x)
        m = max(m, smoothstep(c1.x - aa, c1.x + aa, coord) * (1.0 - smoothstep(c1.y - aa, c1.y + aa, coord)));
    if (c1.w > c1.z)
        m = max(m, smoothstep(c1.z - aa, c1.z + aa, coord) * (1.0 - smoothstep(c1.w - aa, c1.w + aa, coord)));
    return m;
}

float shadowFalloff(float dist, float blur, float solidity) {
    float s         = clamp(solidity, 0.0, 1.0);
    float edgeStart = mix(-blur, blur - min(blur, 1.0), s);
    float t         = clamp((dist - edgeStart) / max(blur - edgeStart, 1e-4), 0.0, 1.0);
    return 1.0 - (t * t * t * (t * (t * 6.0 - 15.0) + 10.0));
}

void main() {
    vec2 worldPos = origin + qt_TexCoord0 * resolution;
    vec2 p        = qt_TexCoord0 * resolution;
    int  c        = int(corner + 0.5);
    if (c == 1 || c == 2) p.x = resolution.x - p.x;
    if (c == 2 || c == 3) p.y = resolution.y - p.y;

    float dBox   = max(p.x - radius, p.y - radius);
    float dHole  = radius - length(p - vec2(radius));
    float d      = max(dBox, dHole);
    float aa     = max(fwidth(d) * 0.75, 0.25);
    float cov    = (radius > 0.0 && fillColor.a > 0.0) ? smoothstep(aa, -aa, d) : 0.0;

    float aaH    = max(fwidth(worldPos.x) * 0.5, 0.25);
    float aaV    = max(fwidth(worldPos.y) * 0.5, 0.25);
    float effectiveHorizontal = edgeHorizontal * (1.0 - cutoutMask(worldPos.x, cutoutsHorizontal0, cutoutsHorizontal1, aaH));
    float effectiveVertical   = edgeVertical * (1.0 - cutoutMask(worldPos.y, cutoutsVertical0, cutoutsVertical1, aaV));

    float shadowAlpha = 0.0;
    if (shadowBlur > 0.0 && shadowColor.a > 0.0 && (effectiveHorizontal > 0.0 || effectiveVertical > 0.0)) {
        if (effectiveHorizontal > 0.0 && effectiveVertical > 0.0) {
            float dIn = (p.x < radius && p.y < radius)
                ? (radius - length(vec2(radius) - p))
                : min(p.x, p.y);
            float cornerWeight = min(effectiveHorizontal, effectiveVertical);
            shadowAlpha        = shadowFalloff(max(0.0, dIn), shadowBlur, shadowSolidity) * cornerWeight;
            if (effectiveHorizontal > cornerWeight)
                shadowAlpha = max(shadowAlpha, shadowFalloff(max(0.0, p.y), shadowBlur, shadowSolidity) * effectiveHorizontal);
            if (effectiveVertical > cornerWeight)
                shadowAlpha = max(shadowAlpha, shadowFalloff(max(0.0, p.x), shadowBlur, shadowSolidity) * effectiveVertical);
        } else if (effectiveHorizontal > 0.0) {
            shadowAlpha = shadowFalloff(max(0.0, p.y), shadowBlur, shadowSolidity) * effectiveHorizontal;
        } else {
            shadowAlpha = shadowFalloff(max(0.0, p.x), shadowBlur, shadowSolidity) * effectiveVertical;
        }
    }

    vec4 fill   = fillColor * cov;
    vec4 shadow = shadowColor * (shadowAlpha * (1.0 - cov));
    fragColor   = (fill + shadow) * qt_Opacity;
}
