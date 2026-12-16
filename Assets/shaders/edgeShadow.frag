#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float edgeMode;      // 0=top (fade down), 1=bottom (fade up), 2=left (fade right), 3=right (fade left)
    float spanStart;
    float spanLength;
    float edgeExtent;
    float shadowBlur;
    float shadowSolidity;
    vec4  cutouts0;
    vec4  cutouts1;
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

void main() {
    int   mode  = int(edgeMode + 0.5);
    float along = (mode <= 1)
        ? (spanStart + qt_TexCoord0.x * spanLength)
        : (spanStart + qt_TexCoord0.y * spanLength);
    float aa    = max(fwidth(along) * 0.5, 0.25);

    if (shadowColor.a <= 0.0 || shadowBlur <= 0.0 || edgeExtent <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float cutoutFactor = 1.0 - cutoutMask(along, cutouts0, cutouts1, aa);
    if (cutoutFactor <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float dist = (mode == 0) ? (qt_TexCoord0.y * edgeExtent)
               : (mode == 1) ? ((1.0 - qt_TexCoord0.y) * edgeExtent)
               : (mode == 2) ? (qt_TexCoord0.x * edgeExtent)
               : ((1.0 - qt_TexCoord0.x) * edgeExtent);

    if (dist >= shadowBlur) {
        fragColor = vec4(0.0);
        return;
    }

    float s         = clamp(shadowSolidity, 0.0, 1.0);
    float edgeStart = mix(-shadowBlur, shadowBlur - min(shadowBlur, 1.0), s);
    float t         = clamp((dist - edgeStart) / max(shadowBlur - edgeStart, 1e-4), 0.0, 1.0);
    float alpha     = (1.0 - (t * t * t * (t * (t * 6.0 - 15.0) + 10.0))) * cutoutFactor;

    fragColor = shadowColor * (alpha * qt_Opacity);
}
