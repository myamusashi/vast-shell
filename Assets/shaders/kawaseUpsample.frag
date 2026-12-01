#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform UniformBuffer {
    mat4  qt_Matrix;  // offset  0
    float qt_Opacity; // offset 64
    float offset;     // offset 68
    vec2  halfPixel;  // offset 72
} ubuf;

layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 stepSize = ubuf.halfPixel * ubuf.offset;

    vec4 sum = texture(source, uv + vec2(-stepSize.x * 2.0, 0.0));
    sum += texture(source, uv + vec2(-stepSize.x, stepSize.y)) * 2.0;
    sum += texture(source, uv + vec2(0.0, stepSize.y * 2.0));
    sum += texture(source, uv + vec2(stepSize.x, stepSize.y)) * 2.0;
    sum += texture(source, uv + vec2(stepSize.x * 2.0, 0.0));
    sum += texture(source, uv + vec2(stepSize.x, -stepSize.y)) * 2.0;
    sum += texture(source, uv + vec2(0.0, -stepSize.y * 2.0));
    sum += texture(source, uv + vec2(-stepSize.x, -stepSize.y)) * 2.0;

    fragColor = (sum / 12.0) * ubuf.qt_Opacity;
}
