module math3d

native {
    trust "system.math";
    extern "C" fn tan(value: F64) -> F64 from "system.math" guarantees(NoUnwind);
    extern "C" fn atan2(y: F64, x: F64) -> F64 from "system.math" guarantees(NoUnwind);
    extern "C" fn pow(value: F64, exponent: F64) -> F64 from "system.math" guarantees(NoUnwind);

    fn sr2_tan(value: F64) -> F64 { unsafe { return tan(value); } }
    fn sr2_atan2(y: F64, x: F64) -> F64 { unsafe { return atan2(y, x); } }
    fn sr2_pow(value: F64, exponent: F64) -> F64 { unsafe { return pow(value, exponent); } }

    record Sr2Vec3 repr(C) { x: F64; y: F64; z: F64; }
    record Sr2Quaternion repr(C) { xyz: Sr2Vec3; w: F64; }
    record Sr2ScreenPoint repr(C) { x: I32; y: I32; }
    record Sr2Ray repr(C) { start: Sr2Vec3; end: Sr2Vec3; }
    record Sr2Matrix repr(C) { values: Array<F64, 16>; }

    fn sr2_vadd(a: Sr2Vec3, b: Sr2Vec3) -> Sr2Vec3 {
        return Sr2Vec3(a.x + b.x, a.y + b.y, a.z + b.z);
    }

    fn sr2_vsub(a: Sr2Vec3, b: Sr2Vec3) -> Sr2Vec3 {
        return Sr2Vec3(a.x - b.x, a.y - b.y, a.z - b.z);
    }

    fn sr2_vscale(a: Sr2Vec3, scale: F64) -> Sr2Vec3 {
        return Sr2Vec3(a.x * scale, a.y * scale, a.z * scale);
    }

    fn sr2_vdot(a: Sr2Vec3, b: Sr2Vec3) -> F64 {
        return a.x * b.x + a.y * b.y + a.z * b.z;
    }

    fn sr2_vcross(a: Sr2Vec3, b: Sr2Vec3) -> Sr2Vec3 {
        return Sr2Vec3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z,
            a.x * b.y - a.y * b.x);
    }

    fn sr2_vnormalize(a: Sr2Vec3) -> Sr2Vec3 {
        let length: F64 = sr2_vdot(a, a);
        if length == 0.0 { return a; }
        return sr2_vscale(a, 1.0 / sqrt(length));
    }

    fn sr2_vzero(a: Sr2Vec3) -> Bool {
        return a.x == 0.0 && a.y == 0.0 && a.z == 0.0;
    }

    fn sr2_qinverse(q: Sr2Quaternion) -> Sr2Quaternion {
        return Sr2Quaternion(sr2_vscale(q.xyz, -1.0), q.w);
    }

    fn sr2_qmul(a: Sr2Quaternion, b: Sr2Quaternion) -> Sr2Quaternion {
        return Sr2Quaternion(sr2_vadd(sr2_vadd(sr2_vscale(b.xyz, a.w),
            sr2_vscale(a.xyz, b.w)), sr2_vcross(a.xyz, b.xyz)),
            a.w * b.w - sr2_vdot(a.xyz, b.xyz));
    }

    fn sr2_qrotate(q: Sr2Quaternion, vector: Sr2Vec3) -> Sr2Vec3 {
        return sr2_qmul(sr2_qmul(q, Sr2Quaternion(vector, 0.0)), sr2_qinverse(q)).xyz;
    }

    fn sr2_qaxis(axis: Sr2Vec3, radians: F64) -> Sr2Quaternion {
        return Sr2Quaternion(sr2_vscale(axis, sin(radians * 0.5)), cos(radians * 0.5));
    }

    fn sr2_qnormalize(q: Sr2Quaternion) -> Sr2Quaternion {
        let length: F64 = sr2_vdot(q.xyz, q.xyz) + q.w * q.w;
        if length == 0.0 || length == 1.0 { return q; }
        let scale: F64 = 1.0 / sqrt(length);
        return Sr2Quaternion(sr2_vscale(q.xyz, scale), q.w * scale);
    }

    fn sr2_abs(value: F64) -> F64 {
        if value < 0.0 { return -value; }
        return value;
    }

    fn sr2_clamp(value: F64, minimum: F64, maximum: F64) -> F64 {
        let mut result: F64 = value;
        if !(result > minimum) { result = minimum; }
        if !(result < maximum) { result = maximum; }
        return result;
    }

    export fn sr2_projection(fov_degrees: F64, aspect: F64, near: F64, far: F64,
        vulkan: Bool) -> Sr2Matrix {
        let ymax: F64 = near * sr2_tan(fov_degrees * 3.141592653589793 / 360.0);
        let xmax: F64 = ymax * aspect;
        let mut matrix: Sr2Matrix = zero<Sr2Matrix>();
        matrix.values[0] = (2.0 * near) / (xmax + xmax);
        matrix.values[5] = (2.0 * near) / (ymax + ymax);
        matrix.values[11] = -1.0;
        if vulkan {
            matrix.values[5] = -matrix.values[5];
            matrix.values[10] = -far / (far - near);
            matrix.values[14] = -near * far / (far - near);
        }
        else {
            matrix.values[10] = (-far - near) / (far - near);
            matrix.values[14] = (-2.0 * near * far) / (far - near);
        }
        return matrix;
    }
}
