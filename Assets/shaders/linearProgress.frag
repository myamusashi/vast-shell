#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float barStart;
    float barEnd;
    float cornerRadius;
    float waveAmplitude;
    float waveFrequency;
    float wavePhase;
    float trackHeight;
    vec2  resolution;
    vec4  indicatorColor;
};

void main() {
    float startX = max(0.0, barStart);
    float endX   = min(resolution.x, barEnd);
    float drawW  = endX - startX;
    if (drawW <= 0.0 || trackHeight <= 0.0 || indicatorColor.a <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    vec2  p       = qt_TexCoord0 * resolution;
    float centerY = resolution.y * 0.5;
    float halfH   = trackHeight * 0.5;
    float d       = 0.0;

    if (waveAmplitude <= 0.001) {
        vec2  halfSize = vec2(drawW * 0.5, halfH);
        float cr       = min(cornerRadius, min(halfSize.x, halfSize.y));
        vec2  q        = abs(p - vec2((startX + endX) * 0.5, centerY)) - halfSize + cr;
        d              = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - cr;
    } else {
        const float PI2  = 6.283185307179586;
        float capStartX  = startX + halfH;
        float capEndX    = endX - halfH;
        float span       = max(capEndX - capStartX, 0.0);
        float k          = (PI2 * waveFrequency) / max(resolution.x, 1.0);
        float ampRamp    = smoothstep(0.0, max(trackHeight * 2.0, 8.0), drawW);
        float effAmp     = waveAmplitude * ampRamp;

        float argStart   = capStartX * k + wavePhase;
        float argEnd     = capEndX * k + wavePhase;
        vec2  capStart   = vec2(capStartX, centerY + effAmp * sin(argStart));
        vec2  capEnd     = vec2(capEndX, centerY + effAmp * sin(argEnd));

        if (span <= 0.001) {
            d = length(p - vec2((startX + endX) * 0.5, centerY)) - min(halfH, drawW * 0.5);
        } else {
            float dCaps = min(length(p - capStart), length(p - capEnd)) - halfH;
            float dBody = 1e6;
            if (p.x >= capStartX && p.x <= capEndX) {
                float arg  = p.x * k + wavePhase;
                float wy   = centerY + effAmp * sin(arg);
                float dy   = effAmp * k * cos(arg);
                dBody      = abs(p.y - wy) * inversesqrt(1.0 + dy * dy) - halfH;
            }
            d = min(dBody, dCaps);
        }
    }

    float cov = smoothstep(0.75, -0.75, d);
    fragColor = indicatorColor * cov * qt_Opacity;
}
