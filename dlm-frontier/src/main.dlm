module frontier

import simulation
import snapshot
import view

native {
    trust "frontier.platform";

    record InputEvent repr(C) {
        kind: U32;
        amount: I32;
        x: F32;
        y: F32;
    }

    record RenderFrame repr(C) {
        time: F32;
        delta: F32;
        zoom: F32;
        focus_x: F32;
        focus_y: F32;
        flash_x: F32;
        flash_y: F32;
        flash_period: F32;
        seed: F32;
        reset: U32;
        inspection: U32;
    }

    extern "C" fn frontier_boot() -> I32 from "frontier.platform";
    extern "C" fn frontier_shutdown() -> Unit from "frontier.platform";
    extern "C" fn frontier_poll() -> InputEvent from "frontier.platform";
    extern "C" fn frontier_clock() -> U64 from "frontier.platform";
    extern "C" fn frontier_aspect() -> F64 from "frontier.platform";
    extern "C" fn frontier_smoke_frames() -> U32 from "frontier.platform";
    extern "C" fn frontier_caption(owned: U32, rival: U32, ships: U32, stock: U32, level: U32, state: U32, selection: U32) -> Unit from "frontier.platform";
    extern "C" fn frontier_system_caption(selection: U32, total: U32, focused: U32, material: U32) -> Unit from "frontier.platform";
    extern "C" fn frontier_present(items: Ptr<Draw>, count: USize, frame: RenderFrame) -> I32 from "frontier.platform";
    extern "C" fn frontier_save(bytes: Ptr<U8>, count: USize) -> I32 from "frontier.platform";
    extern "C" fn frontier_load(bytes: Ptr<U8>, capacity: USize) -> USize from "frontier.platform";

    unsafe fn save_slot(world: &Galaxy) -> Unit {
        let mut bytes: Buffer<U8> = snapshot_write(world);
        let count: USize = len(&bytes);
        if frontier_save(as_raw(borrowed_ptr(&mut bytes[0])), count) == 1 {
            print("Frontier: saved");
        } else {
            print("Frontier: save failed");
        }
    }

    unsafe fn read_slot() -> RestoredGalaxy {
        let mut bytes: Buffer<U8> = buffer<U8>(16384);
        let count: USize = frontier_load(as_raw(borrowed_ptr(&mut bytes[0])), 16384);
        if count == 0 || count > 16384 { return invalid_snapshot(); }
        resize(&mut bytes, count);
        return snapshot_read(&bytes);
    }

    unsafe fn update_caption(world: &Galaxy, selected: USize, paused: Bool) -> Unit {
        let mut state: U32 = world.winner;
        if state == 0 && paused { state = 3; }
        let player: U32 = holdings(world, 1);
        let rival: U32 = holdings(world, 2);
        if selected < star_count() {
            let star: Star = world.stars[selected];
            frontier_caption(player, rival, star.ships, star.stock, star.level, state, cast<U32>(selected + 1));
        } else {
            frontier_caption(player, rival, 0, 0, 0, state, 0);
        }
    }

    unsafe fn run_frontier() -> Unit {
        if frontier_boot() != 1 {
            frontier_shutdown();
            assert(false);
            return;
        }

        let mut world: Galaxy = new_galaxy(882077);
        let mut selected: USize = 7;
        let mut draws: Buffer<Draw> = buffer<Draw>(0);
        let mut camera: Camera = Camera(0.0, 0.0, 1.0);
        let mut map_camera: Camera = camera;
        let mut system_camera: Camera = camera;
        let mut inspecting: Bool = false;
        let mut focused: USize = no_planet();
        let mut orbit_time: F64 = 0.0;
        let mut previous: U64 = frontier_clock();
        let mut accumulator: U64 = 0;
        let mut animation_time: F32 = 0.0;
        let mut reset_particles: U32 = 1;
        let mut paused: Bool = false;
        let mut running: Bool = true;
        let smoke: U32 = frontier_smoke_frames();
        let mut rendered: U32 = 0;
        let mut views_rendered: U32 = 0;
        let mut failed: Bool = false;

        if smoke > 0 { launch(&mut world, 1, 7, lane_neighbor(7, 2)); }

        while running {
            let now: U64 = frontier_clock();
            let mut elapsed: U64 = 0;
            if now >= previous { elapsed = now - previous; }
            if elapsed > U64(250000000) { elapsed = U64(250000000); }
            previous = now;
            let delta: F32 = cast<F32>(elapsed) / 1000000000.0;
            animation_time = animation_time + delta;
            orbit_time = orbit_time + cast<F64>(elapsed) / 1000000000.0;
            if animation_time >= 4096.0 { animation_time = animation_time - 4096.0; }
            let aspect: F64 = frontier_aspect();

            while true {
                let input: InputEvent = frontier_poll();
                if input.kind == 0 { break; }
                if input.kind == 1 { running = false; break; }
                if input.kind == 11 || input.kind == 12 {
                    if inspecting {
                        if focused < no_planet() {
                            focused = no_planet();
                            camera = system_camera;
                        } else {
                            inspecting = false;
                            camera = map_camera;
                            reset_particles = 1;
                            accumulator = 0;
                        }
                    } else {
                        if input.kind == 12 { running = false; break; }
                        if selected < star_count() {
                            map_camera = camera;
                            camera = Camera(0.0, 0.0, 1.0);
                            inspecting = true;
                            reset_particles = 1;
                            accumulator = 0;
                        }
                    }
                    continue;
                }
                if input.kind == 2 || input.kind == 3 || input.kind == 13 {
                    let pointer: Pointer = world_pointer(&camera, cast<F64>(input.x), cast<F64>(input.y), aspect);
                    if inspecting {
                        if input.kind != 3 && focused == no_planet() {
                            let seed: U32 = system_seed(&world, selected);
                            let body: USize = select_planet(seed, orbit_time, pointer);
                            if body < no_planet() {
                                focused = body;
                                system_camera = camera;
                                camera = Camera(0.0, 0.0, 1.0);
                            }
                        }
                    } else {
                        let target: USize = select_star(&world, pointer);
                        if input.kind == 3 {
                            launch(&mut world, 1, selected, target);
                        } else {
                            selected = target;
                            if input.kind == 13 && selected < star_count() {
                                map_camera = camera;
                                camera = Camera(0.0, 0.0, 1.0);
                                inspecting = true;
                                reset_particles = 1;
                                accumulator = 0;
                            }
                        }
                    }
                }
                if input.kind == 4 {
                    let x: F64 = cast<F64>(input.x);
                    let y: F64 = cast<F64>(input.y);
                    let before: Pointer = world_pointer(&camera, x, y, aspect);
                    camera.zoom = bound_number(camera.zoom + cast<F64>(input.amount) * camera.zoom * 0.14, 0.60, 3.2);
                    let after: Pointer = world_pointer(&camera, x, y, aspect);
                    camera.x = bound_number(camera.x + before.x - after.x, -1.65, 1.65);
                    camera.y = bound_number(camera.y + before.y - after.y, -1.15, 1.15);
                }
                if input.kind == 5 { paused = !paused; accumulator = 0; }
                if input.kind == 6 && !inspecting { fortify(&mut world, selected, 1); }
                if input.kind == 7 { save_slot(&world); }
                if input.kind == 8 {
                    let mut loaded: RestoredGalaxy = read_slot();
                    if loaded.valid {
                        world = move loaded.world;
                        if inspecting { camera = map_camera; }
                        inspecting = false;
                        focused = no_planet();
                        reset_particles = 1;
                        accumulator = 0;
                        print("Frontier: loaded");
                    } else { print("Frontier: save unavailable or invalid"); }
                }
                if input.kind == 9 {
                    let seed: U32 = wrapping_add(world.seed, U32(2654435761));
                    world = new_galaxy(seed);
                    camera = Camera(0.0, 0.0, 1.0);
                    selected = 7;
                    inspecting = false;
                    focused = no_planet();
                    reset_particles = 1;
                    accumulator = 0;
                    paused = false;
                }
                if input.kind == 10 {
                    camera.x = bound_number(camera.x + cast<F64>(input.x) * 0.075 / camera.zoom, -1.65, 1.65);
                    camera.y = bound_number(camera.y + cast<F64>(input.y) * 0.075 / camera.zoom, -1.15, 1.15);
                }
            }

            if !running { break; }
            if !paused && !inspecting && world.winner == 0 {
                accumulator = accumulator + elapsed * U64(30);
                while accumulator >= U64(1000000000) {
                    tick_world(&mut world);
                    accumulator = accumulator - U64(1000000000);
                }
            }
            let mut rendering_seed: U32 = world.seed;
            let mut flash: F32 = cast<F32>(world.flash_ticks) / 32.0;
            let mut inspection: U32 = 0;
            let mut view_bit: U32 = 1;
            if inspecting {
                rendering_seed = system_seed(&world, selected);
                inspection = 1;
                view_bit = 2;
                flash = 0.0;
                let total: USize = planet_count(rendering_seed);
                if smoke >= 12 && rendered == 8 {
                    let first: OrbitalBody = system_planet(rendering_seed, 0, orbit_time);
                    let picked: USize = select_planet(rendering_seed, orbit_time, Pointer(first.x, first.y));
                    assert(picked == 0);
                    focused = picked;
                    system_camera = camera;
                    camera = Camera(0.0, 0.0, 1.0);
                }
                draw_system(&mut draws, rendering_seed, orbit_time, focused);
                let mut ordinal: U32 = 0;
                let mut material: U32 = 0;
                if focused < total {
                    let body: OrbitalBody = system_planet(rendering_seed, focused, orbit_time);
                    ordinal = cast<U32>(focused + 1);
                    material = body.material;
                    view_bit = 4;
                }
                frontier_system_caption(cast<U32>(selected + 1), cast<U32>(total), ordinal, material);
            } else {
                draw_galaxy(&mut draws, &world, selected);
                update_caption(&world, selected, paused);
            }
            let mut simulation_delta: F32 = delta;
            if simulation_delta > 0.05 { simulation_delta = 0.05; }
            let frame: RenderFrame = RenderFrame(
                animation_time, simulation_delta, cast<F32>(camera.zoom),
                cast<F32>(camera.x), cast<F32>(camera.y),
                cast<F32>(world.flash_x), cast<F32>(world.flash_y),
                flash,
                cast<F32>(rendering_seed & U32(65535)), reset_particles, inspection
            );
            let count: USize = len(&draws);
            let result: I32 = frontier_present(as_raw(borrowed_ptr(&mut draws[0])), count, frame);
            if result < 0 { failed = true; break; }
            if result > 0 {
                reset_particles = 0;
                if smoke > 0 {
                    views_rendered = views_rendered | view_bit;
                    rendered = rendered + 1;
                    if rendered >= smoke { break; }
                }
            }
        }

        frontier_shutdown();
        assert(!failed);
        if smoke > 0 {
            assert(rendered == smoke);
            if smoke >= 12 {
                assert(views_rendered == U32(7));
                print("Frontier: galaxy, system and close-up rendered");
            }
            print("Frontier: Vulkan smoke OK");
        }
    }

    fn main() -> Unit {
        unsafe { run_frontier(); }
    }
}
