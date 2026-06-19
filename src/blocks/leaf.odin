package blocks

import blk "block"

@(init, private)
leaf :: proc "contextless" () {
	b := &blk._blocks[.Leaf]
	b.type = .Leaf
	b.texture = blk.Texture_Mapping_Single{.Leaf}
	b.flags = {.Transparent}
}
