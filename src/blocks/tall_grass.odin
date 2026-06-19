package blocks

import blk "block"

@(init, private)
tall_grass :: proc "contextless" () {
    b := &blk._blocks[.Tall_Grass]
    b.type = .Tall_Grass
    b.mesh = .Sprite
    b.texture = blk.Texture_Mapping_Single{.Tall_Grass}
    b.flags = {.Transparent}
}
