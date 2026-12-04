module view

import simulation

native {
    record Draw repr(C) {
        x: F32;
        y: F32;
        half_width: F32;
        half_height: F32;
        red: F32;
        green: F32;
        blue: F32;
        alpha: F32;
        kind: F32;
        dx: F32;
        dy: F32;
        phase: F32;
    }

    record Color repr(C) {
        red: F32;
        green: F32;
        blue: F32;
    }

    record Camera repr(C) {
        x: F64;
        y: F64;
        zoom: F64;
    }

    record Pointer repr(C) {
        x: F64;
        y: F64;
    }

    fn team_color(owner: U32) -> Color {
        if owner == 1 { return Color(0.13, 0.76, 1.0); }
        if owner == 2 { return Color(1.0, 0.32, 0.17); }
        return Color(0.56, 0.63, 0.91);
    }

    fn disc(draws: &mut Buffer<Draw>, x: F64, y: F64, radius: F64, color: Color, alpha: F32, kind: F32, phase: F32) -> Unit {
        let r: F32 = cast<F32>(radius);
        push(draws, Draw(cast<F32>(x), cast<F32>(y), r, r, color.red, color.green,
            color.blue, alpha, kind, 1.0, 0.0, phase));
    }

    fn curve_line(draws: &mut Buffer<Draw>, ax: F64, ay: F64, bx: F64, by: F64, color: Color, alpha: F32, width: F32, phase: F32) -> Unit {
        let dx: F64 = bx - ax;
        let dy: F64 = by - ay;
        let length: F64 = sqrt(dx * dx + dy * dy);
        if length <= 0.0 { return; }
        push(draws, Draw(cast<F32>((ax + bx) / 2.0), cast<F32>((ay + by) / 2.0),
            cast<F32>(length / 2.0), width, color.red, color.green, color.blue, alpha, 1.0,
            cast<F32>(dx / length), cast<F32>(dy / length), phase));
    }

    fn fleet_icon(draws: &mut Buffer<Draw>, origin: Star, target: Star, ship: Flight) -> Unit {
        let dx: F64 = target.x - origin.x;
        let dy: F64 = target.y - origin.y;
        let length: F64 = sqrt(dx * dx + dy * dy);
        let x: F64 = origin.x + dx * ship.progress;
        let y: F64 = origin.y + dy * ship.progress;
        let radius: F64 = 0.028 + cast<F64>(lesser(ship.ships, 100)) * 0.00015;
        let color: Color = team_color(ship.owner);
        let trail: F64 = ship.progress * 0.2;
        curve_line(draws, x - dx * trail, y - dy * trail, x, y,
            color, 0.44, 0.008, cast<F32>(ship.progress));
        push(draws, Draw(cast<F32>(x), cast<F32>(y), cast<F32>(radius), cast<F32>(radius * 0.69),
            color.red, color.green, color.blue, 0.95, 2.0,
            cast<F32>(dx / length), cast<F32>(dy / length), cast<F32>(ship.speed)));
    }

    fn screen_bar(draws: &mut Buffer<Draw>, x: F32, y: F32, width: F32, height: F32, color: Color, alpha: F32) -> Unit {
        if width <= 0.0 { return; }
        push(draws, Draw(x + width, y, width, height, color.red, color.green, color.blue,
            alpha, 5.0, 1.0, 0.0, 0.0));
    }

    fn draw_galaxy(draws: &mut Buffer<Draw>, world: &Galaxy, selected: USize) -> Unit {
        resize(draws, 0);
        for i in 0..star_count() {
            let from: Star = world.stars[i];
            for d in 0..6 {
                let j: USize = lane_neighbor(i, d);
                if j <= i || j == star_count() { continue; }
                let target: Star = world.stars[j];
                let mut color: Color = Color(0.32, 0.47, 0.66);
                let mut alpha: F32 = 0.32;
                let mut width: F32 = 0.004;
                if i == selected || j == selected {
                    color = Color(0.44, 0.83, 1.0);
                    alpha = 0.88;
                    width = 0.007;
                } else {
                    if from.owner != 0 && from.owner == target.owner {
                        color = team_color(from.owner);
                        alpha = 0.43;
                    }
                }
                curve_line(draws, from.x, from.y, target.x, target.y, color, alpha, width, 0.15);
            }
        }
        for i in 0..star_count() {
            let star: Star = world.stars[i];
            let tint: Color = team_color(star.owner);
            let size: F64 = 0.044 + cast<F64>(star.level) * 0.004 + cast<F64>(star.yield_rate) * 0.002;
            let surface: F32 = cast<F32>(frontier_hash(world.seed ^ cast<U32>(i)) % 1024) / 1024.0;
            disc(draws, star.x, star.y, size * 2.0, tint, 0.70, 0.0, surface);
            if star.owner != 0 {
                disc(draws, star.x, star.y, size * 1.75, tint, 0.76, 4.0,
                    cast<F32>(lesser(star.ships, 160)) / 160.0);
            }
            if i == selected {
                disc(draws, star.x, star.y, size * 2.32, Color(0.72, 0.95, 1.0), 0.90, 4.0, 1.0);
            }
        }
        for i in 0..flight_count() {
            let ship: Flight = world.flights[i];
            if ship.ships == 0 { continue; }
            fleet_icon(draws, world.stars[ship.source], world.stars[ship.target], ship);
        }
        if world.flash_ticks > 0 {
            let flash: F32 = cast<F32>(world.flash_ticks) / 32.0;
            disc(draws, world.flash_x, world.flash_y, 0.23, Color(1.0, 0.44, 0.15),
                flash, 6.0, flash);
        }
        let player: F32 = cast<F32>(holdings(world, 1)) / 35.0;
        let opponent: F32 = cast<F32>(holdings(world, 2)) / 35.0;
        screen_bar(draws, -0.91, -0.935, 0.91, 0.012, Color(0.11, 0.19, 0.29), 0.90);
        screen_bar(draws, -0.91, -0.935, 0.91 * player, 0.012, team_color(1), 0.88);
        screen_bar(draws, 0.91 - 1.82 * opponent, -0.935, 0.91 * opponent, 0.012, team_color(2), 0.88);
        if world.hold > 0 {
            let claimant: U32 = 2;
            if player >= 24.0 / 35.0 {
                screen_bar(draws, -0.46, 0.94, 0.46 * cast<F32>(world.hold) / 300.0, 0.010, team_color(1), 0.88);
            } else {
                screen_bar(draws, -0.46, 0.94, 0.46 * cast<F32>(world.hold) / 300.0, 0.010, team_color(claimant), 0.88);
            }
        }
    }

    fn visible_scale(camera: &Camera, aspect: F64) -> F64 {
        if aspect < 1.48 { return camera.zoom * aspect / 1.48; }
        return camera.zoom;
    }

    fn world_pointer(camera: &Camera, x: F64, y: F64, aspect: F64) -> Pointer {
        let scale: F64 = visible_scale(camera, aspect);
        return Pointer(camera.x + x * aspect / scale, camera.y + y / scale);
    }

    fn select_star(world: &Galaxy, pointer: Pointer) -> USize {
        let mut closest: USize = star_count();
        let mut minimum: F64 = 0.013;
        for i in 0..star_count() {
            let dx: F64 = world.stars[i].x - pointer.x;
            let dy: F64 = world.stars[i].y - pointer.y;
            let squared: F64 = dx * dx + dy * dy;
            if squared < minimum {
                minimum = squared;
                closest = i;
            }
        }
        return closest;
    }

    fn bound_number(value: F64, low: F64, high: F64) -> F64 {
        if value < low { return low; }
        if value > high { return high; }
        return value;
    }
}
