module simulation

native {
    record Star repr(C) {
        x: F64;
        y: F64;
        owner: U32;
        ships: U32;
        stock: U32;
        level: U32;
        yield_rate: U32;
    }

    record Flight repr(C) {
        source: USize;
        target: USize;
        owner: U32;
        ships: U32;
        progress: F64;
        speed: F64;
    }

    record Galaxy repr(C) {
        seed: U32;
        tick: U64;
        winner: U32;
        hold: U32;
        flash_x: F64;
        flash_y: F64;
        flash_ticks: U32;
        stars: Buffer<Star>;
        flights: Buffer<Flight>;
    }

    fn star_count() -> USize { return 35; }
    fn flight_count() -> USize { return 96; }

    fn lesser(a: U32, b: U32) -> U32 {
        if a < b { return a; }
        return b;
    }

    fn frontier_hash(value: U32) -> U32 {
        let mut x: U32 = value;
        x = wrapping_mul(x ^ (x >> 16), U32(2146121005));
        x = wrapping_mul(x ^ (x >> 15), U32(2221713035));
        return x ^ (x >> 16);
    }

    // Odd columns sit half a row lower. Direction 0..5 starts at lower left.
    fn lane_neighbor(index: USize, direction: USize) -> USize {
        if index >= star_count() || direction >= 6 { return star_count(); }
        let column: I32 = cast<I32>(index % 7);
        let row: I32 = cast<I32>(index / 7);
        let offset: I32 = column % 2;
        let mut x: I32 = column;
        let mut y: I32 = row;
        if direction == 0 { x = x - 1; y = y + offset; }
        if direction == 1 { y = y + 1; }
        if direction == 2 { x = x + 1; y = y + offset; }
        if direction == 3 { x = x + 1; y = y + offset - 1; }
        if direction == 4 { y = y - 1; }
        if direction == 5 { x = x - 1; y = y + offset - 1; }
        if x < 0 || x >= 7 || y < 0 || y >= 5 { return star_count(); }
        return cast<USize>(y * 7 + x);
    }

    fn lane_exists(source: USize, target: USize) -> Bool {
        if target >= star_count() { return false; }
        for d in 0..6 {
            if lane_neighbor(source, d) == target { return true; }
        }
        return false;
    }

    fn new_galaxy(seed: U32) -> Galaxy {
        let mut stars: Buffer<Star> = buffer<Star>(star_count());
        let flights: Buffer<Flight> = buffer<Flight>(flight_count());
        for i in 0..star_count() {
            let hash: U32 = frontier_hash(seed ^ cast<U32>(i + 1));
            let x: F64 = (cast<F64>(i % 7) - 3.0) * 0.39
                + (cast<F64>(hash & U32(255)) / 255.0 - 0.5) * 0.14;
            let y: F64 = (cast<F64>(i / 7) + cast<F64>((i % 7) % 2) * 0.5 - 2.25) * 0.34
                + (cast<F64>((hash >> 8) & U32(255)) / 255.0 - 0.5) * 0.13;
            stars[i] = Star(x, y, 0, (hash >> 16) % 5, 0, 0, 3 + hash % 5);
        }
        let mut home: Star = stars[7];
        home.owner = 1;
        home.ships = 24;
        home.stock = 18;
        home.level = 1;
        stars[7] = home;
        let mut rival: Star = stars[27];
        rival.owner = 2;
        rival.ships = 24;
        rival.stock = 18;
        rival.level = 1;
        stars[27] = rival;
        return Galaxy(seed, 0, 0, 0, 0.0, 0.0, 0, move stars, move flights);
    }

    fn launch(world: &mut Galaxy, owner: U32, source: USize, target: USize) -> Bool {
        if owner == 0 || owner > 2 || world.winner != 0 || !lane_exists(source, target) {
            return false;
        }
        let mut home: Star = world.stars[source];
        if home.owner != owner || home.ships < 5 { return false; }
        for i in 0..flight_count() {
            if world.flights[i].ships != 0 { continue; }
            let ships: U32 = home.ships * 2 / 3;
            home.ships = home.ships - ships;
            world.stars[source] = home;
            world.flights[i] = Flight(source, target, owner, ships, 0.0, 0.0);
            return true;
        }
        return false;
    }

    fn fortify(world: &mut Galaxy, index: USize, owner: U32) -> Bool {
        if index >= star_count() || world.winner != 0 { return false; }
        let mut star: Star = world.stars[index];
        if owner == 0 || star.owner != owner || star.level >= 4 { return false; }
        let cost: U32 = 12 + star.level * 9;
        if star.stock < cost { return false; }
        star.stock = star.stock - cost;
        star.level = star.level + 1;
        world.stars[index] = star;
        return true;
    }

    fn arrive(world: &mut Galaxy, ship: Flight) -> Unit {
        let mut star: Star = world.stars[ship.target];
        if star.owner == ship.owner {
            star.ships = lesser(600, star.ships + ship.ships);
        } else {
            world.flash_x = star.x;
            world.flash_y = star.y;
            world.flash_ticks = 32;
            let defense: U32 = star.ships + star.level * 2;
            if ship.ships > defense {
                star.owner = ship.owner;
                star.ships = ship.ships - defense;
                star.stock = star.stock / 2;
                star.level = star.level / 2;
            } else {
                if ship.ships >= star.ships { star.ships = 0; }
                else { star.ships = star.ships - ship.ships; }
            }
        }
        world.stars[ship.target] = star;
    }

    fn step_flights(world: &mut Galaxy) -> Unit {
        for index in 0..flight_count() {
            let mut ship: Flight = world.flights[index];
            if ship.ships == 0 { continue; }
            let origin: Star = world.stars[ship.source];
            let destination: Star = world.stars[ship.target];
            let dx: F64 = destination.x - origin.x;
            let dy: F64 = destination.y - origin.y;
            let distance: F64 = sqrt(dx * dx + dy * dy);
            let remaining: F64 = (1.0 - ship.progress) * distance;
            let braking_distance: F64 = ship.speed * ship.speed / 1.8;
            if remaining < braking_distance && ship.speed > 0.12 {
                ship.speed = ship.speed - 0.03;
            } else {
                if ship.speed < 0.66 { ship.speed = ship.speed + 0.03; }
            }
            let travel: F64 = ship.speed / 30.0;
            if travel >= remaining {
                arrive(world, ship);
                world.flights[index] = Flight(0, 0, 0, 0, 0.0, 0.0);
            } else {
                ship.progress = ship.progress + travel / distance;
                world.flights[index] = ship;
            }
        }
    }

    fn income(world: &mut Galaxy) -> Unit {
        for i in 0..star_count() {
            let mut star: Star = world.stars[i];
            if star.owner == 0 { continue; }
            star.stock = lesser(240, star.stock + star.yield_rate + star.level * 2);
            if star.stock >= 6 && star.ships < 120 + star.level * 20 {
                star.stock = star.stock - 6;
                star.ships = star.ships + 2 + star.level;
            }
            world.stars[i] = star;
        }
    }

    fn choose_orders(world: &mut Galaxy, owner: U32, reserve: U32) -> Unit {
        for i in 0..star_count() {
            let home: Star = world.stars[i];
            if home.owner != owner { continue; }
            let mut target: USize = star_count();
            let mut score: I32 = -1000;
            for d in 0..6 {
                let j: USize = lane_neighbor(i, d);
                if j == star_count() { continue; }
                let candidate: Star = world.stars[j];
                if candidate.owner == owner { continue; }
                if home.ships * 2 / 3 <= candidate.ships + candidate.level * 2 + reserve {
                    continue;
                }
                let mut value: I32 = 60 + cast<I32>(candidate.yield_rate) * 6;
                if candidate.owner != 0 { value = value + 24; }
                value = value - cast<I32>(candidate.ships);
                if value > score { score = value; target = j; }
            }
            if target == star_count() && home.ships >= reserve + 14 {
                for d in 0..6 {
                    let j: USize = lane_neighbor(i, d);
                    if j == star_count() { continue; }
                    let neighbor: Star = world.stars[j];
                    if neighbor.owner != owner || neighbor.ships * 2 >= home.ships { continue; }
                    for edge in 0..6 {
                        let k: USize = lane_neighbor(j, edge);
                        if k == star_count() || world.stars[k].owner == owner { continue; }
                        target = j;
                        break;
                    }
                    if target != star_count() { break; }
                }
            }
            if target != star_count() { launch(world, owner, i, target); }
            else { fortify(world, i, owner); }
        }
    }

    fn holdings(world: &Galaxy, owner: U32) -> U32 {
        let mut count: U32 = 0;
        for i in 0..star_count() {
            if world.stars[i].owner == owner { count = count + 1; }
        }
        return count;
    }

    fn has_fleet(world: &Galaxy, owner: U32) -> Bool {
        for i in 0..flight_count() {
            if world.flights[i].owner == owner && world.flights[i].ships != 0 { return true; }
        }
        return false;
    }

    fn tick_world(world: &mut Galaxy) -> Unit {
        if world.winner != 0 { return; }
        world.tick = wrapping_add(world.tick, U64(1));
        if world.flash_ticks > 0 { world.flash_ticks = world.flash_ticks - 1; }
        step_flights(world);
        if world.tick % U64(30) == 0 { income(world); }
        if world.tick % U64(67) == 0 { choose_orders(world, 2, 5); }
        let player: U32 = holdings(world, 1);
        let rival: U32 = holdings(world, 2);
        if rival == 0 && !has_fleet(world, 2) { world.winner = 1; return; }
        if player == 0 && !has_fleet(world, 1) { world.winner = 2; return; }
        if player >= 24 || rival >= 24 {
            world.hold = world.hold + 1;
            if world.hold >= 300 {
                if player >= 24 { world.winner = 1; }
                else { world.winner = 2; }
            }
        } else {
            world.hold = 0;
        }
    }
}
