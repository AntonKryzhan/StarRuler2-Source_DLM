module random

native {
    record Sr2Mersenne repr(C) {
        state: Array<U32,624>;
        index: USize;
    }

    fn mt_seed(engine: &mut Sr2Mersenne, initial: U32) -> Unit {
        engine.state[0] = initial;
        for i in 1..624 {
            let previous: U32 = engine.state[i - 1];
            engine.state[i] = wrapping_add(wrapping_mul(U32(1812433253), previous ^ (previous >> 30)), cast<U32>(i));
        }
        engine.index = 624;
    }

    fn mt_next(engine: &mut Sr2Mersenne) -> U32 {
        if engine.index >= 624 {
            for i in 0..624 {
                let joined: U32 = (engine.state[i] & U32(2147483648))
                    | (engine.state[(i + 1) % 624] & U32(2147483647));
                let mut next: U32 = engine.state[(i + 397) % 624] ^ (joined >> 1);
                if (joined & U32(1)) != U32(0) { next = next ^ U32(2567483615); }
                engine.state[i] = next;
            }
            engine.index = 0;
        }
        let mut result: U32 = engine.state[engine.index];
        engine.index = engine.index + 1;
        result = result ^ (result >> 11);
        result = result ^ ((result << 7) & U32(2636928640));
        result = result ^ ((result << 15) & U32(4022730752));
        return result ^ (result >> 18);
    }

    fn mt_range(engine: &mut Sr2Mersenne, minimum: U32, maximum: U32) -> U32 {
        let range: U32 = wrapping_sub(maximum, minimum);
        if range == U32(0) { return minimum; }
        let mut mask: U32 = range;
        mask = mask | (mask >> 1);
        mask = mask | (mask >> 2);
        mask = mask | (mask >> 4);
        mask = mask | (mask >> 8);
        mask = mask | (mask >> 16);
        while true {
            let value: U32 = mt_next(engine) & mask;
            if value <= range { return wrapping_add(minimum, value); }
        }
    }

    fn mt_unit(engine: &mut Sr2Mersenne) -> F64 {
        let mut value: U32 = mt_next(engine);
        while value == U32(4294967295) { value = mt_next(engine); }
        return cast<F64>(value) / 4294967295.0;
    }

    export fn sr2_rng_create(initial: U32) -> OpaqueHandle {
        let mut engine: Box<Sr2Mersenne> = box<Sr2Mersenne>(zero<Sr2Mersenne>());
        mt_seed(&mut *engine, initial);
        return handle(into_raw(move engine));
    }

    export unsafe fn sr2_rng_destroy(instance: OpaqueHandle) -> Unit {
        let engine: Box<Sr2Mersenne> = from_raw(handle_ptr<Sr2Mersenne>(instance));
    }

    export unsafe fn sr2_rng_seed(instance: OpaqueHandle, initial: U32) -> Unit {
        let engine: Ptr<Sr2Mersenne> = handle_ptr<Sr2Mersenne>(instance);
        mt_seed(&mut *engine, initial);
    }

    export unsafe fn sr2_rng_next(instance: OpaqueHandle) -> U32 {
        let engine: Ptr<Sr2Mersenne> = handle_ptr<Sr2Mersenne>(instance);
        return mt_next(&mut *engine);
    }

    export unsafe fn sr2_rng_range(instance: OpaqueHandle, minimum: U32, maximum: U32) -> U32 {
        let engine: Ptr<Sr2Mersenne> = handle_ptr<Sr2Mersenne>(instance);
        return mt_range(&mut *engine, minimum, maximum);
    }

    export unsafe fn sr2_rng_double(instance: OpaqueHandle) -> F64 {
        let engine: Ptr<Sr2Mersenne> = handle_ptr<Sr2Mersenne>(instance);
        return mt_unit(&mut *engine);
    }
    record Sr2Vector3 repr(C) { x: F64; y: F64; z: F64; }
    record Sr2Vector2 repr(C) { x: F64; y: F64; }

    export unsafe fn sr2_rng_double_range(instance: OpaqueHandle, minimum: F64, maximum: F64) -> F64 {
        let engine: Ptr<Sr2Mersenne> = handle_ptr<Sr2Mersenne>(instance);
        return mt_unit(&mut *engine) * (maximum - minimum) + minimum;
    }

    export unsafe fn sr2_rng_float_range(instance: OpaqueHandle, minimum: F32, maximum: F32) -> F32 {
        let engine: Ptr<Sr2Mersenne> = handle_ptr<Sr2Mersenne>(instance);
        return cast<F32>(mt_unit(&mut *engine) * cast<F64>(maximum - minimum)) + minimum;
    }

    export unsafe fn sr2_rng_normal(instance: OpaqueHandle, minimum: F64, maximum: F64, steps: I32) -> F64 {
        let engine: Ptr<Sr2Mersenne> = handle_ptr<Sr2Mersenne>(instance);
        let mut sum: F64 = 0.0;
        if steps > 0 {
            for i in 0..cast<USize>(steps) { sum = sum + mt_unit(&mut *engine); }
        }
        return minimum + (maximum - minimum) * sum / cast<F64>(steps);
    }

    export unsafe fn sr2_rng_vector3(instance: OpaqueHandle, radius: F64, maximum: F64, shell: Bool) -> Sr2Vector3 {
        let engine: Ptr<Sr2Mersenne> = handle_ptr<Sr2Mersenne>(instance);
        let mut distance: F64 = radius;
        if shell { distance = radius + (maximum - radius) * sqrt(mt_unit(&mut *engine)); }
        let theta: F64 = mt_unit(&mut *engine) * 6.283185307179586;
        let u: F64 = mt_unit(&mut *engine) * 2.0 - 1.0;
        let s: F64 = sqrt(1.0 - u * u);
        return Sr2Vector3(s * cos(theta) * distance, s * sin(theta) * distance, u * distance);
    }

    export unsafe fn sr2_rng_vector2(instance: OpaqueHandle, radius: F64, maximum: F64, shell: Bool) -> Sr2Vector2 {
        let engine: Ptr<Sr2Mersenne> = handle_ptr<Sr2Mersenne>(instance);
        let mut distance: F64 = radius;
        if shell { distance = radius + (maximum - radius) * sqrt(mt_unit(&mut *engine)); }
        let theta: F64 = mt_unit(&mut *engine) * 6.283185307179586;
        return Sr2Vector2(distance * cos(theta), distance * sin(theta));
    }

}
