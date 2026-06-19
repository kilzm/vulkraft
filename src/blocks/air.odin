package blocks

import blk "block"

@(init, private)
air :: proc "contextless" () {
    b := &blk._blocks[.Air]
    b.type = .Air
    b.texture = blk.Texture_Mapping_None{}
    b.flags = {.Transparent, .Not_Solid}
}
