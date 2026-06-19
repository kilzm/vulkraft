package blocks

import blk "block"

@(init, private)
log :: proc "contextless" () {
    b := &blk._blocks[.Log]
    b.type = .Log
    b.texture = blk.Texture_Mapping_Log{top_bottom = .Log_Inside, side = .Log_Side}
}
