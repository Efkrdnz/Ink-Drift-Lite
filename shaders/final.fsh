#version 130

// Intentionally leave dimensions without dedicated art unchanged.
uniform sampler2D colortex0;
in vec2 uv;

void main() {
    gl_FragData[0] = texture(colortex0, uv);
}
