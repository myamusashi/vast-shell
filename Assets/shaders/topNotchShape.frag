#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float barLeft;
    float barRight;
    float barDepth;
    float panelLeft;
    float panelRight;
    float panelDepth;
    float cornerRadius;
    float filletRadius;
    float stepFilletRadius;
    float borderOverlap;
    float shadowBlur;
    float shadowSolidity;
    float hasTopBorderShadow;
    vec2  resolution;
    vec4  fillColor;
    vec4  shadowColor;
};

float shadowFalloff(float dist, float blur, float solidity) {
    float s         = clamp(solidity, 0.0, 1.0);
    float edgeStart = mix(-blur, blur - min(blur, 1.0), s);
    float t         = clamp((dist - edgeStart) / max(blur - edgeStart, 1e-4), 0.0, 1.0);
    return 1.0 - (t * t * t * (t * (t * 6.0 - 15.0) + 10.0));
}

float sdBox(vec2 p, vec2 bMin, vec2 bMax) {
    vec2 c = 0.5 * (bMin + bMax);
    vec2 h = 0.5 * (bMax - bMin);
    vec2 q = abs(p - c) - h;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

float sdRoundedBoxAsym(vec2 p, float xMin, float xMax, float yMin, float yMax,
                       float rTL, float rTR, float rBL, float rBR) {
    vec2  c        = vec2(0.5 * (xMin + xMax), 0.5 * (yMin + yMax));
    vec2  halfSize = vec2(0.5 * (xMax - xMin), 0.5 * (yMax - yMin));
    vec2  q        = p - c;
    float rTop     = (q.x < 0.0) ? rTL : rTR;
    float rBot     = (q.x < 0.0) ? rBL : rBR;
    float r        = (q.y < 0.0) ? rTop : rBot;
    vec2  b        = abs(q) - halfSize + r;
    return length(max(b, 0.0)) + min(max(b.x, b.y), 0.0) - r;
}

float sdConcaveFillet(vec2 p, vec2 boxMin, vec2 boxMax, vec2 holeCenter, float r) {
    if (r <= 0.0)
        return 1e6;
    float dBox  = sdBox(p, boxMin, boxMax);
    float dHole = -(length(p - holeCenter) - r);
    return max(dBox, dHole);
}

void main() {
    float barW     = barRight - barLeft;
    float panelW   = panelRight - panelLeft;
    bool  hasBar   = barDepth > 0.0 && barW > 0.0;
    bool  hasPanel = panelDepth > 0.0 && panelW > 0.0;

    if ((!hasBar && !hasPanel) || fillColor.a <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    vec2  px = qt_TexCoord0 * resolution;
    float d  = 1e6;

    if (hasBar) {
        float barMaxR      = min(cornerRadius, min(barW * 0.5, barDepth * 0.5));
        float panelReveal  = hasPanel ? clamp(panelDepth / max(barMaxR, 1.0), 0.0, 1.0) : 0.0;
        float targetBarBL  = barMaxR;
        float targetBarBR  = barMaxR;

        if (hasPanel) {
            if (panelLeft <= barLeft)
                targetBarBL = 0.0;
            else
                targetBarBL = min(barMaxR, (panelLeft - barLeft) * 0.5);

            if (panelRight >= barRight)
                targetBarBR = 0.0;
            else
                targetBarBR = min(barMaxR, (barRight - panelRight) * 0.5);
        }

        float rBarBL = mix(barMaxR, targetBarBL, panelReveal);
        float rBarBR = mix(barMaxR, targetBarBR, panelReveal);
        float dBar   = sdRoundedBoxAsym(px, barLeft, barRight, -borderOverlap, barDepth, 0.0, 0.0, rBarBL, rBarBR);
        d            = min(d, dBar);
    }

    if (hasPanel) {
        float panelTop    = hasBar ? (barDepth - min(barDepth, 2.0)) : -borderOverlap;
        float panelBottom = (hasBar ? barDepth : 0.0) + panelDepth;
        float panelMaxR   = min(cornerRadius, min(panelW * 0.5, panelDepth * 0.5));
        float rPanelTL    = 0.0;
        float rPanelTR    = 0.0;

        if (hasBar && panelLeft < barLeft)
            rPanelTL = min(panelMaxR, (barLeft - panelLeft) * 0.5);
        if (hasBar && panelRight > barRight)
            rPanelTR = min(panelMaxR, (panelRight - barRight) * 0.5);

        float dPanel = sdRoundedBoxAsym(px, panelLeft, panelRight, panelTop, panelBottom, rPanelTL, rPanelTR, panelMaxR, panelMaxR);
        d            = min(d, dPanel);
    }

    // Outer top concave fillets against top screen edge / ScreenBorder
    float baseLeft  = hasBar ? barLeft : panelLeft;
    float baseRight = hasBar ? barRight : panelRight;
    float baseDepth = hasBar ? barDepth : panelDepth;
    float rBase     = min(filletRadius, baseDepth * 0.5);
    float overlap   = min((baseRight - baseLeft) * 0.5, 4.0);

    float dTopLeftFil = sdConcaveFillet(
        px,
        vec2(baseLeft - rBase, -borderOverlap),
        vec2(baseLeft + overlap, rBase),
        vec2(baseLeft - rBase, rBase),
        rBase
    );
    float dTopRightFil = sdConcaveFillet(
        px,
        vec2(baseRight - overlap, -borderOverlap),
        vec2(baseRight + rBase, rBase),
        vec2(baseRight + rBase, rBase),
        rBase
    );
    d = min(d, min(dTopLeftFil, dTopRightFil));

    // Asymmetric step fillets where bar and panel meet
    if (hasBar && hasPanel) {
        float seamY = barDepth;

        // Left step
        float diffL  = abs(panelLeft - barLeft);
        float rStepL = min(stepFilletRadius, min(diffL, min(barDepth, panelDepth) * 0.5));
        if (rStepL > 0.0) {
            if (panelLeft > barLeft) {
                float stepOverlap = min(panelW * 0.5, 4.0);
                float dStepL = sdConcaveFillet(
                    px,
                    vec2(panelLeft - rStepL, seamY - min(barDepth, 4.0)),
                    vec2(panelLeft + stepOverlap, seamY + rStepL),
                    vec2(panelLeft - rStepL, seamY + rStepL),
                    rStepL
                );
                d = min(d, dStepL);
            } else {
                float stepOverlap = min(barW * 0.5, 4.0);
                float dStepL = sdConcaveFillet(
                    px,
                    vec2(barLeft - rStepL, seamY - rStepL),
                    vec2(barLeft + stepOverlap, seamY + min(panelDepth, 4.0)),
                    vec2(barLeft - rStepL, seamY - rStepL),
                    rStepL
                );
                d = min(d, dStepL);
            }
        }

        // Right step
        float diffR  = abs(panelRight - barRight);
        float rStepR = min(stepFilletRadius, min(diffR, min(barDepth, panelDepth) * 0.5));
        if (rStepR > 0.0) {
            if (panelRight < barRight) {
                float stepOverlap = min(panelW * 0.5, 4.0);
                float dStepR = sdConcaveFillet(
                    px,
                    vec2(panelRight - stepOverlap, seamY - min(barDepth, 4.0)),
                    vec2(panelRight + rStepR, seamY + rStepR),
                    vec2(panelRight + rStepR, seamY + rStepR),
                    rStepR
                );
                d = min(d, dStepR);
            } else {
                float stepOverlap = min(barW * 0.5, 4.0);
                float dStepR = sdConcaveFillet(
                    px,
                    vec2(barRight - stepOverlap, seamY - rStepR),
                    vec2(barRight + rStepR, seamY + min(panelDepth, 4.0)),
                    vec2(barRight + rStepR, seamY - rStepR),
                    rStepR
                );
                d = min(d, dStepR);
            }
        }
    }

    float aa     = max(fwidth(d) * 0.75, 0.25);
    float cov    = smoothstep(aa, -aa, d);
    vec4  fill   = fillColor * cov;
    vec4  shadow = vec4(0.0);

    if (shadowBlur > 0.0 && shadowColor.a > 0.0 && cov < 1.0) {
        float totalDepth  = (hasBar ? barDepth : 0.0) + (hasPanel ? panelDepth : 0.0);
        float depthFade   = (hasTopBorderShadow > 0.5) ? 1.0 : clamp(totalDepth / max(shadowBlur, 1.0), 0.0, 1.0);
        float targetAlpha = shadowColor.a * shadowFalloff(max(0.0, d), shadowBlur, shadowSolidity) * depthFade;

        bool  outsideBase = px.x < (baseLeft - rBase) || px.x > (baseRight + rBase);
        float bgDist      = (hasTopBorderShadow > 0.5 && outsideBase) ? max(0.0, px.y) : 1e6;
        float bgAlpha     = (bgDist < shadowBlur) ? (shadowColor.a * shadowFalloff(bgDist, shadowBlur, shadowSolidity)) : 0.0;
        float effAlpha    = (targetAlpha > bgAlpha && bgAlpha < 0.999)
            ? (targetAlpha - bgAlpha) / (1.0 - bgAlpha)
            : 0.0;

        shadow = shadowColor * ((effAlpha / max(shadowColor.a, 1e-5)) * (1.0 - cov));
    }

    fragColor = (fill + shadow) * qt_Opacity;
}
