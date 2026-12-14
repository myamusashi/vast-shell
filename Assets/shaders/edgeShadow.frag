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
    vec4  cutouts0;
    vec4  cutouts1;
    vec4  shadowColor;
};

bool inCutout(float coord, vec4 c0, vec4 c1) {
    return (coord >= c0.x && coord <= c0.y)
        || (coord >= c0.z && coord <= c0.w)
        || (coord >= c1.x && coord <= c1.y)
        || (coord >= c1.z && coord <= c1.w);
}

void main() {
    if (shadowColor.a <= 0.0 || shadowBlur <= 0.0 || edgeExtent <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    int   mode  = int(edgeMode + 0.5);
    float along = (mode <= 1)
        ? (spanStart + qt_TexCoord0.x * spanLength)
        : (spanStart + qt_TexCoord0.y * spanLength);

    if (inCutout(along, cutouts0, cutouts1)) {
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

    float t     = clamp((dist + shadowBlur) / (2.0 * shadowBlur), 0.0, 1.0);
    float alpha = 1.0 - (t * t * t * (t * (t * 6.0 - 15.0) + 10.0));

    fragColor = shadowColor * (alpha * qt_Opacity);
}
