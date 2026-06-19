package blocks

import blk "block"

@(init, private)
dirt :: proc "contextless" () {
    b := &blk._blocks[.Dirt]
    b.type = .Dirt
    b.texture = blk.Texture_Mapping_Single{.Dirt}
}

