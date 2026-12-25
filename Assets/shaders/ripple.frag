#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    vec2  itemSize;        // ShaderEffect dimensions in logical pixels
    float glitterStrength; // 0.0 = off, ~0.45 = standard Android M3 sparkle
    float time;            // Elapsed seconds while animating
    vec4  cornerRadii;     // (topLeft, topRight, bottomRight, bottomLeft) pre-clamped px
    vec4  rippleColor;     // Premultiplied RGBA for the smooth wave wash
    vec4  glitterColor;    // Premultiplied RGBA for crystalline sparkles
    vec4  wave0;           // xy = origin px, z = expand progress [0..1], w = alpha [0..1]
    vec4  wave1;           // xy = origin px, z = expand progress [0..1], w = alpha [0..1]
};

// Branchless exact SDF for a 4-corner rounded rectangle (negative inside, positive outside)
// cornerRadii = (topLeft, topRight, bottomRight, bottomLeft)
float roundedBoxSDF4(vec2 p, vec2 halfExtents, vec4 r) {
    vec2  topOrBottom = (p.y < 0.0) ? r.xy : r.wz;
    float radius      = (p.x < 0.0) ? topOrBottom.x : topOrBottom.y;
    vec2  q           = abs(p) - halfExtents + radius;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - radius;
}

// Quintic smootherstep (C2 continuous, avoids Mach banding on wide gradients)
float smootherstep(float edge0, float edge1, float x) {
    float t = clamp((x - edge0) / max(edge1 - edge0, 1e-4), 0.0, 1.0);
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
}

// Precision-safe procedural hashes (no sine overflow across GLSL/HLSL/MSL)
float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

// Smooth 2D value noise for subtle Android-style organic wave edge turbulence
float valueNoise(vec2 p) {
    vec2  i = floor(p);
    vec2  f = fract(p);
    vec2  u = f * f * (3.0 - 2.0 * f);
    float a = hash12(i);
    float b = hash12(i + vec2(1.0, 0.0));
    float c = hash12(i + vec2(0.0, 1.0));
    float d = hash12(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Single procedural micro-sparkle lattice layer
float sparkleLayer(vec2 pos, float pitch, float density, float speed, float t) {
    vec2  scaled = pos / pitch;
    vec2  cell   = floor(scaled);
    vec2  local  = fract(scaled);
    float rnd    = hash12(cell);
    if (rnd < 1.0 - density)
        return 0.0;

    vec2  jitter    = 0.22 + 0.56 * hash22(cell + vec2(17.3, 9.1));
    float d         = length(local - jitter);
    float dotMask   = smoothstep(0.42, 0.04, d);
    float phase     = hash12(cell + vec2(71.7, 43.9)) * 6.2831853;
    float twinkle   = 0.5 + 0.5 * sin(t * speed + phase);
    twinkle        *= twinkle;
    float intensity = (rnd - (1.0 - density)) / max(density, 1e-4);
    return dotMask * twinkle * mix(0.45, 1.0, intensity);
}

// Evaluates one ripple wave; returns vec2(bodyCoverage, sparkleCoverage)
vec2 evaluateWave(vec4 wave, vec2 pixelPos, vec2 halfSize, float turbulence, float sparkleField) {
    float alpha = wave.w;
    if (alpha <= 0.001)
        return vec2(0.0);

    vec2  origin        = wave.xy;
    float progress      = clamp(wave.z, 0.0, 1.0);
    vec2  farthest      = max(origin, itemSize - origin);
    float maxRadius     = max(length(farthest), 1.0);
    vec2  rippleCenter  = mix(origin, halfSize, progress * 0.26);
    float minRadius     = clamp(min(itemSize.x, itemSize.y) * 0.14, 6.0, 18.0);
    float currentRadius = mix(minRadius, maxRadius * 1.14, progress);

    float dist          = length(pixelPos - rippleCenter);
    float edgeWarp      = turbulence * min(currentRadius * 0.055, 8.0) * (1.0 - progress * 0.45);
    float warpedDist    = dist + edgeWarp;

    // Silky feathered radial wave fill
    float edgeSoft      = max(14.0, currentRadius * 0.34);
    float waveFill      = 1.0 - smootherstep(currentRadius - edgeSoft, currentRadius + edgeSoft * 0.22, warpedDist);

    // Subtle leading-edge glow ring that softens as the ripple settles
    float ringWidth     = max(10.0, currentRadius * 0.26);
    float ringDelta     = (warpedDist - currentRadius * 0.84) / ringWidth;
    float frontRing     = exp(-ringDelta * ringDelta) * (1.0 - progress * 0.60);

    float body          = clamp(waveFill * (0.82 + 0.28 * frontRing), 0.0, 1.0) * alpha;

    // Sparkles peak along the expanding front and glisten softly through the wash
    float sparkleZone   = waveFill * mix(0.32, 1.0, clamp(frontRing * 1.45, 0.0, 1.0));
    float sparkleFade   = (1.0 - progress * 0.26) * alpha * glitterStrength;
    float sparkle       = clamp(sparkleField * sparkleZone * sparkleFade, 0.0, 1.0);

    return vec2(body, sparkle);
}

void main() {
    if (itemSize.x <= 0.0 || itemSize.y <= 0.0 || (wave0.w <= 0.001 && wave1.w <= 0.001)) {
        fragColor = vec4(0.0);
        return;
    }

    vec2  halfSize  = itemSize * 0.5;
    vec2  pixelPos  = qt_TexCoord0 * itemSize;
    float maxCorner = min(halfSize.x, halfSize.y);
    vec4  radii     = clamp(cornerRadii, vec4(0.0), vec4(maxCorner));
    float dBox      = roundedBoxSDF4(pixelPos - halfSize, halfSize, radii);
    float aa       = max(fwidth(dBox) * 0.75, 0.5);
    float clipMask = smoothstep(aa, -aa, dBox);

    if (clipMask <= 0.0001) {
        fragColor = vec4(0.0);
        return;
    }

    float turbulence = (valueNoise(pixelPos * 0.022 + vec2(time * 0.45, -time * 0.32)) - 0.5) * 2.0;

    float sparkleField = 0.0;
    if (glitterStrength > 0.001) {
        float fineGlint  = sparkleLayer(pixelPos, 3.2, 0.24, 7.2, time);
        float softGlint  = sparkleLayer(pixelPos + vec2(11.4, -7.8) + vec2(time * 2.2, -time * 1.6), 5.4, 0.20, 4.8, time);
        sparkleField     = clamp(fineGlint * 0.85 + softGlint * 0.55, 0.0, 1.25);
    }

    vec2 res0 = evaluateWave(wave0, pixelPos, halfSize, turbulence, sparkleField);
    vec2 res1 = evaluateWave(wave1, pixelPos, halfSize, turbulence, sparkleField);

    // Smooth screen union prevents abrupt pop when two waves overlap
    float totalBody    = res0.x + res1.x - res0.x * res1.x;
    float totalSparkle = res0.y + res1.y - res0.y * res1.y;

    // Premultiplied Porter-Duff source-over compositing
    vec4 baseCol  = rippleColor * totalBody;
    vec4 sparkCol = glitterColor * totalSparkle;
    vec4 combined = sparkCol + baseCol * (1.0 - sparkCol.a);

    fragColor = combined * (clipMask * qt_Opacity);
}
