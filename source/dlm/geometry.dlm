module geometry
import math3d

native {
    record Sr2Vertex repr(C) {
        u: F32;
        v: F32;
        nx: F32;
        ny: F32;
        nz: F32;
        x: F32;
        y: F32;
        z: F32;
    }

    record Sr2Face repr(C) { a: U16; b: U16; c: U16; }

    export unsafe fn sr2_mesh_normalization(vertices: Ptr<Sr2Vertex>, count: USize) -> Sr2Matrix {
        let mut matrix: Sr2Matrix = zero<Sr2Matrix>();
        if count == 0 || count > 65536 || vertices == null<Sr2Vertex>() { return matrix; }
        let source: ForeignBuffer<Sr2Vertex> = foreign(vertices,count);
        let mut minimum: Sr2Vec3 = Sr2Vec3(cast<F64>(source[0].x),cast<F64>(source[0].y),cast<F64>(source[0].z));
        let mut maximum: Sr2Vec3 = minimum;
        for index in 0..count {
            let point: Sr2Vec3 = Sr2Vec3(cast<F64>(source[index].x),cast<F64>(source[index].y),cast<F64>(source[index].z));
            if !is_finite(point.x) || !is_finite(point.y) || !is_finite(point.z) { return matrix; }
            if point.x < minimum.x { minimum.x = point.x; }
            if point.y < minimum.y { minimum.y = point.y; }
            if point.z < minimum.z { minimum.z = point.z; }
            if point.x > maximum.x { maximum.x = point.x; }
            if point.y > maximum.y { maximum.y = point.y; }
            if point.z > maximum.z { maximum.z = point.z; }
        }
        let center: Sr2Vec3 = sr2_vscale(sr2_vadd(minimum,maximum),0.5);
        let mut radius: F64 = 0.0;
        for index in 0..count {
            let point: Sr2Vec3 = Sr2Vec3(cast<F64>(source[index].x),cast<F64>(source[index].y),cast<F64>(source[index].z));
            let offset: Sr2Vec3 = sr2_vsub(point,center);
            let distance: F64 = sr2_vdot(offset,offset);
            if distance > radius { radius = distance; }
        }
        let mut scale: F64 = 1.0;
        if radius != 0.0 { scale = 1.0 / sqrt(radius); }
        matrix.values[0] = scale;
        matrix.values[5] = scale;
        matrix.values[10] = scale;
        matrix.values[12] = -center.x * scale;
        matrix.values[13] = -center.y * scale;
        matrix.values[14] = -center.z * scale;
        matrix.values[15] = 1.0;
        return matrix;
    }

    export unsafe fn sr2_sphere_fill(vertical: U32, horizontal: U32,
        vertex_data: Ptr<Sr2Vertex>, vertex_capacity: USize,
        face_data: Ptr<Sr2Face>, face_capacity: USize) -> Bool {
        let mut rows: USize = cast<USize>(vertical);
        let mut columns: USize = cast<USize>(horizontal);
        if rows < 2 { rows = 2; }
        if columns < 2 { columns = 2; }
        let stride: USize = columns + 1;
        if vertex_capacity != (rows + 1) * stride
            || face_capacity != 2 * (rows - 1) * columns { return false; }
        let mut vertices: ForeignBuffer<Sr2Vertex> = foreign(vertex_data, vertex_capacity);
        let mut faces: ForeignBuffer<Sr2Face> = foreign(face_data, face_capacity);
        let vf: F32 = cast<F32>(rows);
        let hf: F32 = cast<F32>(columns);
        for row in 0..(rows + 1) {
            let v: F32 = cast<F32>(row) / vf;
            let mut height: F32 = 1.0;
            let mut width: F32 = 0.0;
            if row == rows { height = -1.0; }
            else {
                if row != 0 {
                    let latitude: F64 = 3.141592653589793 / 2.0
                        - 3.141592653589793 * cast<F64>(cast<F32>(row)) / cast<F64>(vf);
                    height = cast<F32>(sin(latitude));
                    width = cast<F32>(cos(latitude));
                }
            }
            for column in 0..stride {
                let angle: F32 = F32(6.283185307179586) * cast<F32>(column % columns) / hf;
                let mut x: F32 = 0.0;
                let mut z: F32 = 0.0;
                if row != 0 && row != rows {
                    x = cos(angle) * width;
                    z = sin(angle) * width;
                }
                vertices[row * stride + column] = Sr2Vertex(cast<F32>(column) / hf, v,
                    x, height, z, x, height, z);
            }
        }
        let mut output: USize = 0;
        for row in 0..rows {
            let line: USize = row * stride;
            let next: USize = (row + 1) * stride;
            for column in 0..columns {
                if row != 0 {
                    faces[output] = Sr2Face(cast<U16>((column + line) % 65536),
                        cast<U16>((column + line + 1) % 65536), cast<U16>((column + next) % 65536));
                    output = output + 1;
                }
                if row != rows - 1 {
                    faces[output] = Sr2Face(cast<U16>((column + line + 1) % 65536),
                        cast<U16>((column + next + 1) % 65536), cast<U16>((column + next) % 65536));
                    output = output + 1;
                }
            }
        }
        return true;
    }
}
