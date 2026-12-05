// Copyright Seong Woo Lee. All Rights Reserved.

#module_parameters(DEBUG: bool, LOAD_SHADER_COMPILER: bool);


#if OS == .WINDOWS {
    #load "d3d12.jai";
}

#if LOAD_SHADER_COMPILER {
    #load "shader.jai";
}

Command_Type :: enum u8 {
    GRAPHICS;
    COMPUTE;
    TRANSFER;
}

Memory_Type :: enum u8 {
    GPU_ONLY;
    UPLOAD;
    READBACK;
}

Texture_Filter :: enum u8 {
    LINEAR;
    NEAREST;
}

Address_Mode :: enum u8 {
    REPEAT;
    MIRROR;
    EDGE;
}

Compare_Op :: enum u8 {
    ALWAYS;
    NEVER;
    EQUAL;
    NOT_EQUAL;
    LESS;
    LESS_EQUAL;
    GREATER;
    GREATER_EQUAL;
}

Sampler_Desc :: struct {
    filter:          Texture_Filter;
    address_u:       Address_Mode;
    address_v:       Address_Mode;
    address_w:       Address_Mode;
    max_anisotropy:  u32;
    compare_op:      Compare_Op;
    border_color:    [4] float;
    mip_lod_bias:    float;
    min_lod:         float;
    max_lod:         float;
}

Allocation_Kind :: enum u8 {
    BUFFER             :: 0;
    NON_RT_DS_TEXTURES :: 1;
    RT_DS_TEXTURES     :: 2;
}

Allocation_Priority :: enum u8 {
    LOW    :: 0;
    NORMAL :: 1;
    HIGH   :: 2;
}

Resource_State :: enum u16 {
    COMMON;
    VERTEX_AND_CONSTANT_BUFFER;
    INDEX_BUFFER;
    RENDER_TARGET;
    UNORDERED_ACCESS;
    DEPTH_WRITE;
    DEPTH_READ;
    NON_PIXEL_SHADER_RESOURCE;
    PIXEL_SHADER_RESOURCE;
    INDIRECT_ARGUMENT;
    COPY_DEST;
    COPY_SOURCE;
    RAYTRACING_ACCELERATION_STRUCTURE;
    GENERIC_READ;
    ALL_SHADER_RESOURCE;
    PRESENT;
}

Resource_Type :: enum u8 {
    INVALID :: 0;
    BUFFER  :: 1;
    TEXTURE :: 2;
}

Dimension :: enum u8 {
    _1D;
    _2D; 
    _2D_ARRAY;
    _3D;
    CUBE;
}

Texture_Desc :: struct {
    dimension:   Dimension;
    format:      Format;
    usage_flags: Usage_Flags;
    width:       u32;
    height:      u32;
    mip_levels:  u16;
    num_layers:  u16; // or array length
}

Format :: enum u16 {
    UNDEFINED :: 0;

    R8_UNORM;
    RG8_UNORM;
    RGBA8_UNORM;
    BGRA8_UNORM;
    RGBA8_UNORM_SRGB;
    BGRA8_UNORM_SRGB;

    R16_UNORM;
    RG16_UNORM;
    RGBA16_UNORM;

    R16F;
    RG16F;
    RGBA16F;

    R32F;
    RG32F;
    RGBA32F;

    D32F;

    BC1_UNORM;
    BC1_UNORM_SRGB;
    BC3_UNORM;
    BC3_UNORM_SRGB;
    BC4_UNORM;
    BC5_UNORM;
    BC6H_UFLOAT;
    BC7_UNORM;
    BC7_UNORM_SRGB;
}

Usage_Flags :: enum_flags u16 {
    SAMPLED                  :: 0x1;
    STORAGE                  :: 0x2;
    COLOR_ATTACHMENT         :: 0x4;
    DEPTH_STENCIL_ATTACHMENT :: 0x8;
}

Texture_View_Type :: enum u8 {
    SAMPLED;
    STORAGE;
}

Clear_Op :: struct {
    clear_depth_stencil: bool;

    color: [4] float;

    #overlay (color[0]) depth:   float;
    #overlay (color[1]) stencil: u8;
}

Pipeline_Type :: enum u8 {
    GRAPHICS :: 0;
    COMPUTE  :: 1;
}

Fill_Mode :: enum u8 {
    SOLID;
    WIREFRAME;
}

Cull_Mode :: enum u8 {
    NONE;
    CW;
    CCW;
}

Blend_State :: struct {
    enabled: bool;

    color_src: Blend_Factor;
    color_dst: Blend_Factor;
    color_op:  Blend_Op;

    alpha_src: Blend_Factor;
    alpha_dst: Blend_Factor;
    alpha_op:  Blend_Op;
}

Blend_Factor :: enum u16 {
    ZERO;
    ONE;

    SRC_COLOR;
    ONE_MINUS_SRC_COLOR;
    DST_COLOR;
    ONE_MINUS_DST_COLOR;

    SRC_ALPHA;
    ONE_MINUS_SRC_ALPHA;
    DST_ALPHA;
    ONE_MINUS_DST_ALPHA;
}

Blend_Op :: enum u16 {
    ADD;
    SUB;
    REV_SUB;
    MIN;
    MAX;
}

Attachment_Template :: struct {
    format: Format;
    blend:  Blend_State;
}

Load_Op :: enum u8 {
    LOAD;
    CLEAR;
    DISCARD;
}

Store_Op :: enum u8 {
    STORE;
    DISCARD;
}

Viewport :: struct {
    x, y, width, height, min_depth, max_depth: float;
}

Scissor :: struct {
    x, y, width, height: s32;
}

Copy_Box :: struct {
    x, y, z, width, height, depth: u32;
}

Wait_Result :: enum u8 {
    ERROR   :: 0;
    SUCCESS :: 1;
    TIMEOUT :: 2;
}

Attachment :: struct {
    view:     Render_View;
    load_op:  Load_Op;
    store_op: Store_Op;
    union {
        color: [4] float;
        depth: float;
    }
}

is_block_compressed :: (format: Format) -> bool {
    if format == {
        case .BC1_UNORM;       #through;
        case .BC1_UNORM_SRGB;  #through;    
        case .BC3_UNORM;       #through;    
        case .BC3_UNORM_SRGB;  #through;    
        case .BC4_UNORM;       #through;    
        case .BC5_UNORM;       #through;    
        case .BC6H_UFLOAT;     #through;    
        case .BC7_UNORM;       #through;    
        case .BC7_UNORM_SRGB;
            return true;
        case; 
            return false;
    }
}

#scope_file

#import "Basic";
#import "Bit_Operations";
