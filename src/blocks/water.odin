package blocks

import blk "block"

@(init, private)
water :: proc "contextless" () {
    b := &blk._blocks[.Water]
    b.type = .Water
    b.texture = blk.Texture_Mapping_Single{.Water}
    b.flags = {.Not_Solid, .Liquid}
}
