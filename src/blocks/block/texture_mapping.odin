package block

import geo "../../geometry"

Texture_Mapping :: union {
    Texture_Mapping_None,
	Texture_Mapping_Single,
	Texture_Mapping_Log,
	Texture_Mapping_Grass,
    Texture_Mapping_Sprite,
}

Texture_Mapping_None :: struct {}

Texture_Mapping_Single :: struct {
	all: Texture_Type,
}

Texture_Mapping_Grass :: struct {
	top, side, bottom: Texture_Type,
}

Texture_Mapping_Log :: struct {
	top_bottom, side: Texture_Type,
}

Texture_Mapping_Sprite :: struct {
    all: Texture_Type,
}


texture_mapping_get_type :: proc(mapping: Texture_Mapping, face: geo.Direction) ->(t: Texture_Type) {
    #partial switch m in mapping {
    case Texture_Mapping_Single:
        t = m.all
    case Texture_Mapping_Sprite:
        t = m.all
    case Texture_Mapping_Grass:
        #partial switch face {
        case .U:
            t = m.top
        case .D:
            t = m.bottom
        case:
            t = m.side
        }
    case Texture_Mapping_Log:
        #partial switch face {
        case .U, .D:
            t = m.top_bottom
        case:
            t = m.side
        }
    }
    return
}
