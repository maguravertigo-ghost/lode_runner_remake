shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 10.0, 0.1) = 1.0;
uniform vec2 sprite_dimensions = vec2(1.0, 1.0); // Set rows/cols if using a sprite sheet

void fragment() {
    vec4 current_pixel = texture(TEXTURE, UV);
    
    // Check alpha channels around the current pixel
    vec2 size = TEXTURE_PIXEL_SIZE * outline_width * sprite_dimensions;
    float alpha = current_pixel.a;
    
    alpha += texture(TEXTURE, UV + vec2(size.x, 0.0)).a;
    alpha += texture(TEXTURE, UV + vec2(-size.x, 0.0)).a;
    alpha += texture(TEXTURE, UV + vec2(0.0, size.y)).a;
    alpha += texture(TEXTURE, UV + vec2(0.0, -size.y)).a;
    
    // Clamp the alpha so the outline doesn't look washed out
    alpha = min(alpha, 1.0);
    
    // Mix the outline with the original sprite color
    vec3 final_color = mix(current_pixel.rgb, outline_color.rgb, alpha - current_pixel.a);
    COLOR = vec4(final_color, alpha);
}
