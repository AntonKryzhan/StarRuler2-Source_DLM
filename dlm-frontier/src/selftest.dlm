module selftest

import simulation
import snapshot

native {
    fn same_bytes(left: &Buffer<U8>, right: &Buffer<U8>) -> Bool {
        if len(left) != len(right) { return false; }
        for i in 0..len(left) {
            if left[i] != right[i] { return false; }
        }
        return true;
    }

    fn test_grid() -> Unit {
        let expected: Array<USize,6> = array<Array<USize,6>>(17, 25, 19, 12, 11, 10);
        for direction in 0..6 { assert(lane_neighbor(18, direction) == expected[direction]); }
        assert(lane_neighbor(0, 0) == 35);
        assert(lane_neighbor(0, 4) == 35);
        assert(lane_neighbor(34, 2) == 35);
        assert(lane_neighbor(35, 2) == 35);
        for i in 0..star_count() {
            for direction in 0..6 {
                let j: USize = lane_neighbor(i, direction);
                if j == star_count() { continue; }
                assert(j != i);
                assert(lane_neighbor(j, (direction + 3) % 6) == i);
            }
        }
    }

    fn test_flight_and_restore() -> Unit {
        let mut world: Galaxy = new_galaxy(317);
        let destination: USize = lane_neighbor(7, 2);
        assert(!launch(&mut world, 2, 7, destination));
        assert(!launch(&mut world, 1, 7, 34));
        assert(launch(&mut world, 1, 7, destination));
        tick_world(&mut world);
        assert(world.flights[0].progress > 0.0);
        assert(world.flights[0].speed > 0.0);
        let mut saved: Buffer<U8> = snapshot_write(&world);
        let mut restored: RestoredGalaxy = snapshot_read(&saved);
        assert(restored.valid);
        let cloned: Buffer<U8> = snapshot_write(&restored.world);
        assert(same_bytes(&saved, &cloned));

        for i in 0..55 {
            tick_world(&mut world);
            tick_world(&mut restored.world);
        }
        assert(world.stars[destination].owner == 1);
        assert(world.flights[0].ships == 0);
        assert(world.tick == restored.world.tick);
        for i in 0..450 {
            tick_world(&mut world);
            tick_world(&mut restored.world);
        }
        let expected: Buffer<U8> = snapshot_write(&world);
        let actual: Buffer<U8> = snapshot_write(&restored.world);
        assert(same_bytes(&expected, &actual));
        saved[25] = saved[25] ^ U8(1);
        let corrupt: RestoredGalaxy = snapshot_read(&saved);
        assert(!corrupt.valid);
        resize(&mut saved, 4);
        let truncated: RestoredGalaxy = snapshot_read(&saved);
        assert(!truncated.valid);
    }

    fn test_victory() -> Unit {
        let mut world: Galaxy = new_galaxy(9);
        for i in 0..28 {
            let mut star: Star = world.stars[i];
            star.owner = 1;
            world.stars[i] = star;
        }
        let mut rival: Star = world.stars[30];
        rival.owner = 2;
        world.stars[30] = rival;
        for i in 0..299 { tick_world(&mut world); }
        assert(world.winner == 0);
        assert(world.hold == 299);
        tick_world(&mut world);
        assert(world.winner == 1);
        assert(world.tick == 300);
        tick_world(&mut world);
        assert(world.tick == 300);
    }

    fn test_campaign() -> Unit {
        let mut world: Galaxy = new_galaxy(882077);
        for i in 0..6000 {
            if i % 37 == 0 { choose_orders(&mut world, 1, 1); }
            tick_world(&mut world);
            if world.winner != 0 { break; }
        }
        assert(world.winner == 1);
        assert(holdings(&world, 1) >= 24);
        assert(world.tick > 300);
        print("Frontier: complete campaign reached victory");
    }

    fn main() -> Unit {
        test_grid();
        test_flight_and_restore();
        test_victory();
        test_campaign();
        print("Frontier: grid, flight, local AI, save replay and victory OK");
    }
}
