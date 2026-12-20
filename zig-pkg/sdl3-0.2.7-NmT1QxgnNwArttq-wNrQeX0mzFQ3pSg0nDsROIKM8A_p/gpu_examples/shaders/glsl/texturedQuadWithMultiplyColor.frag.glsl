#version 450

layout(set = 2, binding = 0) uniform sampler2D tex0;
layout(set = 3, binding = 0) uniform MultiplyColor { vec4 multiply_color; };

layout(location = 0) in vec2 tex_coord;

layout(location = 0) out vec4 color_out;

void main() {
    color_out = texture(tex0, tex_coord) * multiply_color;
}
