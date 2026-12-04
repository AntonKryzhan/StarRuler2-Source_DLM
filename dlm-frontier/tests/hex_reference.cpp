#include <cstdio>
#include "hex_grid.h"

int main() {
    const vec2u size(7, 5);
    for (unsigned index = 0; index < size.x * size.y; ++index) {
        for (unsigned direction = 0; direction < 6; ++direction) {
            vec2u cell(index % size.x, index / size.x);
            const bool inside = HexGrid<int>::advancePosition(
                cell, size, static_cast<HexGridAdjacency>(direction));
            std::printf("%u\n", inside ? cell.y * size.x + cell.x : size.x * size.y);
        }
    }
}
