module geometry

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
