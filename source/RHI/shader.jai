// Copyright Seong Woo Lee. All Rights Reserved.

#scope_export 

Shader_Compiler :: struct {
    compiler_3:      *IDxcCompiler3;
    utils:           *IDxcUtils;
    include_handler: *IDxcIncludeHandler;
}

Shader_Stage :: enum {
    VS;
    PS;
}

Shader_Module :: struct {
    stage:  Shader_Stage;
    data:  *u8;
    size:   s64;
}

init_shader_compiler :: (using compiler: *Shader_Compiler) -> bool {
    if FAILED(DxcCreateInstance(CLSID_DxcCompiler, IDxcCompiler3_UID, xx *compiler_3)) {
        log_error("Failed to create DXC compiler instance.");
        return false;
    }

    if FAILED(DxcCreateInstance(CLSID_DxcUtils, IDxcUtils_UID, xx *utils)) {
        log_error("Failed to create DXC utils instance.");
        return false;
    }

    if FAILED(IDxcUtils_CreateDefaultIncludeHandler(utils, *include_handler)) {
        log_error("Failed to create DXC include handler instance.");
        return false;
    }

    return true;
}

deinit_shader_compiler :: (using compiler: *Shader_Compiler) {
    safe_release(*compiler_3);
    safe_release(*utils);
}

compile :: (using compiler: Shader_Compiler, stage: Shader_Stage, source: *void, source_size: s64, entry: string, debug: bool, optimize: bool, include_paths: [] string, log_name: string = "", allocator: Allocator) -> bool, Shader_Module {
    W :: utf8_to_wide;

    module: Shader_Module;
    module.stage = stage;

    source_buffer := DxcBuffer.{
        Ptr      = source,
        Size     = xx source_size,
        Encoding = 0
    };

    result:       *IDxcResult;     defer safe_release(*result);
    error:        *IDxcBlobUtf8;   defer safe_release(*error);
    shader_blob:  *IDxcBlob;       defer safe_release(*shader_blob);


    profile: string;
    if #complete stage == {
        case .VS; profile = "vs_6_6";
        case .PS; profile = "ps_6_6";
    }

    push_context #Context.{ allocator = temp } {
        // Pack arguments. Use "-" instead of "/".
        // https://simoncoenen.com/blog/programming/graphics/DxcCompiling
        args: [..] *u16;
        {
            if log_name {
                array_add(*args, W(log_name));
            }

            // Entry point name (e.g., main_vs)
            array_add(*args, W("-E"));
            array_add(*args, W(entry));

            // Target profile (e.g., ps_6_6)
            array_add(*args, W("-T"));
            array_add(*args, W(profile));

            array_add(*args, W("-WX"));  // Treat warnings as errors
            array_add(*args, W("-Zpr")); // pack matrices in row-major order

            if debug {
                array_add(*args, W("-Zi"));           // Enable debug information
                array_add(*args, W("-Qembed_debug")); // Embed debug symbols
            }

            if optimize {
                array_add(*args, W("-O3"));                  // Optimization Level 3 (Default)
                array_add(*args, W("-all_resources_bound")); // Driver-side optimization
            } else {
                array_add(*args, W("-Od"));                  // Disable optimization
            }

            for include_paths {
                array_add(*args, W("-I"));
                array_add(*args, W(it));
            }
        }

        
        failed := false;
        hr := IDxcCompiler3_Compile(compiler_3, *source_buffer, xx args.data, xx args.count, include_handler, *IDxcResult_UID, xx *result);
        if FAILED(hr) {
            failed = true;
        }

        if FAILED(IDxcOperationResult_GetStatus(result, *hr)) || FAILED(hr) failed = true;

        hr = IDxcResult_GetOutput(result, .ERRORS, *IDxcBlobUtf8_UID, xx *error, null);

        if failed {
            log_error("Failed to compile shader: '%', profile: '%'.", log_name, profile);
            if error {
                len  := IDxcBlobUtf8_GetStringLength(error);
                cstr := IDxcBlobUtf8_GetStringPointer(error);
                log_error(to_string(cstr, xx len));
            }
            return false, .{};
        }

        hr = IDxcResult_GetOutput(result, .OBJECT, *IDxcBlob_UID, xx *shader_blob, null);
        if FAILED(hr) {
            log_error("Successfully compiled shader: '%', profile: '%', but failed to get the output blob.", log_name, profile);
            return false, .{};
        }

        size: s64 = xx IDxcBlob_GetBufferSize(shader_blob);
        blob := IDxcBlob_GetBufferPointer(shader_blob);

        module.data = alloc(size,, allocator);
        module.size = size;
        memcpy(module.data, blob, size);
    }

    log("Successfully compiled shader: '%', profile: '%'.", log_name, profile);
    return true, module;
}

compile :: inline (compiler: Shader_Compiler, stage: Shader_Stage, source: string, entry: string, debug: bool, optimize: bool, include_paths: [] string, log_name: string = "", allocator: Allocator) -> bool, Shader_Module {
    success, module := compile(compiler, stage, source.data, source.count, entry, debug, optimize, include_paths, log_name, allocator);
    return success, module;
}



#scope_file

#import "Windows";
#import "Windows_Utf8";
#import "ThirdParty/DXC";

safe_release :: (pptr: $T) {
    if (pptr && pptr.*) {
        IUnknown_Release(pptr.*);
        pptr.* = null;
    }
}
