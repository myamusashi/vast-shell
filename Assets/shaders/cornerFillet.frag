#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float corner;
    float radius;
    float shadowBlur;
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

bool inCutout(float coord, vec4 c0, vec4 c1) {
    return (coord >= c0.x && coord <= c0.y)
        || (coord >= c0.z && coord <= c0.w)
        || (coord >= c1.x && coord <= c1.y)
        || (coord >= c1.z && coord <= c1.w);
}

float shadowFalloff(float dist, float blur) {
    float t = clamp((dist + blur) / (2.0 * blur), 0.0, 1.0);
    return 1.0 - (t * t * t * (t * (t * 6.0 - 15.0) + 10.0));
}

void main() {
    vec2 worldPos = origin + qt_TexCoord0 * resolution;
    vec2 p        = qt_TexCoord0 * resolution;
    int  c        = int(corner + 0.5);
    if (c == 1 || c == 2) p.x = resolution.x - p.x;
    if (c == 2 || c == 3) p.y = resolution.y - p.y;

    float cov = 0.0;
    if (radius > 0.0 && fillColor.a > 0.0 && p.x < radius && p.y < radius) {
        float d = length(p - vec2(radius)) - radius;
        cov     = smoothstep(-0.75, 0.75, d);
    }

    float effectiveHorizontal = inCutout(worldPos.x, cutoutsHorizontal0, cutoutsHorizontal1) ? 0.0 : edgeHorizontal;
    float effectiveVertical   = inCutout(worldPos.y, cutoutsVertical0, cutoutsVertical1) ? 0.0 : edgeVertical;

    float shadowAlpha = 0.0;
    if (shadowBlur > 0.0 && shadowColor.a > 0.0 && (effectiveHorizontal > 0.0 || effectiveVertical > 0.0)) {
        if (effectiveHorizontal > 0.0 && effectiveVertical > 0.0) {
            float dIn = (p.x < radius && p.y < radius)
                ? (radius - length(vec2(radius) - p))
                : min(p.x, p.y);
            float cornerWeight = min(effectiveHorizontal, effectiveVertical);
            shadowAlpha        = shadowFalloff(max(0.0, dIn), shadowBlur) * cornerWeight;
            if (effectiveHorizontal > cornerWeight)
                shadowAlpha = max(shadowAlpha, shadowFalloff(max(0.0, p.y), shadowBlur) * effectiveHorizontal);
            if (effectiveVertical > cornerWeight)
                shadowAlpha = max(shadowAlpha, shadowFalloff(max(0.0, p.x), shadowBlur) * effectiveVertical);
        } else if (effectiveHorizontal > 0.0) {
            shadowAlpha = shadowFalloff(max(0.0, p.y), shadowBlur) * effectiveHorizontal;
        } else {
            shadowAlpha = shadowFalloff(max(0.0, p.x), shadowBlur) * effectiveVertical;
        }
    }

    vec4 fill   = fillColor * cov;
    vec4 shadow = shadowColor * (shadowAlpha * (1.0 - cov));
    fragColor   = (fill + shadow) * qt_Opacity;
}
