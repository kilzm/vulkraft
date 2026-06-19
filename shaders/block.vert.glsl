#version 460 core

layout(location = 0) in uint vPosition;
layout(location = 1) in uint vExtra;

layout(set = 0, binding = 0) uniform transforms {
    mat4 modelView;
    mat4 projection;
    vec3 cameraPos;
} ubo;

layout(push_constant) uniform push_constant {
    vec3 chunkOffset;
} pc;

layout(location = 0) out vec3 fNormal;
layout(location = 1) out vec2 fTexCoord;
layout(location = 2) out vec3 fFragPos;
layout(location = 3) out vec3 fViewPos;
layout(location = 4) out vec3 fCameraPos;
layout(location = 5) out flat uint fTexIndex;

vec3 getPosition(uint posBits) {
    uint x = bitfieldExtract(posBits, 0, 6);
    uint x_ = bitfieldExtract(posBits, 6, 4);
    uint y = bitfieldExtract(posBits, 10, 8);
    uint y_ = bitfieldExtract(posBits, 18, 4);
    uint z = bitfieldExtract(posBits, 22, 6);
    uint z_ = bitfieldExtract(posBits, 28, 4);

    return vec3(
        float(x_) / 16.0 + float(x),
        float(y_) / 16.0 + float(y),
        float(z_) / 16.0 + float(z)
    );
}

vec2 getTexCoords(uint extraBits) {
    uint u = bitfieldExtract(extraBits, 8, 4);
    uint v = bitfieldExtract(extraBits, 12, 4);
    return vec2(float(u) / 8.0, float(v) / 8.0);
}

vec3 getNormal(uint extraBits) {
    vec3 normals[] = {
        vec3(0.0, 1.0, 0.0),
        vec3(0.0, -1.0, 0.0),
        vec3(0.0, 0.0, 1.0),
        vec3(1.0, 0.0, 1.0),
        vec3(1.0, 0.0, 0.0),
        vec3(1.0, 0.0, -1.0),
        vec3(0.0, 0.0, -1.0),
        vec3(-1.0, 0.0, -1.0),
        vec3(-1.0, 0.0, 0.0),
        vec3(-1.0, 0.0, 1.0),
    };

    uint index = bitfieldExtract(extraBits, 16, 4);
    return normals[index];
}

uint getTextureIndex(uint extraBits) {
    return bitfieldExtract(extraBits, 0, 8);
}

void main() {
    fCameraPos = ubo.cameraPos;
    fNormal = getNormal(vExtra);
    fTexCoord = getTexCoords(vExtra);
    fTexIndex = getTextureIndex(vExtra);

    vec3 position = getPosition(vPosition);

    vec4 worldPos = vec4(position + pc.chunkOffset, 1.0);
    fFragPos = worldPos.xyz;

    vec4 viewPos = ubo.modelView * worldPos;
    fViewPos = viewPos.xyz;

    gl_Position = ubo.projection * viewPos;
}
