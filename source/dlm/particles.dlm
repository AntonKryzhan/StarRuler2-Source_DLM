module particles

native {
    record Sr2ParticleStep repr(C) {
        x: F64;
        y: F64;
        z: F64;
        age: F32;
        expired: Bool;
    }

    export fn sr2_particle_step(x: F64, y: F64, z: F64,
        vx: F32, vy: F32, vz: F32, age: F32, life: F32, time: F32) -> Sr2ParticleStep {
        let next: F32 = age + time;
        if next >= life { return Sr2ParticleStep(x, y, z, next, true); }
        return Sr2ParticleStep(x + cast<F64>(vx * time), y + cast<F64>(vy * time),
            z + cast<F64>(vz * time), next, false);
    }

    export unsafe fn sr2_bezier_float(data: Ptr<F32>, length: USize, default_value: F32,
        percent: F32) -> F32 {
        if length == 0 { return default_value; }
        let source: ForeignBuffer<F32> = foreign(data, length);
        if length == 1 { return source[0]; }
        if length == 2 { return source[0] + (source[1] - source[0]) * percent; }
        let mut count: USize = length;
        if count > 100 { count = 100; }
        let mut values: Array<F32,100> = zero<Array<F32,100>>();
        for i in 0..count { values[i] = source[i]; }
        while count > 1 {
            count = count - 1;
            for i in 0..count { values[i] = values[i] + (values[i + 1] - values[i]) * percent; }
        }
        return values[0];
    }

    fn color_channel(a: U32, b: U32, percent: F32) -> U32 {
        let from: F32 = cast<F32>(a);
        let delta: F32 = cast<F32>(cast<I32>(b) - cast<I32>(a));
        return cast<U32>(trunc(from + delta * percent));
    }

    fn color_mix(a: U32, b: U32, percent: F32) -> U32 {
        if percent <= 0.0 { return a; }
        if percent >= 1.0 { return b; }
        let red: U32 = color_channel(a & U32(255), b & U32(255), percent);
        let green: U32 = color_channel((a >> 8) & U32(255), (b >> 8) & U32(255), percent);
        let blue: U32 = color_channel((a >> 16) & U32(255), (b >> 16) & U32(255), percent);
        let alpha: U32 = color_channel(a >> 24, b >> 24, percent);
        return red | (green << 8) | (blue << 16) | (alpha << 24);
    }

    export unsafe fn sr2_bezier_color(data: Ptr<U32>, length: USize, default_value: U32,
        percent: F32) -> U32 {
        if length == 0 { return default_value; }
        let source: ForeignBuffer<U32> = foreign(data, length);
        if length == 1 { return source[0]; }
        if length == 2 { return color_mix(source[0], source[1], percent); }
        let mut count: USize = length;
        if count > 100 { count = 100; }
        let mut values: Array<U32,100> = zero<Array<U32,100>>();
        for i in 0..count { values[i] = source[i]; }
        while count > 1 {
            count = count - 1;
            for i in 0..count { values[i] = color_mix(values[i], values[i + 1], percent); }
        }
        return values[0];
    }
}
