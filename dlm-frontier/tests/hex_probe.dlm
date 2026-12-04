module hex_probe

import simulation

native {
    fn main() -> Unit {
        for index in 0..star_count() {
            for direction in 0..6 { print(lane_neighbor(index, direction)); }
        }
    }
}
