package blocks

import blk "block"

@(init, private)
sand :: proc "contextless" () {
    b := &blk._blocks[.Sand]
    b.type = .Sand
    b.texture = blk.Texture_Mapping_Single{.Sand}
}
