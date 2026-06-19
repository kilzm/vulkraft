#version 460 core
#extension GL_EXT_nonuniform_qualifier : require

layout(location = 0) in vec3 fNormal;
layout(location = 1) in vec2 fTexCoord;
layout(location = 2) in vec3 fFragPos;
layout(location = 3) in vec3 fViewPos;
layout(location = 4) in vec3 fCameraPos;
layout(location = 5) in flat uint fTexIndex;

layout(set = 1, binding = 0) uniform sampler2D fTexture[];

layout(location = 0) out vec4 outColor;

void main() {
    vec4 texSample = texture(fTexture[nonuniformEXT(fTexIndex)], fTexCoord);
    
    if (texSample.a < 0.1) {
        discard;
    }

    float distance = length(fFragPos - fCameraPos);
    vec4 fogColor = vec4(0.5, 0.7, 1.0, 1.0);
    float fogFactor = exp(-pow(distance * 0.0014, 4.0));
    fogFactor = clamp(fogFactor, 0.0, 1.0);

    vec3 light = normalize(vec3(0.5, 1.0, -0.5));
    vec3 diffuse = max(dot(fNormal, light), 0.0) * texSample.rgb;
    vec3 combined = 0.4 * diffuse + 0.6 * texSample.rgb;
    outColor = mix(fogColor, vec4(combined, 1.0), fogFactor);
}
