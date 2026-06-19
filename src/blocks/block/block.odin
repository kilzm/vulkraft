package block

Block_Flag :: enum u8 {
	Transparent,
	Not_Solid,
	Liquid,
}

Block_Flags :: bit_set[Block_Flag;u16]

Mesh_Type :: enum u8 {
    Block,
    Sprite,
}

Block :: struct {
	type:    Type,
	texture: Texture_Mapping,
	mesh:    Mesh_Type,
	flags:   Block_Flags,
}

Type :: enum u8 {
	Air,
    Stone,
	Dirt,
	Grass,
    Log,
    Leaf,
	Sand,
	Tall_Grass,
    Daisy,
    Water,
}


_blocks: [Type]Block

block_get :: #force_inline proc(type: Type) -> (block: ^Block) {
	block = &_blocks[type]
	return
}
