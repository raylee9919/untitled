// Copyright Seong Woo Lee. All Rights Reserved.

PIPELINE_CACHE_FILE :: "cache/pso.bin";

WIN_X :: 1920;
WIN_Y :: 1080;

should_quit := false;

main :: () {
    #if OS == .WINDOWS {
        Windows :: #import "Windows";
        Windows.SetProcessDPIAware();
        Windows.timeBeginPeriod(1);
    }

    locate_data_folder();
    window := create_window(WIN_X, WIN_Y, "untitled");

    // Start renderer thread
    gfx_thread := Thread.{
        data = window
    };
    thread_init(*gfx_thread, gfx_thread_proc, temporary_storage_size=16384, name="gfx");
    thread_start(*gfx_thread);

    // Timers
    old := seconds_since_init();
    timestep: float64 = 1.0 / 60.0;
    accumulator: float64;

    // Main loop
    while !should_quit {
        now := seconds_since_init();
        dt := now - old;
        old = now;
        accumulator += dt;

        process_inputs();

        while accumulator >= timestep {
            accumulator -= timestep;
            simulate(timestep);
        }

        reset_temporary_storage();
    }

    // Shutdown threads
    if thread_is_done(*gfx_thread, -1) {
        thread_deinit(*gfx_thread);
    }
}

process_inputs :: () {
    update_window_events();

    for event: events_this_frame {
        if event.type == .QUIT {
            should_quit = true;
            // post_message(.{type=.QUIT});
        }
    }
}

simulate :: (timestep: float64) {
    dt: float32 = xx timestep;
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
#import "Thread";

using Math :: #import "Mathlib";

#import "GFX"(DEBUG = DEBUG, LOAD_SHADER_COMPILER = DEVELOPMENT);
