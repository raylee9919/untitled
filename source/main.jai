// Copyright Seong Woo Lee. All Rights Reserved.

PIPELINE_CACHE_FILE :: "cache/pso.bin";

WIN_X :: 1920;
WIN_Y :: 1080;

RES_X :: 1920;
RES_Y :: 1080;

SWAPCHAIN_LENGTH :: 3;
FRAMES_IN_FLIGHT :: 2;

frame_counter: u64 = 1;

should_quit := false;


main :: () {
    locate_data_folder();

    window := create_window(WIN_X, WIN_Y, "untitled");

    #if DEVELOPMENT {
        compiler: Shader_Compiler;
        init_shader_compiler(*compiler);

        source := #string SHADER

        struct PS_Input {
            float4 sv_position : SV_POSITION;
            float4 color: VERTEX_COLOR;
        };

        PS_Input main_vs(uint vertex_id : SV_VertexID) {
            PS_Input result;
            float2 xy;
            float4 c;
            if (vertex_id == 0) {
                xy = float2(-1.0, -1.0);
                c = float4(1.0, 0.0, 0.0, 1.0);
            } else if (vertex_id == 1) {
                xy = float2(1.0, -1.0);
                c = float4(0.0, 1.0, 0.0, 1.0);
            } else {
                xy = float2(0.0, 1.0);
                c = float4(0.0, 0.0, 1.0, 1.0);
            }
            result.sv_position = float4(xy, 0.0, 1.0);
            result.color = c;
            return result;
        }

        float4 main_ps(PS_Input input) : SV_TARGET {
            return input.color;
        }

        SHADER;

        include_paths: [1] string = .[ "asset/shader/" ];

        ok: bool;
        vs, ps: Shader_Module;

        ok, vs = compile(compiler, .VS, source, "main_vs", debug=false, optimize=true, include_paths, log_name="myshader", temp);
        ok, ps = compile(compiler, .PS, source, "main_ps", debug=false, optimize=true, include_paths, log_name="myshader", temp);
    }

    device: Device;
    pipeline_cache := read_entire_file(PIPELINE_CACHE_FILE, log_errors=false);
    init_device(*device, pipeline_cache.data, pipeline_cache.count, temp); // @Temporary

    swapchain: Swapchain;
    success, swapchain_textures := init_swapchain(*device, *swapchain, window, RES_X, RES_Y, SWAPCHAIN_LENGTH);

    render_views: [SWAPCHAIN_LENGTH] Render_View;
    for 0..SWAPCHAIN_LENGTH-1 {
        init_render_view(*device, *swapchain_textures[it], *render_views[it]);
    }

    sem: Semaphore;
    init_semaphore(*device, *sem);

    ma: Memory_Allocator;
    init_allocator(*device, *ma, .GPU_ONLY, .BUFFER, .NORMAL, false);

    texture_allocator: Memory_Allocator;
    init_allocator(*device, *texture_allocator, .GPU_ONLY, .NON_RT_DS_TEXTURES, .NORMAL, false);

    encoders: [FRAMES_IN_FLIGHT] Command_Encoder;
    for 0..FRAMES_IN_FLIGHT-1 {
        init_command_encoder(*device, *encoders[it], .GRAPHICS);
    }

    buf: Buffer;
    init_buffer(*device, *buf, *ma, .GPU_ONLY, 1024*1024, false);

    buf_view: Buffer_View;
    init_buffer_view(*device, *buf, *buf_view, 0, 1024*1024, true);

    tex: Texture;
    init_texture(*device, *texture_allocator, false, *tex, .{
        dimension   = ._2D,
        format      = .RGBA8_UNORM,
        usage_flags = .SAMPLED,
        width       = 1024,
        height      = 1024,
        mip_levels  = 1, 
        num_layers  = 1,
    }, null, "Texture Name Here");

    tex_view: Texture_View;
    init_texture_view(*device, *tex, *tex_view, .SAMPLED);

    pipeline: Pipeline;
    init_pipeline(device, *pipeline, .{
        type = .GRAPHICS,
        graphics = .{
            depth_enabled = false,
            depth_compare = .NEVER,
            depth_format  = .UNDEFINED,
            stencil_enabled = false,

            num_color_attachments = 1,
            color_attachments[0] = .{ 
                format = .RGBA8_UNORM, 
                blend = .{
                    enabled = false
                } 
            },

            fill_mode = .SOLID,
            cull_mode = .NONE,
            enable_depth_clip = false,
            conservative_raster = false,

            vs = vs,
            ps = ps,
        }
    }, "Hello, Sailor!");


    // @Temporary
    write_entire_file(PIPELINE_CACHE_FILE, serialize_pipeline_library(device, temp));


    while !should_quit {
        reset_temporary_storage();

        update_window_events();

        {
            if frame_counter > FRAMES_IN_FLIGHT {
                wait_for(*sem, frame_counter - FRAMES_IN_FLIGHT);
            }

            surface_texture := *swapchain_textures[swapchain.current_backbuffer];
            render_view := render_views[swapchain.current_backbuffer];
            encoder := *encoders[frame_counter % FRAMES_IN_FLIGHT];

            // @Todo: multiple encoders per backbuffer
            begin(encoder);

            set_pipeline(encoder, pipeline);

            attachments: [1] Attachment = .[
                .{
                    view     = render_view,
                    load_op  = .CLEAR,
                    store_op = .STORE,
                    color    = .[1, 0, 1, 1]
                }
            ];

            resource_barrier(encoder, surface_texture, .RENDER_TARGET);

            begin_render_pass(encoder, attachments);

            set_scissor(encoder, .{0, 0, RES_X, RES_Y});
            set_viewport(encoder, .{0, 0, RES_X, RES_Y, 0, 1});

            draw(encoder, 3, 1, 0, 0);

            end_render_pass(encoder);

            resource_barrier(encoder, surface_texture, .PRESENT);

            end(encoder);

            submit(encoder);

            present(*swapchain, 1);

            signal(*device, .GRAPHICS, *sem, frame_counter);

            frame_counter += 1;
        }
    }
}

locate_data_folder :: () {
    path := path_strip_filename(get_path_of_running_executable());
    #if PACKAGED {
        path = path_join(path, "data", separator="/");
    } else {
        found, lh, rh := split_from_right(path, "build");
        path = path_join(lh, "data", separator="/");
    }
    set_working_directory(path);
    log("Set working directory to '%'", path);
}

#import "Basic";
#import "System";
#import "File";
#import "String";
#import "Window_Creation";
#import "Input";
#import "Random";

using Math :: #import "Mathlib";
using RHI  :: #import "RHI"(DEBUG = DEBUG, LOAD_SHADER_COMPILER = DEVELOPMENT);
