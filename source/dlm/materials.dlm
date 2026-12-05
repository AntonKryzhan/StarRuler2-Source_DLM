module materials

native {
    record Sr2Color repr(C) { r: F32; g: F32; b: F32; a: F32; }
    record Sr2Material repr(C) {
        culling: U32;
        depth_test: U32;
        base: U32;
        draw_mode: U32;
        depth_write: Bool;
        lighting: Bool;
        normalize_normals: Bool;
        intermediate: Bool;
        wrap_u: U32;
        wrap_v: U32;
        filter_min: U32;
        filter_mag: U32;
        mipmap: Bool;
        diffuse: Sr2Color;
    }

    record Sr2Blend repr(C) {
        enabled: U32;
        source_color: U32;
        destination_color: U32;
        source_alpha: U32;
        destination_alpha: U32;
        alpha_test: Bool;
    }

    export fn sr2_material_default() -> Sr2Material {
        return Sr2Material(2, 1, 0, 0, true, true, false, false,
            0, 0, 1, 1, true, Sr2Color(1.0, 1.0, 1.0, 1.0));
    }

    fn sr2_material_valid(material: Sr2Material) -> Bool {
        return material.culling <= 3 && material.depth_test <= 7 && material.base <= 4
            && material.draw_mode <= 1 && material.wrap_u <= 3 && material.wrap_v <= 3
            && material.filter_min <= 1 && material.filter_mag <= 1
            && is_finite(material.diffuse.r) && is_finite(material.diffuse.g)
            && is_finite(material.diffuse.b) && is_finite(material.diffuse.a);
    }

    export fn sr2_material_blend(base: U32, intermediate: Bool) -> Sr2Blend {
        if base == 0 { return Sr2Blend(0, 1, 0, 1, 0, false); }
        if base == 1 { return Sr2Blend(1, 1, 1, 1, 0, false); }
        if base == 4 { return Sr2Blend(1, 1, 7, 1, 7, true); }
        if intermediate { return Sr2Blend(1, 6, 7, 1, 7, true); }
        return Sr2Blend(1, 6, 7, 6, 7, true);
    }

    fn sr2_material_pipeline_key(material: Sr2Material) -> U32 {
        let mut key: U32 = material.culling | (material.depth_test << 2)
            | (material.base << 6) | (material.draw_mode << 9);
        if material.depth_write { key = key | 32; }
        if material.intermediate { key = key | 1024; }
        return key;
    }

    fn sr2_material_sampler_key(material: Sr2Material) -> U32 {
        let mut key: U32 = material.wrap_u | (material.wrap_v << 2)
            | (material.filter_min << 4) | (material.filter_mag << 5);
        if material.mipmap { key = key | 64; }
        return key;
    }

    fn sr2_material_address(mode: U32) -> U32 {
        if mode == 1 { return 3; }
        if mode == 2 { return 2; }
        if mode == 3 { return 1; }
        return 0;
    }

    export unsafe fn sr2_image_to_rgba(source: Ptr<U8>, source_bytes: USize,
        width: U32, height: U32, format: U32, destination: Ptr<U8>, destination_bytes: USize) -> Bool {
        if width == 0 || width > 4096 || height == 0 || height > 4096 || format > 3
            || source == null<U8>() || destination == null<U8>() { return false; }
        let pixels: USize = cast<USize>(width) * cast<USize>(height);
        let mut channels: USize = 1;
        if format == 2 { channels = 3; }
        if format == 3 { channels = 4; }
        if source_bytes < pixels * channels || destination_bytes < pixels * 4 { return false; }
        let input: ForeignBuffer<U8> = foreign(source,source_bytes);
        let mut output: ForeignBuffer<U8> = foreign(destination,destination_bytes);
        for pixel in 0..pixels {
            let mut r: U8 = 255;
            let mut g: U8 = 255;
            let mut b: U8 = 255;
            let mut a: U8 = 255;
            if format == 0 { r = input[pixel]; g = r; b = r; }
            if format == 1 { a = input[pixel]; }
            if format >= 2 {
                r = input[pixel * channels];
                g = input[pixel * channels + 1];
                b = input[pixel * channels + 2];
            }
            if format == 3 { a = input[pixel * 4 + 3]; }
            output[pixel * 4] = r;
            output[pixel * 4 + 1] = g;
            output[pixel * 4 + 2] = b;
            output[pixel * 4 + 3] = a;
        }
        return true;
    }

    export unsafe fn sr2_rgba_downsample(source: Ptr<U8>, source_bytes: USize,
        width: U32, height: U32, destination: Ptr<U8>, destination_bytes: USize) -> Bool {
        if width == 0 || height == 0 || width > 4096 || height > 4096
            || source == null<U8>() || destination == null<U8>() { return false; }
        let mut w: USize = cast<USize>(width) / 2;
        let mut h: USize = cast<USize>(height) / 2;
        if w == 0 { w = 1; }
        if h == 0 { h = 1; }
        if source_bytes < cast<USize>(width) * cast<USize>(height) * 4
            || destination_bytes < w * h * 4 { return false; }
        let input: ForeignBuffer<U8> = foreign(source, source_bytes);
        let mut output: ForeignBuffer<U8> = foreign(destination, destination_bytes);
        for y in 0..h {
            for x in 0..w {
                let x0: USize = x * 2;
                let y0: USize = y * 2;
                let mut x1: USize = x0 + 1;
                let mut y1: USize = y0 + 1;
                if x1 >= cast<USize>(width) { x1 = x0; }
                if y1 >= cast<USize>(height) { y1 = y0; }
                for channel in 0..USize(4) {
                    let value: U32 = 2
                        + cast<U32>(input[(y0 * cast<USize>(width) + x0) * 4 + channel])
                        + cast<U32>(input[(y0 * cast<USize>(width) + x1) * 4 + channel])
                        + cast<U32>(input[(y1 * cast<USize>(width) + x0) * 4 + channel])
                        + cast<U32>(input[(y1 * cast<USize>(width) + x1) * 4 + channel]);
                    output[(y * w + x) * 4 + channel] = cast<U8>(value / 4);
                }
            }
        }
        return true;
    }
}
