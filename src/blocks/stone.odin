package blocks

import blk "block"

@(init, private)
stone :: proc "contextless" () {
    b := &blk._blocks[.Stone]
    b.type = .Stone
    b.texture = blk.Texture_Mapping_Single{.Stone}
}
