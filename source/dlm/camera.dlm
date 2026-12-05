module camera
import math3d

native {
    record Sr2Camera repr(C) {
        rotation: Sr2Quaternion;
        center: Sr2Vec3;
        radius: F64;
        bound_min: Sr2Vec3;
        bound_max: Sr2Vec3;
        max_distance: F64;
        zoom_point: Sr2Vec3;
        zoom_line: Sr2Vec3;
        world_motion: Sr2Vec3;
        cam_motion: Sr2Vec3;
        abs_motion: Sr2Vec3;
        yaw: F64;
        pitch: F64;
        roll: F64;
        zoom: F64;
        abs_yaw: F64;
        abs_pitch: F64;
        zoom_min_distance: F64;
        near: F64;
        far: F64;
        fov: F64;
        aspect: F64;
        width: F64;
        height: F64;
        object_camera: Bool;
        linear_zoom: Bool;
        locked_rotation: Bool;
    }

    export fn sr2_camera_create() -> Sr2Camera {
        let zero: Sr2Vec3 = Sr2Vec3(0.0, 0.0, 0.0);
        return Sr2Camera(Sr2Quaternion(zero, 1.0), zero, 300.0,
            Sr2Vec3(-10000000.0, -10000000.0, -10000000.0),
            Sr2Vec3(10000000.0, 10000000.0, 10000000.0), 10000000.0,
            zero, zero, zero, zero, zero, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0,
            1.0, 1000.0, 0.8, 1.0, 0.0, 0.0, false, false, true);
    }

    unsafe fn sr2_camera_read(data: Ptr<Sr2Camera>) -> Sr2Camera {
        let state: ForeignBuffer<Sr2Camera> = foreign(data, 1);
        return state[0];
    }

    unsafe fn sr2_camera_write(data: Ptr<Sr2Camera>, value: Sr2Camera) -> Unit {
        let mut state: ForeignBuffer<Sr2Camera> = foreign(data, 1);
        state[0] = value;
    }

    fn sr2_camera_position(camera: Sr2Camera) -> Sr2Vec3 {
        if camera.object_camera { return camera.center; }
        return sr2_vadd(camera.center,
            sr2_qrotate(camera.rotation, Sr2Vec3(-camera.radius, 0.0, 0.0)));
    }

    fn sr2_camera_moved(camera: Sr2Camera, point: Sr2Vec3, percent: F64) -> Sr2Vec3 {
        let mut result: Sr2Vec3 = point;
        if sqrt(sr2_vdot(camera.cam_motion, camera.cam_motion)) > 0.00001 {
            let x: Sr2Vec3 = sr2_vnormalize(sr2_qrotate(camera.rotation, Sr2Vec3(0.0, 0.0, -1.0)));
            let y: Sr2Vec3 = sr2_vnormalize(sr2_qrotate(camera.rotation, Sr2Vec3(0.0, 1.0, 0.0)));
            let z: Sr2Vec3 = sr2_vnormalize(sr2_qrotate(camera.rotation, Sr2Vec3(1.0, 0.0, 0.0)));
            result = sr2_vadd(result, sr2_vadd(sr2_vadd(
                sr2_vscale(sr2_vscale(x, camera.cam_motion.x), percent),
                sr2_vscale(sr2_vscale(y, camera.cam_motion.y), percent)),
                sr2_vscale(sr2_vscale(z, camera.cam_motion.z), percent)));
        }
        if sqrt(sr2_vdot(camera.world_motion, camera.world_motion)) > 0.00001 {
            let mut x: Sr2Vec3 = sr2_qrotate(camera.rotation, Sr2Vec3(0.0, 0.0, -1.0));
            let mut y: Sr2Vec3 = sr2_qrotate(camera.rotation, Sr2Vec3(0.0, 1.0, 0.0));
            let mut z: Sr2Vec3 = sr2_qrotate(camera.rotation, Sr2Vec3(1.0, 0.0, 0.0));
            x.y = 0.0;
            y.x = 0.0;
            y.z = 0.0;
            z.y = 0.0;
            result = sr2_vadd(result, sr2_vadd(sr2_vadd(
                sr2_vscale(sr2_vscale(sr2_vnormalize(x), camera.world_motion.x), percent),
                sr2_vscale(sr2_vscale(sr2_vnormalize(y), camera.world_motion.y), percent)),
                sr2_vscale(sr2_vscale(sr2_vnormalize(z), camera.world_motion.z), percent)));
        }
        if sqrt(sr2_vdot(camera.abs_motion, camera.abs_motion)) > 0.00001 {
            result = sr2_vadd(result, sr2_vscale(camera.abs_motion, percent));
        }
        return Sr2Vec3(sr2_clamp(result.x, camera.bound_min.x, camera.bound_max.x),
            sr2_clamp(result.y, camera.bound_min.y, camera.bound_max.y),
            sr2_clamp(result.z, camera.bound_min.z, camera.bound_max.z));
    }

    export unsafe fn sr2_camera_rotate(data: Ptr<Sr2Camera>, axis: U32,
        radians: F64, snap: Bool, absolute: Bool, target: Bool) -> Unit {
        let mut camera: Sr2Camera = sr2_camera_read(data);
        let mut amount: F64 = radians;
        let mut direction: Sr2Vec3 = Sr2Vec3(0.0, 1.0, 0.0);
        if axis == 1 { direction = Sr2Vec3(0.0, 0.0, -1.0); }
        if axis == 2 { direction = Sr2Vec3(1.0, 0.0, 0.0); }
        if target {
            amount = -radians;
            if axis == 0 {
                let facing: Sr2Vec3 = sr2_qrotate(camera.rotation, Sr2Vec3(1.0, 0.0, 0.0));
                amount = sr2_atan2(facing.z, facing.x) - radians;
            }
        }
        if snap {
            if absolute { direction = sr2_qrotate(sr2_qinverse(camera.rotation), direction); }
            camera.rotation = sr2_qmul(camera.rotation, sr2_qaxis(direction, amount));
            if !target && (absolute || axis == 1) {
                camera.rotation = sr2_qnormalize(camera.rotation);
            }
        }
        else {
            if absolute {
                if axis == 0 {
                    if target { camera.abs_yaw = amount; }
                    else { camera.abs_yaw = camera.abs_yaw + amount; }
                }
                else {
                    if target { camera.abs_pitch = amount; }
                    else { camera.abs_pitch = camera.abs_pitch + amount; }
                }
            }
            else {
                if axis == 0 { camera.yaw = camera.yaw + amount; }
                if axis == 1 { camera.pitch = camera.pitch + amount; }
                if axis == 2 { camera.roll = camera.roll + amount; }
            }
        }
        sr2_camera_write(data, camera);
    }

    export unsafe fn sr2_camera_move(data: Ptr<Sr2Camera>, motion: Sr2Vec3,
        space: U32, scaled: Bool) -> Unit {
        let mut camera: Sr2Camera = sr2_camera_read(data);
        let mut delta: Sr2Vec3 = motion;
        if scaled { delta = sr2_vscale(delta, camera.radius); }
        if space == 0 { camera.cam_motion = sr2_vadd(camera.cam_motion, delta); }
        if space == 1 { camera.world_motion = sr2_vadd(camera.world_motion, delta); }
        if space == 2 { camera.abs_motion = sr2_vadd(camera.abs_motion, delta); }
        sr2_camera_write(data, camera);
    }

    export unsafe fn sr2_camera_zoom(data: Ptr<Sr2Camera>, factor: F64, mode: U32,
        point: Sr2Vec3, minimum: F64) -> Unit {
        let mut camera: Sr2Camera = sr2_camera_read(data);
        camera.zoom = camera.zoom * factor;
        camera.zoom_point = Sr2Vec3(0.0, 0.0, 0.0);
        camera.zoom_min_distance = 0.0;
        if mode == 1 {
            camera.zoom_point = point;
            camera.zoom_line = Sr2Vec3(0.0, 0.0, 0.0);
            camera.zoom_min_distance = minimum;
        }
        if mode == 2 { camera.zoom_line = point; }
        sr2_camera_write(data, camera);
    }

    export unsafe fn sr2_camera_radius(data: Ptr<Sr2Camera>, radius: F64) -> Unit {
        let mut camera: Sr2Camera = sr2_camera_read(data);
        camera.radius = radius;
        if camera.radius > camera.max_distance { camera.radius = camera.max_distance; }
        if camera.radius < 0.0 { camera.radius = 1.0; }
        sr2_camera_write(data, camera);
    }

    export unsafe fn sr2_camera_constraints(data: Ptr<Sr2Camera>, near: F64,
        far: F64, fov_degrees: F64, aspect: F64, width: F64, height: F64) -> Unit {
        let mut camera: Sr2Camera = sr2_camera_read(data);
        camera.near = near;
        camera.far = far;
        camera.fov = fov_degrees * (6.283185307179586 / 360.0);
        camera.aspect = aspect;
        camera.width = width;
        camera.height = height;
        sr2_camera_write(data, camera);
    }

    fn sr2_camera_lock(camera: Sr2Camera, previous: Sr2Quaternion) -> Sr2Quaternion {
        if camera.locked_rotation && sr2_qrotate(camera.rotation, Sr2Vec3(0.0, 1.0, 0.0)).y < 0.001 {
            return previous;
        }
        return camera.rotation;
    }

    export unsafe fn sr2_camera_animate_percent(data: Ptr<Sr2Camera>, percent: F64) -> Unit {
        let mut camera: Sr2Camera = sr2_camera_read(data);
        let mut previous: Sr2Quaternion = camera.rotation;
        let remaining: F64 = 1.0 - percent;
        if sr2_abs(camera.abs_pitch) > 0.00001 {
            camera.rotation = sr2_qmul(camera.rotation, sr2_qaxis(
                sr2_qrotate(sr2_qinverse(camera.rotation), Sr2Vec3(0.0, 0.0, -1.0)),
                percent * camera.abs_pitch));
        }
        camera.abs_pitch = camera.abs_pitch * remaining;
        camera.rotation = sr2_camera_lock(camera, previous);
        previous = camera.rotation;
        if sr2_abs(camera.pitch) > 0.00001 {
            camera.rotation = sr2_qmul(camera.rotation,
                sr2_qaxis(Sr2Vec3(0.0, 0.0, -1.0), percent * camera.pitch));
        }
        camera.pitch = camera.pitch * remaining;
        camera.rotation = sr2_camera_lock(camera, previous);
        previous = camera.rotation;
        if sr2_abs(camera.roll) > 0.00001 {
            camera.rotation = sr2_qmul(camera.rotation,
                sr2_qaxis(Sr2Vec3(1.0, 0.0, 0.0), percent * camera.roll));
        }
        camera.roll = camera.roll * remaining;
        camera.rotation = sr2_camera_lock(camera, previous);
        if sr2_abs(camera.yaw) > 0.00001 {
            camera.rotation = sr2_qmul(camera.rotation,
                sr2_qaxis(Sr2Vec3(0.0, 1.0, 0.0), percent * camera.yaw));
        }
        camera.yaw = camera.yaw * remaining;
        if sr2_abs(camera.abs_yaw) > 0.00001 {
            camera.rotation = sr2_qmul(camera.rotation, sr2_qaxis(
                sr2_qrotate(sr2_qinverse(camera.rotation), Sr2Vec3(0.0, 1.0, 0.0)),
                percent * camera.abs_yaw));
        }
        camera.abs_yaw = camera.abs_yaw * remaining;
        camera.rotation = sr2_qnormalize(camera.rotation);
        camera.center = sr2_camera_moved(camera, camera.center, percent);
        camera.cam_motion = sr2_vscale(camera.cam_motion, remaining);
        camera.world_motion = sr2_vscale(camera.world_motion, remaining);
        camera.abs_motion = sr2_vscale(camera.abs_motion, remaining);
        if sr2_abs(camera.zoom - 1.0) > 0.00001 {
            if camera.linear_zoom {
                let destination: F64 = camera.zoom * camera.radius;
                camera.radius = camera.radius + percent * (destination - camera.radius);
                camera.zoom = destination / camera.radius;
            }
            else {
                let change: F64 = sr2_pow(camera.zoom, percent);
                camera.zoom = camera.zoom / change;
                camera.radius = camera.radius * change;
                if sr2_vzero(camera.zoom_line) && !sr2_vzero(camera.zoom_point) {
                    camera.center = sr2_vadd(camera.zoom_point,
                        sr2_vscale(sr2_vsub(camera.center, camera.zoom_point), change));
                }
            }
            if camera.radius > camera.max_distance { camera.radius = camera.max_distance; }
            if camera.radius < camera.zoom_min_distance { camera.radius = camera.zoom_min_distance; }
        }
        else { camera.zoom = 1.0; }
        sr2_camera_write(data, camera);
    }

    export unsafe fn sr2_camera_animate(data: Ptr<Sr2Camera>, seconds: F64) -> Unit {
        if seconds <= 0.0 { return; }
        sr2_camera_animate_percent(data, 1.0 - sr2_pow(1.0 - 0.9999, seconds));
    }

    export unsafe fn sr2_camera_snap_translation(data: Ptr<Sr2Camera>) -> Unit {
        let mut camera: Sr2Camera = sr2_camera_read(data);
        camera.center = sr2_camera_moved(camera, camera.center, 1.0);
        camera.cam_motion = sr2_vscale(camera.cam_motion, 0.0);
        camera.world_motion = sr2_vscale(camera.world_motion, 0.0);
        camera.abs_motion = sr2_vscale(camera.abs_motion, 0.0);
        sr2_camera_write(data, camera);
    }

    export unsafe fn sr2_camera_get_position(data: Ptr<Sr2Camera>, final: Bool) -> Sr2Vec3 {
        let camera: Sr2Camera = sr2_camera_read(data);
        let point: Sr2Vec3 = sr2_camera_position(camera);
        if final { return sr2_camera_moved(camera, point, 1.0); }
        return point;
    }

    export unsafe fn sr2_camera_get_moved(data: Ptr<Sr2Camera>, point: Sr2Vec3, percent: F64) -> Sr2Vec3 {
        return sr2_camera_moved(sr2_camera_read(data), point, percent);
    }

    export unsafe fn sr2_camera_get_direction(data: Ptr<Sr2Camera>, axis: U32) -> Sr2Vec3 {
        let camera: Sr2Camera = sr2_camera_read(data);
        if axis == 0 { return sr2_qrotate(camera.rotation, Sr2Vec3(1.0, 0.0, 0.0)); }
        if axis == 1 { return sr2_qrotate(camera.rotation, Sr2Vec3(0.0, 0.0, -1.0)); }
        return sr2_vnormalize(sr2_qrotate(camera.rotation, Sr2Vec3(0.0, 1.0, 0.0)));
    }

    export unsafe fn sr2_camera_get_yaw(data: Ptr<Sr2Camera>) -> F64 {
        let facing: Sr2Vec3 = sr2_camera_get_direction(data, 0);
        return sr2_atan2(facing.z, facing.x);
    }

    fn sr2_camera_pixel(value: F64) -> I32 {
        if !is_finite(value) || value < -2147483648.0 || value >= 2147483648.0 { return -2147483648; }
        return cast<I32>(trunc(value));
    }

    export unsafe fn sr2_camera_screen_pos(data: Ptr<Sr2Camera>, point: Sr2Vec3) -> Sr2ScreenPoint {
        let camera: Sr2Camera = sr2_camera_read(data);
        let transformed: Sr2Vec3 = sr2_qrotate(sr2_qinverse(camera.rotation),
            sr2_vsub(point, sr2_camera_position(camera)));
        let projection: Sr2Matrix = sr2_projection(camera.fov / (6.283185307179586 / 360.0),
            camera.aspect, camera.near, camera.far, false);
        let x: F64 = -transformed.z;
        let y: F64 = transformed.y;
        let z: F64 = -transformed.x;
        let w: F64 = projection.values[10] * z;
        return Sr2ScreenPoint(sr2_camera_pixel(camera.width * ((projection.values[0] * x) / -w + 1.0) * 0.5),
            sr2_camera_pixel(camera.height * ((projection.values[5] * y) / -w + 1.0) * 0.5));
    }

    export unsafe fn sr2_camera_screen_angle(data: Ptr<Sr2Camera>, point: Sr2Vec3) -> F64 {
        let camera: Sr2Camera = sr2_camera_read(data);
        let inverse: Sr2Quaternion = sr2_qinverse(camera.rotation);
        let center: Sr2Vec3 = sr2_qrotate(inverse, camera.center);
        let position: Sr2Vec3 = sr2_qrotate(inverse, point);
        return sr2_atan2(position.y - center.y, center.x - position.x) / 3.141592653589793;
    }

    export unsafe fn sr2_camera_screen_ray(data: Ptr<Sr2Camera>, x: F64, y: F64) -> Sr2Ray {
        let camera: Sr2Camera = sr2_camera_read(data);
        let tangent: F64 = sr2_tan(camera.fov / 2.0);
        let direction: Sr2Vec3 = sr2_qrotate(camera.rotation, sr2_vnormalize(Sr2Vec3(
            1.0, tangent * 2.0 * (0.5 - y), -tangent * 2.0 * (0.5 - x) * camera.aspect)));
        let position: Sr2Vec3 = sr2_camera_position(camera);
        return Sr2Ray(sr2_vadd(sr2_vscale(direction, camera.near), position),
            sr2_vadd(sr2_vscale(direction, camera.far), position));
    }

    export unsafe fn sr2_camera_matrix(data: Ptr<Sr2Camera>, vulkan: Bool) -> Sr2Matrix {
        let camera: Sr2Camera = sr2_camera_read(data);
        let position: Sr2Vec3 = sr2_camera_position(camera);
        let forward: Sr2Vec3 = sr2_vnormalize(sr2_qrotate(camera.rotation, Sr2Vec3(1.0, 0.0, 0.0)));
        let reference_up: Sr2Vec3 = sr2_vnormalize(sr2_qrotate(camera.rotation, Sr2Vec3(0.0, 1.0, 0.0)));
        let right: Sr2Vec3 = sr2_vnormalize(sr2_vcross(forward, reference_up));
        let up: Sr2Vec3 = sr2_vcross(right, forward);
        let mut view: Sr2Matrix = zero<Sr2Matrix>();
        view.values[0] = right.x;
        view.values[4] = right.y;
        view.values[8] = right.z;
        view.values[1] = up.x;
        view.values[5] = up.y;
        view.values[9] = up.z;
        view.values[2] = -forward.x;
        view.values[6] = -forward.y;
        view.values[10] = -forward.z;
        view.values[12] = -sr2_vdot(right, position);
        view.values[13] = -sr2_vdot(up, position);
        view.values[14] = sr2_vdot(forward, position);
        view.values[15] = 1.0;
        let projection: Sr2Matrix = sr2_projection(camera.fov / (6.283185307179586 / 360.0),
            camera.aspect, camera.near, camera.far, vulkan);
        let mut result: Sr2Matrix = zero<Sr2Matrix>();
        for column in 0..USize(4) {
            for row in 0..USize(4) {
                result.values[column * 4 + row] =
                    projection.values[row] * view.values[column * 4]
                    + projection.values[4 + row] * view.values[column * 4 + 1]
                    + projection.values[8 + row] * view.values[column * 4 + 2]
                    + projection.values[12 + row] * view.values[column * 4 + 3];
            }
        }
        return result;
    }
}
