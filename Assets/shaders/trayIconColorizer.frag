#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform UniformBuffer {
    mat4  qt_Matrix;   // offset   0
    float qt_Opacity;  // offset  64
    int   mode;        // offset  68 (0 = duotone, 1 = harmonized, 2 = original)
    float isDark;      // offset  72 (1.0 = dark bar, 0.0 = light bar)
    float isHovered;   // offset  76 (1.0 = hovered over primary pill)
    vec4  monoColor;   // offset  80 (crisp monochrome tint)
    vec4  darkStop;    // offset  96 (dark end of duotone ramp)
    vec4  lightStop;   // offset 112 (light end of duotone ramp)
    vec4  accentColor; // offset 128 (theme accent for harmonization)
} ubuf;

layout(binding = 1) uniform sampler2D source;

float lumaOf(vec3 rgb) {
    return dot(rgb, vec3(0.2126, 0.7152, 0.0722));
}

float chromaOf(vec3 rgb) {
    return max(rgb.r, max(rgb.g, rgb.b)) - min(rgb.r, min(rgb.g, rgb.b));
}

vec3 adjustLuma(vec3 rgb, float targetLuma) {
    float current = lumaOf(rgb);
    if (current < 0.001)
        return vec3(targetLuma);
    vec3 shifted = rgb + vec3(targetLuma - current);
    float lo = min(shifted.r, min(shifted.g, shifted.b));
    float hi = max(shifted.r, max(shifted.g, shifted.b));
    if (lo < 0.0)
        shifted = mix(vec3(targetLuma), shifted, targetLuma / max(targetLuma - lo, 0.001));
    if (hi > 1.0)
        shifted = mix(vec3(targetLuma), shifted, (1.0 - targetLuma) / max(hi - targetLuma, 0.001));
    return clamp(shifted, 0.0, 1.0);
}

void main() {
    vec4 tex = texture(source, qt_TexCoord0);
    float a = tex.a;
    if (a < 0.004) {
        fragColor = vec4(0.0);
        return;
    }

    vec3 rgb = clamp(tex.rgb / a, 0.0, 1.0);
    float curLuma = lumaOf(rgb);
    float curChroma = chromaOf(rgb);
    float curFeat = 0.72 * curLuma + 0.28 * curChroma;

    // 5x5 coarse pass across the icon texture to classify monochrome vs multi-tone
    // and measure luminance/feature range for contrast-preserving remapping.
    float minLuma   = curLuma;
    float maxLuma   = curLuma;
    float minFeat   = curFeat;
    float maxFeat   = curFeat;
    float sumLuma   = curLuma * a;
    float sumChroma = curChroma * a;
    float sumWeight = a;

    for (int iy = 0; iy < 5; ++iy) {
        float v = (float(iy) + 0.5) / 5.0;
        for (int ix = 0; ix < 5; ++ix) {
            float u = (float(ix) + 0.5) / 5.0;
            vec4 s = texture(source, vec2(u, v));
            if (s.a > 0.25) {
                vec3 c = clamp(s.rgb / s.a, 0.0, 1.0);
                float l = lumaOf(c);
                float ch = chromaOf(c);
                float f = 0.72 * l + 0.28 * ch;
                minLuma = min(minLuma, l);
                maxLuma = max(maxLuma, l);
                minFeat = min(minFeat, f);
                maxFeat = max(maxFeat, f);
                sumLuma += l * s.a;
                sumChroma += ch * s.a;
                sumWeight += s.a;
            }
        }
    }

    float avgLuma   = sumLuma / max(sumWeight, 0.001);
    float avgChroma = sumChroma / max(sumWeight, 0.001);
    float lumaRange = maxLuma - minLuma;
    float featRange = maxFeat - minFeat;

    bool isMonochrome      = (avgChroma < 0.12) && (lumaRange < 0.22);
    bool isFlatSingleColor = (lumaRange < 0.10) && (featRange < 0.12);

    vec3 outRgb = rgb;

    if (ubuf.mode == 0) {
        // Duotone: monochrome / flat shapes take monoColor directly;
        // multi-tone badges stretch their internal range across [darkStop, lightStop].
        if (isMonochrome || isFlatSingleColor) {
            outRgb = ubuf.monoColor.rgb;
        } else {
            float t = lumaRange >= 0.16
                ? clamp((curLuma - minLuma) / lumaRange, 0.0, 1.0)
                : clamp((curFeat - minFeat) / max(featRange, 0.001), 0.0, 1.0);
            t = smoothstep(0.06, 0.94, t);
            outRgb = mix(ubuf.darkStop.rgb, ubuf.lightStop.rgb, t);
        }
    } else if (ubuf.mode == 1) {
        // Harmonized: monochrome icons match theme; colorful icons keep brand hues
        // pulled gently toward accentColor with dark/light legibility clamping.
        if (isMonochrome) {
            outRgb = ubuf.monoColor.rgb;
        } else {
            float accentLuma = max(lumaOf(ubuf.accentColor.rgb), 0.001);
            vec3 tinted = clamp(ubuf.accentColor.rgb * (curLuma / accentLuma), 0.0, 1.0);
            vec3 harmonized = mix(rgb, mix(vec3(curLuma), tinted, 0.85), 0.35);

            float relT = lumaRange >= 0.08 ? clamp((curLuma - minLuma) / lumaRange, 0.0, 1.0) : 0.7;
            if (ubuf.isHovered > 0.5) {
                float pillIsDark = 1.0 - ubuf.isDark;
                if (pillIsDark > 0.5 && maxLuma < 0.38)
                    harmonized = adjustLuma(harmonized, mix(0.32, 0.82, relT));
                else if (pillIsDark < 0.5 && minLuma > 0.68)
                    harmonized = adjustLuma(harmonized, mix(0.18, 0.62, relT));
            } else if (ubuf.isDark > 0.5 && maxLuma < 0.35) {
                harmonized = adjustLuma(harmonized, mix(0.35, 0.85, relT));
            } else if (ubuf.isDark < 0.5 && minLuma > 0.72) {
                harmonized = adjustLuma(harmonized, mix(0.16, 0.62, relT));
            }
            outRgb = harmonized;
        }
    } else {
        // Original: preserve original colors, only recoloring monochrome icons
        // that would blend into the current dark/light bar or hover pill.
        if (isMonochrome) {
            bool blendsIntoDarkBar  = (ubuf.isHovered < 0.5) && (ubuf.isDark > 0.5) && (avgLuma < 0.38);
            bool blendsIntoLightBar = (ubuf.isHovered < 0.5) && (ubuf.isDark < 0.5) && (avgLuma > 0.65);
            if (ubuf.isHovered > 0.5 || blendsIntoDarkBar || blendsIntoLightBar)
                outRgb = ubuf.monoColor.rgb;
        }
    }

    fragColor = vec4(outRgb * a, a) * ubuf.qt_Opacity;
}
