#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float shadowBlur;
    float shadowSolidity;
    vec2  origin;
    vec2  resolution;
    vec2  topCutout;
    vec2  bottomCutout;
    vec2  rightCutout;
    vec2  sideCutout;
    vec4  hole;
    vec4  screenInsets;
    vec4  mainBounds;
    vec4  mainProfile;
    vec4  sessionBounds;
    vec4  sessionProfile;
    vec4  volumeBounds;
    vec4  volumeProfile;
    vec4  fillColor;
    vec4  shadowColor;
};

const float farAway = 1e6;

float shadowFalloff(float dist) {
    float edgeStart = mix(-shadowBlur, shadowBlur - min(shadowBlur, 1.0), clamp(shadowSolidity, 0.0, 1.0));
    float t = clamp((dist - edgeStart) / max(shadowBlur - edgeStart, 1e-4), 0.0, 1.0);
    return 1.0 - (t * t * t * (t * (t * 6.0 - 15.0) + 10.0));
}

float sdBox(vec2 p, vec2 lower, vec2 upper) {
    vec2 q = abs(p - 0.5 * (lower + upper)) - 0.5 * (upper - lower);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

// The concave fillets extend into the ends of a section where it meets the body on its right.
float sdJoin(vec2 p, float radius) {
    if (radius <= 0.0)
        return farAway;
    float box = sdBox(p, vec2(-radius, -1.0), vec2(1.0, radius));
    float arc = radius - length(p - vec2(-radius, radius));
    return max(box, arc);
}

float sdSection(vec2 p, vec4 bounds, vec4 profile) {
    if (bounds.z <= 0.0 || bounds.w <= 0.0)
        return farAway;

    p -= bounds.xy;
    float padding = shadowBlur + 2.0;
    if (p.x < -padding || p.x > bounds.z + padding || p.y < -profile.z - padding || p.y > bounds.w + profile.w + padding)
        return farAway;

    // Extend a pixel into the backing section to keep the antialiased contour continuous at the join.
    vec2 extent = vec2(bounds.z + 1.0, bounds.w);
    vec2 q = p - 0.5 * extent;
    float corner = q.y < 0.0 ? profile.x : profile.y;
    float radius = q.x < 0.0 ? min(corner, 0.5 * min(bounds.z, bounds.w)) : 0.0;
    vec2 rounded = abs(q) - 0.5 * extent + radius;
    float body = length(max(rounded, 0.0)) + min(max(rounded.x, rounded.y), 0.0) - radius;
    float topJoin = sdJoin(vec2(p.x - bounds.z, -p.y), profile.z);
    float bottomJoin = sdJoin(vec2(p.x - bounds.z, p.y - bounds.w), profile.w);
    return min(body, min(topJoin, bottomJoin));
}

float frameShadow(vec2 p) {
    float distance = farAway;
    if (screenInsets.x > 0.0)
        distance = min(distance, max(0.0, p.x - hole.x));
    if (screenInsets.y > 0.0 && (p.x < topCutout.x || p.x > topCutout.y))
        distance = min(distance, max(0.0, p.y - hole.y));
    bool rightCutoutActive = (p.y >= rightCutout.x && p.y < rightCutout.y) || (p.y >= sideCutout.x && p.y < sideCutout.y);
    if (screenInsets.z > 0.0 && !rightCutoutActive)
        distance = min(distance, max(0.0, hole.z - p.x));
    if (screenInsets.w > 0.0 && (p.x < bottomCutout.x || p.x > bottomCutout.y))
        distance = min(distance, max(0.0, hole.w - p.y));
    return shadowColor.a * shadowFalloff(distance);
}

void main() {
    if (fillColor.a <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 p = origin + qt_TexCoord0 * resolution;
    float d = min(sdSection(p, mainBounds, mainProfile), min(sdSection(p, sessionBounds, sessionProfile),
                                                            sdSection(p, volumeBounds, volumeProfile)));
    float aa = clamp(fwidth(d) * 0.75, 0.25, 1.0);
    float coverage = 1.0 - smoothstep(-aa, aa, d);
    vec4 shadow = vec4(0.0);

    if (shadowBlur > 0.0 && shadowColor.a > 0.0 && coverage < 1.0) {
        float targetAlpha = shadowColor.a * shadowFalloff(max(0.0, d));
        float backgroundAlpha = frameShadow(p);
        float alpha = max(0.0, targetAlpha - backgroundAlpha) / max(1.0 - backgroundAlpha, 1e-5);
        shadow = shadowColor * ((alpha / shadowColor.a) * (1.0 - coverage));
    }

    fragColor = (fillColor * coverage + shadow) * qt_Opacity;
}
