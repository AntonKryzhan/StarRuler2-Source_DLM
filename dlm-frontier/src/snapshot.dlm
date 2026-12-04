module snapshot

import simulation
import std.native_binary

native {
    record RestoredGalaxy repr(C) {
        valid: Bool;
        world: Galaxy;
    }

    fn snapshot_size() -> USize {
        return 40 + star_count() * 16 + flight_count() * 32;
    }

    fn snapshot_hash(bytes: Slice<U8>) -> U32 {
        let mut hash: U32 = 2166136261;
        for i in 0..len(&bytes) {
            hash = wrapping_mul(hash ^ cast<U32>(bytes[i]), U32(16777619));
        }
        return hash;
    }

    fn snapshot_write(world: &Galaxy) -> Buffer<U8> {
        let mut data: Buffer<U8> = buffer<U8>(snapshot_size());
        write_le<U32>(&mut data, 0, world.seed);
        write_le<U64>(&mut data, 4, world.tick);
        write_le<U32>(&mut data, 12, world.winner);
        write_le<U32>(&mut data, 16, world.hold);
        write_le<U32>(&mut data, 20, world.flash_ticks);
        write_le<F64>(&mut data, 24, world.flash_x);
        write_le<F64>(&mut data, 32, world.flash_y);
        for i in 0..star_count() {
            let at: USize = 40 + i * 16;
            let star: Star = world.stars[i];
            write_le<U32>(&mut data, at, star.owner);
            write_le<U32>(&mut data, at + 4, star.ships);
            write_le<U32>(&mut data, at + 8, star.stock);
            write_le<U32>(&mut data, at + 12, star.level);
        }
        for i in 0..flight_count() {
            let at: USize = 40 + star_count() * 16 + i * 32;
            let flight: Flight = world.flights[i];
            write_le<U32>(&mut data, at, cast<U32>(flight.source));
            write_le<U32>(&mut data, at + 4, cast<U32>(flight.target));
            write_le<U32>(&mut data, at + 8, flight.owner);
            write_le<U32>(&mut data, at + 12, flight.ships);
            write_le<F64>(&mut data, at + 16, flight.progress);
            write_le<F64>(&mut data, at + 24, flight.speed);
        }
        let hash: U32 = snapshot_hash(slice(&data, 0, len(&data)));
        let mut check: Array<U8,4> = zero<Array<U8,4>>();
        write_le<U32>(&mut check, 0, hash);
        let mut envelope: Buffer<U8> = wire_new(1);
        wire_set(&mut envelope, 1, slice(&data, 0, len(&data)));
        wire_set(&mut envelope, 2, slice(&check, 0, 4));
        return move envelope;
    }

    fn invalid_snapshot() -> RestoredGalaxy {
        let empty: Galaxy = new_galaxy(1);
        return RestoredGalaxy(false, move empty);
    }

    fn snapshot_read(envelope: &Buffer<U8>) -> RestoredGalaxy {
        if !wire_valid(envelope) { return invalid_snapshot(); }
        if read_le<U16>(envelope, 4) != 1 { return invalid_snapshot(); }
        let data: Slice<U8> = wire_field(envelope, 1);
        let check: Slice<U8> = wire_field(envelope, 2);
        if len(&data) != snapshot_size() || len(&check) != 4 { return invalid_snapshot(); }
        if snapshot_hash(slice(&data, 0, len(&data))) != read_le<U32>(&check, 0) {
            return invalid_snapshot();
        }
        let mut world: Galaxy = new_galaxy(read_le<U32>(&data, 0));
        world.tick = read_le<U64>(&data, 4);
        world.winner = read_le<U32>(&data, 12);
        world.hold = read_le<U32>(&data, 16);
        world.flash_ticks = read_le<U32>(&data, 20);
        world.flash_x = read_le<F64>(&data, 24);
        world.flash_y = read_le<F64>(&data, 32);
        if world.winner > 2 || world.hold > 300 || world.flash_ticks > 32
            || !is_finite(world.flash_x) || !is_finite(world.flash_y)
            || world.flash_x < -2.0 || world.flash_x > 2.0
            || world.flash_y < -2.0 || world.flash_y > 2.0 {
            return invalid_snapshot();
        }
        for i in 0..star_count() {
            let at: USize = 40 + i * 16;
            let mut star: Star = world.stars[i];
            star.owner = read_le<U32>(&data, at);
            star.ships = read_le<U32>(&data, at + 4);
            star.stock = read_le<U32>(&data, at + 8);
            star.level = read_le<U32>(&data, at + 12);
            if star.owner > 2 || star.ships > 600 || star.stock > 240 || star.level > 4 {
                return invalid_snapshot();
            }
            world.stars[i] = star;
        }
        for i in 0..flight_count() {
            let at: USize = 40 + star_count() * 16 + i * 32;
            let ship: Flight = Flight(
                cast<USize>(read_le<U32>(&data, at)),
                cast<USize>(read_le<U32>(&data, at + 4)),
                read_le<U32>(&data, at + 8),
                read_le<U32>(&data, at + 12),
                read_le<F64>(&data, at + 16),
                read_le<F64>(&data, at + 24)
            );
            if ship.ships == 0 { continue; }
            if ship.owner == 0 || ship.owner > 2 || ship.ships > 400
                || !lane_exists(ship.source, ship.target)
                || !is_finite(ship.progress) || !is_finite(ship.speed)
                || ship.progress < 0.0 || ship.progress > 1.0
                || ship.speed < 0.0 || ship.speed > 0.7 {
                return invalid_snapshot();
            }
            world.flights[i] = ship;
        }
        return RestoredGalaxy(true, move world);
    }
}
