#version 450

layout(set = 1, binding = 0, std140) uniform uniforms {
    mat4 transform;
};

layout(location = 0) in vec3 pos;

layout(location = 0) out vec3 tex_coord_out;

void main() {
    gl_Position = transform * vec4(pos, 1);
    tex_coord_out = pos;
}
