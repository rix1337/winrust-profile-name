//! Writes the program's icon and the store icon, a name badge: `cargo run --example icons`.

fn png(size: u32, px: &[u8]) -> Vec<u8> {
    let mut out = Vec::new();
    let mut e = png::Encoder::new(&mut out, size, size);
    e.set_color(png::ColorType::Rgba);
    e.set_depth(png::BitDepth::Eight);
    e.write_header().unwrap().write_image_data(px).unwrap();
    out
}

/// Distance to a rectangle with round corners; negative inside. In parts of the tile, from its middle.
fn slab(x: f32, y: f32, (cx, cy): (f32, f32), (w, h): (f32, f32), r: f32) -> f32 {
    let (dx, dy) = ((x - cx).abs() - w + r, (y - cy).abs() - h + r);
    dx.max(0.0).hypot(dy.max(0.0)) + dx.max(dy).min(0.0) - r
}

fn tile(size: u32) -> Vec<u8> {
    let s = size as f32;
    (0..size * size).flat_map(|i| {
        let (x, y) = (((i % size) as f32 + 0.5) / s - 0.5, ((i / size) as f32 + 0.5) / s - 0.5);
        let cover = |d: f32| (0.5 - d * s).clamp(0.0, 1.0);
        let head = (x + 0.17).hypot(y + 0.07) - 0.065;
        let body = slab(x, y, (-0.17, 0.115), (0.115, 0.065), 0.06);
        let lines = slab(x, y, (0.13, -0.06), (0.135, 0.032), 0.032).min(slab(x, y, (0.09, 0.08), (0.095, 0.032), 0.032));
        let card = cover(slab(x, y, (0.0, 0.02), (0.36, 0.25), 0.07));
        let ink = cover(head.min(body).min(lines));
        let t = y + 0.5;
        let mix = |from: f32, to: f32| {
            let ground = from + (to - from) * t;
            let paper = ground + (255.0 - ground) * card;
            (paper + (ground - paper) * ink) as u8
        };
        [mix(150.0, 104.0), mix(110.0, 62.0), mix(245.0, 214.0), (cover(slab(x, y, (0.0, 0.0), (0.5, 0.5), 0.22)) * 255.0) as u8]
    }).collect()
}

fn main() {
    std::fs::write("media/icon.png", png(256, &tile(256))).unwrap();
    let pictures: Vec<(u32, Vec<u8>)> = [16, 20, 24, 32, 48, 64, 256].map(|s| (s, png(s, &tile(s)))).into();
    let mut ico = vec![0, 0, 1, 0, pictures.len() as u8, 0];
    let mut at = 6 + 16 * pictures.len() as u32;
    for (s, p) in &pictures {
        ico.extend([*s as u8, *s as u8, 0, 0, 1, 0, 32, 0]);
        ico.extend((p.len() as u32).to_le_bytes());
        ico.extend(at.to_le_bytes());
        at += p.len() as u32;
    }
    pictures.iter().for_each(|(_, p)| ico.extend(p));
    std::fs::write("res/app.ico", ico).unwrap();
}
