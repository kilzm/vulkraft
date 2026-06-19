package blocks

import blk "block"

@(init, private)
grass :: proc "contextless" () {
    b := &blk._blocks[.Grass]
    b.type = .Grass
    b.texture = blk.Texture_Mapping_Grass{.Grass, .Grass_Side, .Dirt}
}
