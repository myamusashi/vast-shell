#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 shadowColor;    // Automatically premultiplied by Qt Quick
    vec2 itemSize;       // ShaderEffect dimensions in logical pixels
    vec2 halfBoxSize;    // (boxWidth * 0.5 + spread, boxHeight * 0.5 + spread)
    float cornerRadius;  // Pre-clamped corner radius in pixels
    float blur;          // Blur radius in pixels
};

// Branchless exact SDF for a rounded rectangle (0 at edge, negative inside, positive outside)
float roundedBoxSDF(vec2 p, vec2 halfExtents, float r) {
    vec2 q = abs(p) - halfExtents + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void main() {
    // Convert UV [0, 1] to centered pixel coordinates
    vec2 p = (qt_TexCoord0 - 0.5) * itemSize;

    // Distance from rounded box boundary in pixels
    float dist = roundedBoxSDF(p, halfBoxSize, cornerRadius);

    // Guarantee >= 0.5px DPR-safe transition for crisp anti-aliasing when blur == 0
    float softness = max(blur, max(fwidth(dist) * 0.75, 0.5));

    // Normalized transition across [-softness, +softness]
    // Hits exact 0.0 at the quad edge (no clipping seam) and 0.5 at the box edge
    float t = clamp((dist + softness) / (2.0 * softness), 0.0, 1.0);

    // Quintic smootherstep (C2 continuous) prevents Mach banding on wide blurs
    float alpha = 1.0 - (t * t * t * (t * (t * 6.0 - 15.0) + 10.0));

    // shadowColor is already premultiplied; scale uniformly to preserve premultiplied alpha
    fragColor = shadowColor * (alpha * qt_Opacity);
}
