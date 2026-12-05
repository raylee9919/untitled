// Copyright Seong Woo Lee. All Rights Reserved.

#module_parameters(DEBUG: bool, LOAD_SHADER_COMPILER: bool);

#scope_module

SWAPCHAIN_LENGTH :: 3;
FRAMES_IN_FLIGHT :: 2;

// @Temporary
RES_X :: 1920;
RES_Y :: 1080;

start_gfx :: (window: *void) {
    gfx_state = New(Gfx_State);
    using gfx_state;

    #if LOAD_SHADER_COMPILER {
        init_shader_compiler(*compiler);
    }

    init_device(*device, null, 0, temp); // @Temporary: proper allocator and pipeline cache

    success: bool;
    success, swapchain_textures = init_swapchain(*device, *swapchain, window, RES_X, RES_Y, SWAPCHAIN_LENGTH);

    for 0..SWAPCHAIN_LENGTH-1 {
        init_render_view(*device, *swapchain_textures[it], *swapchain_render_views[it]);
    }

    init_semaphore(*device, *frame_semaphore);

    init_allocator(*device, *buffer_allocator,  .GPU_ONLY, .BUFFER,             .NORMAL, false);
    init_allocator(*device, *texture_allocator, .GPU_ONLY, .NON_RT_DS_TEXTURES, .NORMAL, false);

    for 0..FRAMES_IN_FLIGHT-1 {
        init_command_encoder(*device, *graphics_encoders[it], .GRAPHICS);
        init_command_encoder(*device, *compute_encoders[it], .COMPUTE);
    }

    init(*mailbox);
}

shutdown_gfx :: () {

}

draw_frame :: () {
    using gfx_state;

    if frame_counter > FRAMES_IN_FLIGHT {
        wait_for(frame_semaphore, frame_counter - FRAMES_IN_FLIGHT);
    }

    surface_texture := *swapchain_textures[swapchain.current_backbuffer];
    render_view := swapchain_render_views[swapchain.current_backbuffer];
    encoder := *graphics_encoders[frame_counter % FRAMES_IN_FLIGHT];

    begin(encoder);

    attachments: [1] Attachment = .[
        .{
            view     = render_view,
            load_op  = .CLEAR,
            store_op = .STORE,
            color    = .[0, 0, 0, 0] 
        }
    ];

    resource_barrier(encoder, surface_texture, .RENDER_TARGET);

    begin_render_pass(encoder, attachments);

    set_scissor(encoder, .{0, 0, RES_X, RES_Y});
    set_viewport(encoder, .{0, 0, RES_X, RES_Y, 0, 1});

    end_render_pass(encoder);

    resource_barrier(encoder, surface_texture, .PRESENT);

    end(encoder);

    submit(encoder);

    present(*swapchain, 1);

    signal(*device, .GRAPHICS, frame_semaphore, frame_counter);

    frame_counter += 1;
}


Gfx_State :: struct {
    device: Device;

    swapchain: Swapchain;
    swapchain_textures: [SWAPCHAIN_LENGTH] Texture;
    swapchain_render_views: [SWAPCHAIN_LENGTH] Render_View;

    frame_semaphore: Semaphore;
    frame_counter: u64 = 1;

    buffer\_allocator: Memory_Allocator;
    texture_allocator: Memory_Allocator;

    graphics_encoders: [FRAMES_IN_FLIGHT] Command_Encoder;
    compute\_encoders: [FRAMES_IN_FLIGHT] Command_Encoder;

    #if LOAD_SHADER_COMPILER {
        compiler: Shader_Compiler;
    }

    mailbox: Mail_Box;
}

gfx_state: *Gfx_State;

#import "RHI"(DEBUG = DEBUG, LOAD_SHADER_COMPILER = LOAD_SHADER_COMPILER);
#import "Basic";
#load "thread.jai";
