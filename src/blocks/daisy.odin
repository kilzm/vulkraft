package blocks

import blk "block"

@(init, private)
daisy :: proc "contextless" () {
    b := &blk._blocks[.Daisy]
    b.type = .Daisy
    b.mesh = .Sprite
    b.texture = blk.Texture_Mapping_Single{.Daisy}
    b.flags = {.Transparent}
}
