// Copyright Seong Woo Lee. All Rights Reserved.

//
// Topology is fixed to '.TRIANGLE' during pipeline creation 
// and '.TRIANGLELIST'at setting the pipeline. No point or line.
// 
// @Todo: Texture view and swapchain resize/texture acquire, print messages
//
#scope_export 

#program_export D3D12SDKVersion: u32 = 619; // @Todo: Check if it works as expected.
#program_export D3D12SDKPath:   *u8  = ".\\.";

Device :: struct {
    factory_6: *IDXGIFactory6;
    device_0:  *ID3D12Device;
    device_10: *ID3D12Device10;

    ctx: #Context;
    allocator: Allocator;

    #if DEBUG {
        info_queue_0:    *ID3D12InfoQueue;
        info_queue_1:    *ID3D12InfoQueue1;
        callback_cookie:  DWORD;

        dxgi_debug_dll:   HMODULE;
        dxgi_debug:      *IDXGIDebug;
    }

    graphics_queue: Command_Queue;
    compute\_queue: Command_Queue;
    transfer_queue: Command_Queue;

    rtv\    _heap: Descriptor_Heap;
    dsv\    _heap: Descriptor_Heap;
    resource_heap: Descriptor_Heap;
    sampler\_heap: Descriptor_Heap;

    global_root_signature: *ID3D12RootSignature;

    d3d12ma: *D3D12MA.Allocator;

    pipeline_library: *ID3D12PipelineLibrary;
}

Command_Queue :: struct {
    type:     D3D12_COMMAND_LIST_TYPE;
    queue_0: *ID3D12CommandQueue;
}

Command_Encoder :: struct {
    type:          Command_Type;
    device:       *Device;
    allocator:    *ID3D12CommandAllocator;
    list_0:       *ID3D12GraphicsCommandList;
    list_7:       *ID3D12GraphicsCommandList7;
    is_encoding:   bool;
}

Descriptor_Heap :: struct {
    type: D3D12_DESCRIPTOR_HEAP_TYPE;

    allocator: Allocator;

    heap_0: *ID3D12DescriptorHeap;

    base_cpu_handle: D3D12_CPU_DESCRIPTOR_HANDLE;
    base_gpu_handle: D3D12_GPU_DESCRIPTOR_HANDLE; // valid if visible on GPU.

    descriptor_size: s64;

    free_list: *s64;
    node_count: int;
    allocated:  int; // number of every slots.
    count:      int; // number of active descriptors.
}

Descriptor :: struct {
    type:        D3D12_DESCRIPTOR_HEAP_TYPE;
    index:       u32;
    heap:       *Descriptor_Heap;
    cpu_handle:  D3D12_CPU_DESCRIPTOR_HANDLE;
    gpu_handle:  D3D12_GPU_DESCRIPTOR_HANDLE;
}

Semaphore :: struct {
    fence: *ID3D12Fence;
    event:  HANDLE;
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

Sampler :: struct {
    descriptor: Descriptor;
}

Swapchain :: struct {
    current_backbuffer:     u32;
    swapchain_4:           *IDXGISwapChain4;
    frame_waitable_object:  HANDLE;
    allow_tearing:          bool;
}

Memory_Allocator :: struct {
    memory_type:  Memory_Type;
    kind:         Allocation_Kind;
    priority:     Allocation_Priority;
    pool:        *D3D12MA.Pool;
}

Resource :: struct {
    type:         Resource_Type;
    allocation:  *D3D12MA.Allocation;
    resource:    *ID3D12Resource;
    state:        Resource_State;
}

Buffer :: struct {
    #as using base: Resource;

    memory_type:  Memory_Type;
    size:         u64;
}

Texture :: struct {
    #as using base: Resource;

    using desc: Texture_Desc;
}

Buffer_View :: struct {
    descriptor: Descriptor;
    offset:     s64;
    size:       s64;
    writable:   bool;
}

Texture_View :: struct {
    using descriptor: Descriptor;
}

Render_View :: struct {
    using descriptor: Descriptor;
}

Pipeline :: struct {
    type:   Pipeline_Type;
    state: *ID3D12PipelineState;
}

Pipeline_Desc :: union type: Pipeline_Type {
    .GRAPHICS ,, graphics: Graphics_Pipeline_Desc;
    .COMPUTE  ,, compute:  Compute_Pipeline_Desc;
}

Graphics_Pipeline_Desc :: struct {
    // Depth state
    depth_enabled:   bool;
    depth_compare:   Compare_Op;
    depth_format:    Format;
    stencil_enabled: bool;

    // Attachment template: format and blend.
    num_color_attachments: u32;
    color_attachments: [MAX_COLOR_ATTACHMENTS] Attachment_Template;

    // Raster state
    fill_mode:           Fill_Mode;
    cull_mode:           Cull_Mode;
    enable_depth_clip:   bool;
    conservative_raster: bool;

    // Bytecodes
    vs: Shader_Module;
    ps: Shader_Module;
}

Compute_Pipeline_Desc :: struct {
    // @Todo
}

init_device :: (device: *Device, pipeline_library_blob: *void, blob_size: s64, allocator: Allocator) -> bool {
    hr: HRESULT;

    device.ctx = context;
    remember_allocators(device,, allocator);

    #if DEBUG {
        debug_0: *ID3D12Debug;
        debug_3: *ID3D12Debug3;

        device.dxgi_debug_dll = LoadLibraryW(utf8_to_wide("dxgidebug.dll",, temp));
        if device.dxgi_debug_dll {
            DXGI_Get_Debug_Interface :: #type (REFIID, **void) -> HRESULT;
            dxgi_get_debug_interface: DXGI_Get_Debug_Interface = xx GetProcAddress(device.dxgi_debug_dll, "DXGIGetDebugInterface");
            if dxgi_get_debug_interface {
                dxgi_get_debug_interface(*uid(IDXGIDebug_UUID), xx *device.dxgi_debug);
            } else {
                log_error("failed to get dxgi debug interface.");
                return false;
            }
        } else {
            log_error("failed to load 'dxgidebug.dll'.");
            return false;
        }


        hr = D3D12GetDebugInterface(*uid(ID3D12Debug_UUID), xx *debug_0);
        if FAILED(hr) {
            log_error("Failed to get 'ID3D12Debug'.");
            return false;
        }

        hr = IUnknown_QueryInterface(debug_0, *uid(ID3D12Debug3_UUID), xx *debug_3);
        if FAILED(hr) {
            log_error("Failed to query 'ID3D12Debug3'.");
            return false;
        }

        ID3D12Debug1_EnableDebugLayer(xx debug_3);
        ID3D12Debug3_SetEnableGPUBasedValidation(xx debug_3, .TRUE);
        ID3D12Debug3_SetEnableSynchronizedCommandQueueValidation(xx debug_3, .TRUE);

        IUnknown_Release(debug_3); debug_3 = null;
        IUnknown_Release(debug_0); debug_0 = null;
    }


    // @Todo: DRED (Device Removal Extended Data)
    // (https://microsoft.github.io/DirectX-Specs/d3d/DeviceRemovedExtendedData.html)


    factory_6: *IDXGIFactory6;
    {
        #if DEBUG {
            flags: u32 = DXGI_CREATE_FACTORY_DEBUG;
        } else {
            flags: u32;
        }
        hr = CreateDXGIFactory2(flags, *uid(IDXGIFactory6_UUID), xx *factory_6);

        if FAILED(hr) {
            log_error("'CreateDXGIFactory2' failed on 'IDXGIFactory6'. 'IDXGIFactory' is supported from Windows 10, version 1803.");
            return false;
        }
    }


    adapter_1: *IDXGIAdapter1;
    defer safe_release(*adapter_1);
    {
        adapter_index: u32;
        preference: DXGI_GPU_PREFERENCE = .DXGI_GPU_PREFERENCE_HIGH_PERFORMANCE;
        hr = IDXGIFactory6_EnumAdapterByGpuPreference(factory_6, adapter_index, preference, *uid(IDXGIAdapter1_UUID), xx *adapter_1);

        if hr != S_OK {
            log_error("IDXGIFactory6_EnumAdapterByGpuPreference() failed.");
            return false;
        }
    }


    device_0: *ID3D12Device;
    {
        minimum_feature_level: D3D_FEATURE_LEVEL = .D3D_FEATURE_LEVEL_12_0;
        hr = D3D12CreateDevice(adapter_1, minimum_feature_level, *uid(ID3D12Device_UUID), xx *device_0);

        if hr != S_OK {
            log_error("D3D12CreateDevice() failed.");
            return false;
        }
    }


    #if DEBUG {
        info_queue_0: *ID3D12InfoQueue;
        info_queue_1: *ID3D12InfoQueue1;

        hr = IUnknown_QueryInterface(device_0, *uid(ID3D12InfoQueue_UUID), xx *info_queue_0);
        if FAILED(hr) {
            log_error("Failed to query 'ID3D12InfoQueue'.");
            return false;
        }

        hr = IUnknown_QueryInterface(info_queue_0, *uid(ID3D12InfoQueue1_UUID), xx *info_queue_1);
        if FAILED(hr) {
            log_error("Failed to query 'ID3D12InfoQueue1'.");
            return false;
        }

        deny := D3D12_MESSAGE_ID.[ .LOADPIPELINE_NAMENOTFOUND ];
        filter := D3D12_INFO_QUEUE_FILTER.{
            DenyList = {
                NumIDs = deny.count,
                pIDList = deny.data
            }
        };
        ID3D12InfoQueue_AddStorageFilterEntries(info_queue_1, *filter);

        ID3D12InfoQueue1_RegisterMessageCallback(info_queue_1, d3d12_message_callback, .FLAG_NONE, device, *device.callback_cookie);
        ID3D12InfoQueue_SetMuteDebugOutput(info_queue_1, .TRUE);

        ID3D12InfoQueue_SetBreakOnSeverity(info_queue_1, .D3D12_MESSAGE_SEVERITY_CORRUPTION, .TRUE);
        ID3D12InfoQueue_SetBreakOnSeverity(info_queue_1, .D3D12_MESSAGE_SEVERITY_ERROR,      .TRUE);
        ID3D12InfoQueue_SetBreakOnSeverity(info_queue_1, .D3D12_MESSAGE_SEVERITY_WARNING,    .TRUE);

        device.info_queue_0 = info_queue_0;
        device.info_queue_1 = info_queue_1;
    }


    {
        /*
        Bindless rendering requires Shader Model 6.6 and Resource Binding Tier 3. 
        According to the d3d12 info db, all hardware since 2016, except two Qualcomm GPUs supports these features. 
        (https://d3d12infodb.boolka.dev/)
        (https://github.com/microsoft/DirectX-Specs/blob/master/d3d/HLSL_SM_6_6_DynamicResources.md)
        */
        sm: D3D12_FEATURE_DATA_SHADER_MODEL;
        sm.HighestShaderModel = .D3D_SHADER_MODEL_6_6;

        hr = ID3D12Device_CheckFeatureSupport(device_0, .D3D12_FEATURE_SHADER_MODEL, *sm, size_of(D3D12_FEATURE_DATA_SHADER_MODEL));
        if FAILED(hr) {
            log_error("ID3D12Device_CheckFeatureSupport() failed.");
            return false;
        }

        if sm.HighestShaderModel < .D3D_SHADER_MODEL_6_6 {
            log_error("Shader model 6.6 isn't supported on this device.");
            return false;
        }

        options: D3D12_FEATURE_DATA_D3D12_OPTIONS;
        hr = ID3D12Device_CheckFeatureSupport(device_0, .D3D12_FEATURE_D3D12_OPTIONS, *options, size_of(D3D12_FEATURE_DATA_D3D12_OPTIONS));
        if options.ResourceBindingTier < .D3D12_RESOURCE_BINDING_TIER_3 {
            log_error("Only device with resource binding tier 3 or greater is supported.");
            return false;
        }
    }


    {
        // Check for enhanced barrier feature.
        options_12: D3D12_FEATURE_DATA_D3D12_OPTIONS12;
        hr = ID3D12Device_CheckFeatureSupport(device_0, .D3D12_FEATURE_D3D12_OPTIONS12, *options_12, size_of(D3D12_FEATURE_DATA_D3D12_OPTIONS12));

        if FAILED(hr) {
            log_error("ID3D12Device_CheckFeatureSupport(.. D3D12_FEATURE_D3D12_OPTIONS12) failed.");
            return false;
        }

        if !options_12.EnhancedBarriersSupported {
            log_error("Enhanced barrier is not supported on this device.");
            return false;
        }
    }

    device_10: *ID3D12Device10;
    {
        hr = IUnknown_QueryInterface(device_0, *uid(ID3D12Device10_UUID), xx *device_10);
        if FAILED(hr) {
            log_error("QueryInterface() for ID3D12Device10 failed. Requires DirectX 12 Agility SDK 1.7 or later.");
            return false;
        }
    }


    // Set fields.
    device.factory_6  = factory_6;
    device.device_0   = device_0;
    device.device_10  = device_10;


    // Initialize command queues.
    ok := true;
    ok &&= init_command_queue(device, *device.graphics_queue, to_d3d12_command_type(.GRAPHICS));
    ok &&= init_command_queue(device, *device.compute\_queue, to_d3d12_command_type(.COMPUTE));
    ok &&= init_command_queue(device, *device.transfer_queue, to_d3d12_command_type(.TRANSFER));
    if !ok  return false;


    // Initialize descriptor heaps.
    ok &&= init_descriptor_heap(device, *device.rtv_heap,      .RTV,          256);
    ok &&= init_descriptor_heap(device, *device.dsv_heap,      .DSV,           32);
    ok &&= init_descriptor_heap(device, *device.resource_heap, .CBV_SRV_UAV, 2048);
    ok &&= init_descriptor_heap(device, *device.sampler_heap,  .SAMPLER,       16);
    if !ok  return false;


    // Create bindless global root signature.
    root_params: [2] D3D12_ROOT_PARAMETER = .[
        .{ ParameterType = ._32BIT_CONSTANTS, Constants = .{ ShaderRegister = 0, RegisterSpace = 0, Num32BitValues = MAX_32BIT_PUSH_CONSTANTS } },  // b0
        .{ ParameterType = ._32BIT_CONSTANTS, Constants = .{ ShaderRegister = 1, RegisterSpace = 0, Num32BitValues = MAX_32BIT_PUSH_CONSTANTS } },  // b1
    ];

    root_signature_desc: D3D12_ROOT_SIGNATURE_DESC = .{
        NumParameters     = root_params.count,
        pParameters       = root_params.data,
        NumStaticSamplers = 0,
        pStaticSamplers   = null,
        Flags             = .ALLOW_INPUT_ASSEMBLER_INPUT_LAYOUT | .CBV_SRV_UAV_HEAP_DIRECTLY_INDEXED | .SAMPLER_HEAP_DIRECTLY_INDEXED
    };

    signature_blob: *ID3DBlob; 
    error\   _blob: *ID3DBlob;

    defer safe_release(*signature_blob);
    defer safe_release(*error_blob);


    hr = D3D12SerializeRootSignature(*root_signature_desc, .D3D_ROOT_SIGNATURE_VERSION_1, *signature_blob, *error_blob);
    if hr != S_OK {
        log_error("D3D12SerializeRootSignature() failed.");
        return false;
    }

    hr = ID3D12Device_CreateRootSignature(device_0, 0, ID3D10Blob_GetBufferPointer(signature_blob), ID3D10Blob_GetBufferSize(signature_blob), *uid(ID3D12RootSignature_UUID), xx *device.global_root_signature);
    if hr != S_OK {
        log_error("ID3D12Device_CreateRootSignature() failed.");
        return false;
    }


    // Initialize D3D12 Memory Allocator
    {
        desc: D3D12MA.ALLOCATOR_DESC;
        using desc;

        Flags    = .DEFAULT_POOLS_NOT_ZEROED | .MSAA_TEXTURES_ALWAYS_COMMITTED;
        pDevice  = device_10;
        pAdapter = adapter_1;

        if FAILED(D3D12MA.CreateAllocator(*desc, *device.d3d12ma)) {
            log_error("D3D12MA::CreateAllocator() failed.");
            return false;
        }
    }


    // Initialize pipeline library
    hr = ID3D12Device1_CreatePipelineLibrary(device.device_10, pipeline_library_blob, xx blob_size, *uid(ID3D12PipelineLibrary_UUID), xx *device.pipeline_library);
    if hr == D3D12_ERROR_DRIVER_VERSION_MISMATCH {
        log("Hardware or driver change detected. Recreating pipeline library from scratch.");
        hr = ID3D12Device1_CreatePipelineLibrary(device.device_10, null, 0, *uid(ID3D12PipelineLibrary_UUID), xx *device.pipeline_library);
    }

    if FAILED(hr) {
        log_error("Failed to create pipeline library.");
        return false;
    }

    return true;
}

deinit_device :: (using device: *Device) {
    // @Incomplete

    #if DEBUG {
        IUnknown_Release(info_queue_1);
        info_queue_1 = null;

        IUnknown_Release(info_queue_0);
        info_queue_0 = null;

        if dxgi_debug {
            IUnknown_Release(dxgi_debug);
            dxgi_debug = null;
        }

        FreeLibrary(dxgi_debug_dll);
        dxgi_debug_dll = null;
    }

    deinit_descriptor_heap(*device.rtv_heap);
    deinit_descriptor_heap(*device.dsv_heap);
    deinit_descriptor_heap(*device.resource_heap);
    deinit_descriptor_heap(*device.sampler_heap);

    safe_release(*device_10);
    safe_release(*device_0);
    safe_release(*factory_6);
}

alloc_descriptor :: (using heap: *Descriptor_Heap) -> Descriptor {
    i1 := -1;
    i2 := -1;

    for 0..node_count-1 {
        bits := free_list[it];
        i2 = bit_scan_forward(bits) - 1;
        if i2 >= 0 {
            i1 = it;
            bits ^= (1 << i2);
            free_list[it] = bits;
            break;
        }
    }

    if i1 < 0 {
        assert(i2 == -1);
        assert(false, "Descriptor heap out of space."); // @Robustness: Resize
    }

    count += 1;

    index  := i1*64 + i2;
    offset := heap.descriptor_size * index;

    result: Descriptor = .{
        type       = heap.type,
        index      = cast(u32) index,
        heap       = heap,
        cpu_handle = .{ heap.base_cpu_handle.ptr + xx offset },
    };

    if is_shader_visible(type) {
        result.gpu_handle.ptr = heap.base_gpu_handle.ptr + xx offset;
    }

    return result;
}

dealloc_descriptor :: (using d: *Descriptor) {
    assert(heap.count > 0);
    heap.count -= 1;

    i1 := index / 64;
    i2 := index % 64;

    cleared := ((heap.free_list[i1] & (1 << i2)) == 0);
    assert(cleared);

    heap.free_list[i1] |= (1 << i2);
}

init_command_encoder :: (device:  *Device,
                         encoder: *Command_Encoder, 
                         type:     Command_Type) -> bool {
    encoder.type = type;
    encoder.device = device;

    native_type := to_d3d12_command_type(type);

    hr := ID3D12Device_CreateCommandAllocator(device.device_0, native_type, *uid(ID3D12CommandAllocator_UUID), xx *encoder.allocator);
    if FAILED(hr) {
        log_error("ID3D12Device_CreateCommandAllocator failed.");
        return false;
    }

    hr = ID3D12Device4_CreateCommandList1(device.device_10, 0, native_type, .D3D12_COMMAND_LIST_FLAG_NONE, *uid(ID3D12GraphicsCommandList_UUID), xx *encoder.list_0);
    if FAILED(hr) {
        log_error("ID3D12Device4_CreateCommandList failed.");
        return false;
    }

    hr = IUnknown_QueryInterface(encoder.list_0, *uid(ID3D12GraphicsCommandList7_UUID), xx *encoder.list_7);
    if FAILED(hr) {
        log_error("Failed to query 'ID3D12GraphicsCommandList7'.");
        return false;
    }

    return true;
}

deinit_command_encoder :: (using encoder: *Command_Encoder) {
    if encoder {
        safe_release(*list_7);
        safe_release(*list_0);
        safe_release(*allocator);
    }
}

begin :: (using encoder: *Command_Encoder) {
    assert(!is_encoding);
    is_encoding = true;
    ID3D12CommandAllocator_Reset(allocator);
    ID3D12GraphicsCommandList_Reset(list_7, allocator, null);

    // [0]: resource, [1]: sampler
    if type != .TRANSFER {
        heaps: [2] *ID3D12DescriptorHeap = .[ device.resource_heap.heap_0, device.sampler_heap.heap_0 ];
        ID3D12GraphicsCommandList_SetDescriptorHeaps(list_7, heaps.count, heaps.data);
    }
}

end :: (using encoder: *Command_Encoder) {
    assert(is_encoding);
    is_encoding = false;
    ID3D12GraphicsCommandList_Close(list_7);
}

submit :: (using encoder: *Command_Encoder) {
    if #complete type == {
        case .GRAPHICS;
            ID3D12CommandQueue_ExecuteCommandLists(device. graphics_queue.queue_0, 1, cast(**ID3D12CommandList) *list_7);
        case .COMPUTE;
            ID3D12CommandQueue_ExecuteCommandLists(device. compute\_queue.queue_0, 1, cast(**ID3D12CommandList) *list_7);
        case .TRANSFER;
            ID3D12CommandQueue_ExecuteCommandLists(device. transfer_queue.queue_0, 1, cast(**ID3D12CommandList) *list_7);
    }
}

init_semaphore :: (device: *Device, using s: *Semaphore) -> bool {
    init: u64 = 0;
    flags := D3D12_FENCE_FLAGS.NONE;

    hr := ID3D12Device_CreateFence(device.device_0, init, flags, *uid(ID3D12Fence_UUID), xx *fence);
    if FAILED(hr) {
        log_error("ID3D12Device_CreateFence failed.");
        return false;
    }

    event = CreateEventW(null, 0, 0, null);
    return true;
}

deinit_semaphore :: (using s: *Semaphore) {
    safe_release(*fence);
    if event {
        CloseHandle(event);
        event = null;
    }
}

wait_for :: (using s: *Semaphore, value: u64, milliseconds: s32 = -1) -> Wait_Result {
    timeout: u32 = ifx milliseconds < 0 then INFINITE else cast(u32) milliseconds;
    if get_completed_value(s) < value {
        ID3D12Fence_SetEventOnCompletion(fence, value, event);
        res := WaitForSingleObject(event, timeout);

        if res == WAIT_OBJECT_0  return .SUCCESS;
        if res == WAIT_TIMEOUT   return .TIMEOUT;
        return .ERROR;
    }
    return .SUCCESS;
}

get_completed_value :: (using s: *Semaphore) -> u64 {
    return ID3D12Fence_GetCompletedValue(fence);
}

init_sampler :: (device: *Device, s: *Sampler, using desc: Sampler_Desc) {
    s.descriptor = alloc_descriptor(*device.sampler_heap);

    compare := (compare_op != .ALWAYS);

    sampler_desc: D3D12_SAMPLER_DESC = .{
        Filter         = to_d3d12_filter(filter, compare),
        AddressU       = to_d3d12_address_mode(address_u),
        AddressV       = to_d3d12_address_mode(address_v),
        AddressW       = to_d3d12_address_mode(address_w),
        MipLODBias     = mip_lod_bias,
        MaxAnisotropy  = max_anisotropy,
        ComparisonFunc = ifx compare then to_d3d12_comparison_func(compare_op) else .NONE,
        BorderColor    = border_color,
        MinLOD         = min_lod,
        MaxLOD         = max_lod
    };

    // Seems like it can't fail.
    ID3D12Device_CreateSampler(device.device_0, *sampler_desc, s.descriptor.cpu_handle);
}

deinit_sampler :: (s: *Sampler) {
    dealloc_descriptor(*s.descriptor);
    memset(s, 0, size_of(Sampler));
}

init_swapchain :: (device:          *Device, 
                   s:               *Swapchain, 
                   native_window:   *void, 
                   width:            u32, 
                   height:           u32, 
                   count:            s32) -> bool, [MAX_SURFACE_COUNT] Texture {

    textures: [MAX_SURFACE_COUNT] Texture;

    if count > MAX_SURFACE_COUNT || count <= 0 {
        log_error("Surface count must be [1, %].", MAX_SURFACE_COUNT);
        return false, textures;
    }

    format := Format.RGBA8_UNORM;

    hwnd: HWND = cast(HWND) native_window;

    swapchain_desc: DXGI_SWAP_CHAIN_DESC1 = .{
        Width  = width,
        Height = height,
        Format = to_dxgi_format(format),
        Stereo = .FALSE,

        // FLIP presentation model disallow MSAA framebuffer.
        // If one wants MSAA, render offscreen and manually 
        // resolve to non-MSAA framebuffer.
        SampleDesc = .{ 1, 0 },

        BufferUsage = .RENDER_TARGET_OUTPUT | .SHADER_INPUT,
        BufferCount = xx count,
        Scaling = .NONE,

        SwapEffect = .FLIP_DISCARD,
        AlphaMode = .UNSPECIFIED,
        Flags = xx DXGI_SWAP_CHAIN_FLAG.FRAME_LATENCY_WAITABLE_OBJECT
    };

    // Tearing?
    allow_tearing: BOOL = .FALSE;
    if FAILED(IDXGIFactory5_CheckFeatureSupport(device.factory_6, .PRESENT_ALLOW_TEARING, *allow_tearing, size_of(BOOL))) {
        log_error("Error while checking support for allow tearing feature.");
        return false, textures;
    }

    if allow_tearing {
        swapchain_desc.Flags |= xx DXGI_SWAP_CHAIN_FLAG.ALLOW_TEARING;
        s.allow_tearing = true;
    }


    swapchain_1: *IDXGISwapChain1;
    defer safe_release(*swapchain_1);
    hr := IDXGIFactory2_CreateSwapChainForHwnd(device.factory_6, device.graphics_queue.queue_0, hwnd, *swapchain_desc, null, null, *swapchain_1);
    if FAILED(hr) {
        log_error("IDXGIFactory2_CreateSwapChainForHwnd failed.");
        return false, textures;
    }

    hr = IUnknown_QueryInterface(swapchain_1, *uid(IDXGISwapChain4_UUID), xx *s.swapchain_4);
    if FAILED(hr) {
        log_error("QueryInterface for IDXGISwapChain4 failed.");
        return false, textures;
    }


    // Disable Alt + Enter changing monitor resolution to match window size.
    IDXGIFactory_MakeWindowAssociation(device.factory_6, hwnd, xx DXGI_MWA.NO_ALT_ENTER);


    // Get resources
    for 0..count-1 {
        textures[it] = .{
            type  = .TEXTURE,
            state = .COMMON,
            desc = .{
                dimension   = ._2D,
                format      = format,
                usage_flags = .SAMPLED | .COLOR_ATTACHMENT,
                width       = width,
                height      = height,
                mip_levels  = 1,
                num_layers  = 1,
            }
        };
        IDXGISwapChain_GetBuffer(s.swapchain_4, xx it, *uid(ID3D12Resource_UUID), xx *textures[it].resource);
    }


    // Get initial backbuffer index.
    s.current_backbuffer = IDXGISwapChain3_GetCurrentBackBufferIndex(s.swapchain_4);


    // Get frame waitable object.
    s.frame_waitable_object = IDXGISwapChain2_GetFrameLatencyWaitableObject(s.swapchain_4);
    if IDXGISwapChain2_SetMaximumFrameLatency(s.swapchain_4, cast(u32)(count - 1)) != S_OK {
        log_error("IDXGISwapChain2_SetMaximumFrameLatency() failed.");
        return false, textures;
    }

    return true, textures;
}

deinit_swapchain :: (using s: *Swapchain) {
    safe_release(*swapchain_4);
    CloseHandle(frame_waitable_object);
    memset(s, 0, size_of(Swapchain));
}

present :: (s: *Swapchain, sync_interval: u32) {
    flags: u32;
    if sync_interval == 0 {
        assert(s.allow_tearing, "Tearing is not allowed for the swapchain.");
        flags = xx DXGI_PRESENT.ALLOW_TEARING;
    }
    IDXGISwapChain_Present(s.swapchain_4, sync_interval, flags);
    s.current_backbuffer = IDXGISwapChain3_GetCurrentBackBufferIndex(s.swapchain_4);
}

set_viewport :: (encoder: *Command_Encoder, using viewport: Viewport) {
    v: D3D12_VIEWPORT = .{
        TopLeftX = x,
        TopLeftY = y,
        Width    = width, 
        Height   = height,
        MinDepth = min_depth,
        MaxDepth = max_depth
    };
    ID3D12GraphicsCommandList_RSSetViewports(encoder.list_7, 1, *v);
}

set_scissor :: (encoder: *Command_Encoder, using scissor: Scissor) {
    r: D3D12_RECT = .{
        left   = x,
        top    = y,
        right  = x + width,
        bottom = y + height
    };
    ID3D12GraphicsCommandList_RSSetScissorRects(encoder.list_7, 1, *r);
}

push_constants :: (encoder:    *Command_Encoder, 
                   root_index:  u32, 
                   data:       *void, 
                   size:        s64) {

    assert(align_forward(size,4) / 4 <= MAX_32BIT_PUSH_CONSTANTS);
    count := cast(u32) (size / 4);

    if #complete encoder.type == {
        case .GRAPHICS;
            ID3D12GraphicsCommandList_SetGraphicsRoot32BitConstants(encoder.list_7, root_index, count, data, 0);

        case .COMPUTE;
            ID3D12GraphicsCommandList_SetComputeRoot32BitConstants(encoder.list_7, root_index, count, data, 0);

        case .TRANSFER;
            assert(false, "Pushing constants to transfer command encoder is not allowed.");
    }
}

draw :: (encoder:       *Command_Encoder, 
         num_vertices:   u32, 
         num_instances:  u32, 
         first_vertex:   u32, 
         first_instance: u32) {
    assert(encoder.type == .GRAPHICS);
    ID3D12GraphicsCommandList_DrawInstanced(encoder.list_7, num_vertices, num_instances, first_vertex, first_instance);
}

draw_indexed :: (encoder:       *Command_Encoder, 
                 index_buffer:  *Buffer,
                 index_size:     u32,
                 num_indices:    u32, 
                 num_instances:  u32,
                 first_index:    u32, 
                 first_vertex:   u32,
                 first_instance: u32) {
    view := D3D12_INDEX_BUFFER_VIEW.{
        BufferLocation = ID3D12Resource_GetGPUVirtualAddress(index_buffer.resource),
        Format         = ifx index_size == 2 then .R16_UINT else .R32_UINT,
        SizeInBytes    = cast(u32) index_buffer.size
    };

    ID3D12GraphicsCommandList_IASetIndexBuffer(encoder.list_7, *view);
    ID3D12GraphicsCommandList_DrawIndexedInstanced(encoder.list_7, num_indices, num_instances, first_index, cast(s32) first_vertex, first_instance);
}

signal :: (device: *Device, type: Command_Type, semaphore: *Semaphore, value: u64) {
    if #complete type == {
        case .GRAPHICS;
            ID3D12CommandQueue_Signal(device.graphics_queue.queue_0, semaphore.fence, value);
        case .COMPUTE;
            ID3D12CommandQueue_Signal(device.compute\_queue.queue_0, semaphore.fence, value);
        case .TRANSFER;
            ID3D12CommandQueue_Signal(device.transfer_queue.queue_0, semaphore.fence, value);
    }
}

wait_queue :: (device: *Device, type: Command_Type, semaphore: *Semaphore, value: u64) {
    if #complete type == {
        case .GRAPHICS;
            ID3D12CommandQueue_Wait(device.graphics_queue.queue_0, semaphore.fence, value);
        case .COMPUTE;
            ID3D12CommandQueue_Wait(device.compute\_queue.queue_0, semaphore.fence, value);
        case .TRANSFER;
            ID3D12CommandQueue_Wait(device.transfer_queue.queue_0, semaphore.fence, value);
    }
}

init_allocator :: (device: *Device, a: *Memory_Allocator, memory_type: Memory_Type, kind: Allocation_Kind, priority: Allocation_Priority, linear: bool) -> bool {
    desc: D3D12MA.POOL_DESC;
    {
        using desc;

        Flags = .MSAA_TEXTURES_ALWAYS_COMMITTED;
        if linear {
            Flags |= .ALGORITHM_LINEAR;
        }

        HeapProperties.Type = to_d3d12_heap_type(memory_type);

        /*
        NVIDIA Pascal (10 series) is heap tier 1, which means I can't just 
        shove 'D3D12_HEAP_FLAG_ALLOW_ALL_BUFFERS_AND_TEXTURES' everywhere and 
        forget about it.
        */
        HeapFlags = .NONE;

        if #complete kind == {
            case .BUFFER;             HeapFlags |= .ALLOW_ONLY_BUFFERS;
            case .NON_RT_DS_TEXTURES; HeapFlags |= .ALLOW_ONLY_NON_RT_DS_TEXTURES;
            case .RT_DS_TEXTURES;     HeapFlags |= .ALLOW_ONLY_RT_DS_TEXTURES;
        }

        if #complete priority == {
            case .LOW;    ResidencyPriority = .LOW;
            case .NORMAL; ResidencyPriority = .NORMAL;
            case .HIGH;   ResidencyPriority = .HIGH;
        }
    }

    if FAILED(D3D12MA.Allocator.CreatePool(device.d3d12ma, *desc, *a.pool)) {
        log_error("D3D12MA::Allocator::CreatePool failed.");
        return false;
    }

    a.memory_type = memory_type;
    a.kind        = kind;
    a.priority    = priority;

    return true;
}

deinit_allocator :: (a: *Memory_Allocator) {
    safe_release(*a.pool);
    memset(a, 0, size_of(Memory_Allocator));
}

init_buffer :: (device:      *Device, 
                buffer:      *Buffer, 
                allocator:   *Memory_Allocator, 
                memory_type:  Memory_Type, 
                size:         u64, 
                use_own_heap: bool) -> bool {

    if memory_type != allocator.memory_type {
        log_error("Memory type mismatch: Buffer to be allocated and the allocator disagree with the memory type.");
        return false;
    }

    if allocator.kind != .BUFFER {
        log_error("Allocator type mismatch: expected 'RHI_ALLOCATOR_BUFFER' during buffer allocation.");
        return false;
    }

    resource_desc := D3D12_RESOURCE_DESC.{
        Dimension        = .BUFFER,
        Alignment        = 0,
        Width            = size,
        Height           = 1,
        DepthOrArraySize = 1,
        MipLevels        = 1,
        Format           = .UNKNOWN,
        SampleDesc       = .{ 1, 0 },
        Layout           = .ROW_MAJOR,
        Flags            = .NONE
    };

    if memory_type != .UPLOAD && memory_type != .READBACK {
        resource_desc.Flags = .ALLOW_UNORDERED_ACCESS;
    }

    alloc_desc: D3D12MA.ALLOCATION_DESC;
    {
        using alloc_desc;

        Flags |= D3D12MA.ALLOCATION_FLAGS.STRATEGY_MIN_MEMORY;

        if use_own_heap { 
            Flags |= D3D12MA.ALLOCATION_FLAGS.COMMITTED;
        }

        CustomPool = allocator.pool;
    }

    clear_value := null;
    hr := D3D12MA.Allocator.CreateResource(device.d3d12ma, *alloc_desc, *resource_desc, D3D12_RESOURCE_STATES.COMMON, clear_value, *buffer.allocation, *uid(ID3D12Resource_UUID), xx *buffer.resource);

    if FAILED(hr) {
        log_error("D3D12MA::Allocator::CreateResource failed.");
        return false;
    }

    buffer.type        = .BUFFER;
    buffer.memory_type = memory_type;
    buffer.size        = size;
    buffer.state       = .COMMON;

    return true;
}

deinit_buffer :: (using buffer: *Buffer) {
    release_resource(buffer);
    memset(buffer, 0, size_of(Buffer));
}

map :: (using b: *Buffer) -> *void {
    // @Todo: Range differs on READBACK buffers.
    ptr: *void;
    read_range: D3D12_RANGE = .{ 0, 0 }; // No read.
    hr := ID3D12Resource_Map(resource, 0, *read_range, *ptr);
    if FAILED(hr) {
        log_error("ID3D12Resource::Map failed.");
        return null;
    }
    return ptr;
}

unmap :: (using b: *Buffer) {
    // @Todo: Range differs on READBACK buffers.
    written_range: D3D12_RANGE = .{ 0, size };
    ID3D12Resource_Unmap(resource, 0, *written_range);
}

init_buffer_view :: (device: *Device, buffer: *Buffer, view: *Buffer_View, offset: int, size: int, writable: bool) {
    // No structured/constant buffer view. Everything's raw. Bad perf? I dunno.
    // Worth taking a look at https://github.com/sebbbi/perftest @Study

    assert(offset % 4 == 0 && size % 4 == 0);

    offset_index := cast(u64) offset / 4;
    count        := cast(u32) size / 4;

    view.descriptor = alloc_descriptor(*device.resource_heap);

    if writable {
        desc := D3D12_UNORDERED_ACCESS_VIEW_DESC.{
            Format                     = .R32_TYPELESS,
            ViewDimension              = .BUFFER,

            Buffer = .{
                FirstElement         = offset_index,
                NumElements          = count,
                StructureByteStride  = 0,
                CounterOffsetInBytes = 0,
                Flags                = .RAW
            }
        };
        ID3D12Device_CreateUnorderedAccessView(device.device_0, buffer.resource, null, *desc, view.descriptor.cpu_handle);
    } else {
        desc := D3D12_SHADER_RESOURCE_VIEW_DESC.{
            Format                     = .R32_TYPELESS,
            ViewDimension              = .BUFFER,
            Shader4ComponentMapping    = cast(u32) D3D12_DEFAULT_SHADER_4_COMPONENT_MAPPING(),

            Buffer = .{
                FirstElement        = offset_index,
                NumElements         = count,
                StructureByteStride = 0,
                Flags               = .RAW
            }
        };
        ID3D12Device_CreateShaderResourceView(device.device_0, buffer.resource, *desc, view.descriptor.cpu_handle);
    }

    view.offset   = offset;
    view.size     = size;
    view.writable = writable;
}

deinit_buffer_view :: (using view: *Buffer_View) {
    dealloc_descriptor(*descriptor);
    memset(view, 0, size_of(Buffer_View));
}


init_texture :: (device:      *Device, 
                 allocator:   *Memory_Allocator,
                 use_own_heap: bool,
                 texture:     *Texture,
                 using desc:   Texture_Desc, 
                 clear_op:    *Clear_Op = null, 
                 name:         string = "") -> bool {

    resource_desc := D3D12_RESOURCE_DESC.{
        Dimension        = to_d3d12_dimension(dimension),
        Alignment        = 0,
        Width            = width,
        Height           = height,
        DepthOrArraySize = num_layers,
        MipLevels        = mip_levels,
        Format           = to_dxgi_format(format),
        SampleDesc       = .{1,0},
        Layout           = .UNKNOWN,
        Flags            = to_d3d12_resource_flags(usage_flags)
    };

    if usage_flags & .COLOR_ATTACHMENT || usage_flags & .DEPTH_STENCIL_ATTACHMENT {
        if allocator.kind != .RT_DS_TEXTURES {
            log_error("Allocator kind mismatch: expected '.RT_DS_TEXTURES'.");
            return false;
        }
    } else if (allocator.kind != .NON_RT_DS_TEXTURES) {
        log_error("Allocator kind mismatch: expected '.NON_RT_DS_TEXTURES'.");
        return false;
    }

    clear_value: D3D12_CLEAR_VALUE;
    if clear_op {
        using clear_op;
        using clear_value;

        Format = resource_desc.Format;

        if clear_depth_stencil {
            DepthStencil.Depth   = depth;
            DepthStencil.Stencil = stencil;
        } else {
            Color = color;
        }
    }


    alloc_desc: D3D12MA.ALLOCATION_DESC;
    {
        using alloc_desc;

        Flags |= D3D12MA.ALLOCATION_FLAGS.STRATEGY_MIN_MEMORY;

        if use_own_heap { 
            Flags |= D3D12MA.ALLOCATION_FLAGS.COMMITTED;
        }

        CustomPool = allocator.pool;
    }

    hr := D3D12MA.Allocator.CreateResource(device.d3d12ma, *alloc_desc, *resource_desc, D3D12_RESOURCE_STATES.COMMON, ifx clear_op then *clear_value else null, *texture.allocation, *uid(ID3D12Resource_UUID), xx *texture.resource);

    if FAILED(hr) {
        log_error("D3D12MA::Allocator::CreateResource failed.");
        return false;
    }

    if name.count > 0 {
        wide_name, success := utf8_to_wide(name,, temp);
        if success {
            ID3D12Object_SetName(texture.resource, xx wide_name);
        }
    }

    texture.type  = .TEXTURE;
    texture.desc  = desc;
    texture.state = .COMMON;

    return true;
}

deinit_texture :: (using texture: *Texture) {
    release_resource(texture);
    memset(texture, 0, size_of(Texture));
}

init_texture_view :: (d: *Device, t: *Texture, view: *Texture_View, type: Texture_View_Type) {
    if #complete type == {
        case .SAMPLED;
            assert(t.usage_flags & .SAMPLED != 0);
            view.descriptor = alloc_descriptor(*d.resource_heap);
            desc := to_srv_desc(t);
            ID3D12Device_CreateShaderResourceView(d.device_10, t.resource, *desc, view.cpu_handle);

        case .STORAGE;
            assert(t.usage_flags & .STORAGE != 0);
            view.descriptor = alloc_descriptor(*d.resource_heap);
            desc := to_uav_desc(t);
            ID3D12Device_CreateUnorderedAccessView(d.device_10, t.resource, null, *desc, view.cpu_handle);
    }
}

deinit_texture_view :: (view: *Texture_View) {
    dealloc_descriptor(*view.descriptor);
    memset(view, 0, size_of(Texture_View));
}

init_render_view :: (d: *Device, t: *Texture, view: *Render_View) {
    if t.format == {
        case;
            view.descriptor = alloc_descriptor(*d.rtv_heap);
            desc := to_rtv_desc(t);
            ID3D12Device_CreateRenderTargetView(d.device_10, t.resource, *desc, view.cpu_handle);

        case .D32F;
            view.descriptor = alloc_descriptor(*d.dsv_heap);
            desc := to_dsv_desc(t);
            ID3D12Device_CreateDepthStencilView(d.device_10, t.resource, *desc, view.cpu_handle);
    }
}

deinit_render_view :: (view: *Render_View) {
    dealloc_descriptor(*view.descriptor);
    memset(view, 0, size_of(Render_View));
}

copy_buffer_to_buffer :: (encoder: *Command_Encoder, dst: *Buffer, dst_offset: u64, src: *Buffer, src_offset: u64, size: u64) {
    ID3D12GraphicsCommandList_CopyBufferRegion(encoder.list_7, dst.resource, dst_offset, src.resource, src_offset, size);
}

/*
Texture is quite a hassle.

Copying texture *must* be done through 'CopyTextureRegion', according to MSDN,
and one must specify 'D3D12_TEXTURE_COPY_LOCATION', which is a tagged 
union, for both source and destination resources. There are two tags: 
'SUBRESOURCE_INDEX' and 'PLACED_FOOTPRINT'.

Simple thing first. You just compute the destination texture's 
'SUBRESOURCE_INDEX' via 'D3D12CalcSubresource'.

'D3D12_PLACED_SUBRESOURCE_FOOTPRINT' consists of two fields: 'Offset' and 'Footprint'. 

'Offset' is just an offset in d3d12 resource buffer, and it should be aligned 
to D3D12_TEXTURE_DATA_PLACEMENT_ALIGNMENT, which is 512 bytes.

One must specify dimension (width, height, depth) and pitch in a 'Footprint'.
You know what? the pitch must be aligned to D3D12_TEXTURE_DATA_PITCH_ALIGNMENT.

One must specify "origin" of the destination in 'CopyTextureRegion', and 
it is represented as three unsigned ints. Understandable.

There's also an optional 'srcBox' parameter that specifies the source origin 
and the dimensions of both the source and destination.
*/
copy_buffer_to_texture :: (encoder:    *Command_Encoder, 
                           dst:        *Texture, 
                           src:        *Buffer, 
                           src_offset:  u32, 
                           src_pitch:   u32,
                           src_box:     Copy_Box,
                           mip:         u32, 
                           layer:       u32) {

    assert(src_pitch  % D3D12_TEXTURE_DATA_PITCH\   _ALIGNMENT == 0);
    assert(src_offset % D3D12_TEXTURE_DATA_PLACEMENT_ALIGNMENT == 0);

    width  := src_box.width;
    height := src_box.height;
    depth  := src_box.depth;

    if is_block_compressed(dst.format) {
        width  = cast(u32) align_forward(width,  4);
        height = cast(u32) align_forward(height, 4);
    }

    src_loc := D3D12_TEXTURE_COPY_LOCATION.{
        pResource = src.resource,
        Type      = .PLACED_FOOTPRINT,
        PlacedFootprint = .{
            Offset = src_offset,
            Footprint = .{
                Format   = to_dxgi_format(dst.format),
                Width    = width,
                Height   = height,
                Depth    = depth,
                RowPitch = src_pitch,
            }
        }
    };

    dst_loc := D3D12_TEXTURE_COPY_LOCATION.{
        pResource        = dst.resource,
        Type             = .SUBRESOURCE_INDEX,
        SubresourceIndex = D3D12CalcSubresource(mip, layer, 0, dst.mip_levels, dst.num_layers)
    };

    src_box_ := D3D12_BOX.{
        right  = width,
        bottom = height,
        back   = depth
    };

    ID3D12GraphicsCommandList_CopyTextureRegion(encoder.list_7, *dst_loc, src_box.x, src_box.y, src_box.z, *src_loc, *src_box_);
}

copy_texture_to_texture :: (encoder: *Command_Encoder, dst: *Texture, src: *Texture) {
    // @Todo
}

init_pipeline :: (device: Device, pipeline: *Pipeline, desc: Pipeline_Desc, key: string) -> bool {
    pipeline.type = desc.type;

    if #complete desc.type == {
        case .GRAPHICS;
            using desc.graphics;

            using pipeline_desc := D3D12_GRAPHICS_PIPELINE_STATE_DESC.{
                pRootSignature = device.global_root_signature,

                // No DS, HS, GS. They are failed experiments. No SO atm.
                VS.pShaderBytecode = vs.data,
                VS.BytecodeLength  = xx vs.size,

                PS.pShaderBytecode = ps.data,
                PS.BytecodeLength  = xx ps.size,

                InputLayout = .{null,0},
                PrimitiveTopologyType = .TRIANGLE,

                SampleDesc = .{1,0},

                Flags = .NONE,
            };

            // Color attachments
            {
                if num_color_attachments > MAX_COLOR_ATTACHMENTS {
                    log_error("number of color attachments must be less or equal than '%'.", MAX_COLOR_ATTACHMENTS);
                    return false;
                }

                NumRenderTargets = num_color_attachments;

                BlendState.AlphaToCoverageEnable  = .FALSE;
                BlendState.IndependentBlendEnable = .TRUE;
                SampleMask = 0xffff_ffff;

                n: int = num_color_attachments; // prevents underflow
                for 0..n-1 {
                    using a := color_attachments[it];
                    using b := color_attachments[it].blend;
                    using r := *BlendState.RenderTarget[it];

                    RTVFormats[it] = to_dxgi_format(format);

                    BlendEnable = ifx enabled then .TRUE else .FALSE;

                    if enabled {
                        SrcBlend       = to_d3d12_blend_factor(color_src);
                        DestBlend      = to_d3d12_blend_factor(color_dst);
                        BlendOp        = to_d3d12_blend_op(color_op);

                        SrcBlendAlpha  = to_d3d12_blend_factor(alpha_src);
                        DestBlendAlpha = to_d3d12_blend_factor(alpha_dst);
                        BlendOpAlpha   = to_d3d12_blend_op(alpha_op);
                    }

                    LogicOpEnable = .FALSE;
                    LogicOp = .NOOP;

                    RenderTargetWriteMask = cast(u8) D3D12_COLOR_WRITE_ENABLE.ALL;
                }
            }

            // Raster state
            {
                using RasterizerState;

                FillMode               = to_d3d12_fill_mode(fill_mode);
                CullMode               = ifx cull_mode == .NONE then  .NONE else .BACK;
                FrontCounterClockwise  = ifx cull_mode ==  .CCW then .FALSE else .TRUE;
                DepthBias              = 0;
                DepthBiasClamp         = 0;
                SlopeScaledDepthBias   = 0;
                DepthClipEnable        = ifx enable_depth_clip then .TRUE else .FALSE;
                MultisampleEnable      = .FALSE;
                AntialiasedLineEnable  = .FALSE;
                ForcedSampleCount      = 0;
                ConservativeRaster     = ifx conservative_raster then .ON else .OFF;
            }

            // Depth stencil
            {
                using DepthStencilState;

                DepthEnable = ifx depth_enabled then .TRUE else .FALSE;
                if depth_enabled {
                    DSVFormat      = to_dxgi_format(depth_format);
                    DepthWriteMask = .ALL;
                    DepthFunc      = to_d3d12_comparison_func(depth_compare);
                }
                StencilEnable = ifx stencil_enabled then .TRUE else .FALSE;
            }


            wide_key := cast(*s16) utf8_to_wide(key);
            hr := ID3D12PipelineLibrary_LoadGraphicsPipeline(device.pipeline_library, wide_key, *pipeline_desc, *uid(ID3D12PipelineState_UUID), xx *pipeline.state);
            if FAILED(hr) {
                hr = ID3D12Device_CreateGraphicsPipelineState(device.device_10, *pipeline_desc, *uid(ID3D12PipelineState_UUID), xx *pipeline.state);
                if FAILED(hr) {
                    log_error("Failed to create graphics pipeline state.");
                    return false;
                }

                hr = ID3D12PipelineLibrary_StorePipeline(device.pipeline_library, wide_key, pipeline.state);
                if FAILED(hr) {
                    log_error("Failed to store pipeline.");
                    return false;
                }
                log("Created pipeline '%'.", key);
            } else {
                log("Loaded pipeline '%' from the cache.", key);
            }


        case .COMPUTE;
            // @Todo
            assert(false, "Incomplete atm.");
    }

    return true;
}

deinit_pipeline :: (using pipeline: *Pipeline) {
    safe_release(*state);
    memset(pipeline, 0, size_of(Pipeline));
}

set_pipeline :: (using encoder: *Command_Encoder, pipeline: Pipeline) {
    if #complete pipeline.type == {
        case .GRAPHICS;
            ID3D12GraphicsCommandList_SetGraphicsRootSignature(list_7, device.global_root_signature);
            ID3D12GraphicsCommandList_IASetPrimitiveTopology(list_7, .TRIANGLELIST);

        case .COMPUTE;
            ID3D12GraphicsCommandList_SetComputeRootSignature(list_7, device.global_root_signature);
    }
    ID3D12GraphicsCommandList_SetPipelineState(list_7, pipeline.state);
}

serialize_pipeline_library :: (device: Device, allocator: Allocator) -> string {
    size := ID3D12PipelineLibrary_GetSerializedSize(device.pipeline_library);
    data := alloc(xx size,, allocator);

    if FAILED(ID3D12PipelineLibrary_Serialize(device.pipeline_library, data, size)) {
        log_error("Failed to serialize pipeline.");
        free(data,, allocator);
        return .{};
    }

    return .{xx size, data};
}

resource_barrier :: (encoder:  *Command_Encoder, 
                     resource: *Resource, 
                     after:     Resource_State, 
                     mip:       u32 = 0xffff_ffff, 
                     slice:     u32 = 0xffff_ffff) {

    if #complete resource.type == {
        case .BUFFER;
            // @Todo
            assert(false, "Not supported atm.");

        case .TEXTURE;
            texture := cast(*Texture) resource;

            barrier := D3D12_TEXTURE_BARRIER.{
                SyncBefore   = to_d3d12_barrier_sync(resource.state),
                SyncAfter    = to_d3d12_barrier_sync(after),
                AccessBefore = to_d3d12_barrier_access(resource.state),
                AccessAfter  = to_d3d12_barrier_access(after),
                LayoutBefore = to_d3d12_barrier_layout(resource.state),
                LayoutAfter  = to_d3d12_barrier_layout(after),
                pResource    = resource.resource,
                Flags        = .NONE
            };

            all_mips   := (mip   == 0xffff_ffff);
            all_slices := (slice == 0xffff_ffff);

            if all_mips && all_slices {
                barrier.Subresources.IndexOrFirstMipLevel = 0xffff_ffff;
            } else if !all_mips && !all_slices {
                barrier.Subresources.IndexOrFirstMipLevel = D3D12CalcSubresource(mip, slice, 0, texture.mip_levels, texture.num_layers);
            } else if all_mips {
                barrier.Subresources = .{0, texture.mip_levels, slice, 1, 0, 1};
            } else {
                barrier.Subresources = .{mip, 1, 0, texture.num_layers, 0, 1};
            }

            group := D3D12_BARRIER_GROUP.{
                Type             = .TEXTURE,
                NumBarriers      = 1,
                pTextureBarriers = *barrier
            };

            ID3D12GraphicsCommandList7_Barrier(encoder.list_7, 1, *group);

            resource.state = after;


        case .INVALID;
            assert(false, "Encountered invalid resource type.");
    }
}


//
// Render Pass
//
begin_render_pass :: (using encoder:     *Command_Encoder, 
                      color_attachments: [] Attachment, 
                      depth_attachment:     Attachment) {
    shared_bootstrap_(encoder, color_attachments);

    // @Incomplete: Only clearing depth at the moment. 
    dsv_handle := depth_attachment.view.cpu_handle;
    if depth_attachment.load_op == .CLEAR {
        using depth_attachment;
        ID3D12GraphicsCommandList_ClearDepthStencilView(list_7, dsv_handle, D3D12_CLEAR_FLAGS.DEPTH, depth, 0, 0, null);
    }

    ID3D12GraphicsCommandList_OMSetRenderTargets(list_7, xx color_attachments.count, rtv_handles.data, .FALSE, *dsv_handle);
}

begin_render_pass :: (using encoder:     *Command_Encoder, 
                      color_attachments: [] Attachment) {
    shared_bootstrap_(encoder, color_attachments);
    ID3D12GraphicsCommandList_OMSetRenderTargets(list_7, xx color_attachments.count, rtv_handles.data, .FALSE, null);
}

shared_bootstrap_ :: (using encoder:     *Command_Encoder, 
                      color_attachments: [] Attachment) #expand {
    // PIXBeginEvent(encoder.list_7, COLOR, CSTR);

    assert(color_attachments.count <= MAX_COLOR_ATTACHMENTS);

    `rtv_handles: [MAX_COLOR_ATTACHMENTS] D3D12_CPU_DESCRIPTOR_HANDLE;

    for color_attachments {
        rtv_handles[it_index] = it.view.cpu_handle;
        if it.load_op == .CLEAR {
            ID3D12GraphicsCommandList_ClearRenderTargetView(list_7, it.view.cpu_handle, *it.color, 0, null);
        }
    }
}

end_render_pass :: (encoder: *Command_Encoder) {
    // PIXEndEvent(encoder.list_7);
}




#scope_file


MAX_COLOR_ATTACHMENTS    :: 8;
MAX_32BIT_PUSH_CONSTANTS :: 32;
MAX_SURFACE_COUNT        :: 3;


#if DEBUG {
    d3d12_message_callback :: (category: D3D12_MESSAGE_CATEGORY, severity: D3D12_MESSAGE_SEVERITY, id: D3D12_MESSAGE_ID, description: *u8, user_data: *void) #c_call {
        device := cast(*Device) user_data;

        push_context device.ctx {
            msg := to_string(description);

            if #complete severity == {
                case .CORRUPTION; #through;
                case .ERROR;
                    log_error("%: %", id, msg);

                case .WARNING;
                    log("%: %", id, msg, flags=.WARNING);

                case .INFO;
                case .MESSAGE;
            }
        }
    }
}

release_resource :: (using r: *Resource) {
    safe_release(*resource);
    safe_release(*allocation);
}

safe_release :: (pptr: $T) {
    // @Robustness: my gut tells me I could check if it is a pointer or double pointer in Jai.
    if (pptr && pptr.*) {
        IUnknown_Release(pptr.*);
        pptr.* = null;
    }
}

to_d3d12_filter :: (filter: Texture_Filter, compare: bool) -> D3D12_FILTER {
    if #complete filter == {
        case .LINEAR;
            if compare then return .COMPARISON_MIN_MAG_MIP_LINEAR;
            else return .MIN_MAG_MIP_LINEAR;
        case .NEAREST;
            if compare then return .COMPARISON_MIN_MAG_MIP_POINT;
            else return .MIN_MAG_MIP_POINT;
    }
}

to_d3d12_address_mode :: (mode: Address_Mode) -> D3D12_TEXTURE_ADDRESS_MODE {
    if #complete mode == {
        case .REPEAT;  return .WRAP;
        case .MIRROR;  return .MIRROR;
        case .EDGE;    return .CLAMP;
    }
}

to_d3d12_comparison_func :: (op: Compare_Op) -> D3D12_COMPARISON_FUNC {
    if #complete op == {
        case .ALWAYS;        return .ALWAYS;
        case .NEVER;         return .NEVER;
        case .EQUAL;         return .EQUAL;
        case .NOT_EQUAL;     return .NOT_EQUAL;
        case .LESS;          return .LESS;
        case .LESS_EQUAL;    return .LESS_EQUAL;
        case .GREATER;       return .GREATER;
        case .GREATER_EQUAL; return .GREATER_EQUAL;
    }
}

to_d3d12_command_type :: (type: Command_Type) -> D3D12_COMMAND_LIST_TYPE {
    if #complete type == {
        case .GRAPHICS;  return .DIRECT;
        case .COMPUTE;   return .COMPUTE;
        case .TRANSFER;  return .COPY;
    }
}

to_d3d12_heap_type :: (type: Memory_Type) -> D3D12_HEAP_TYPE {
    if #complete type == {
        case .GPU_ONLY;  return .DEFAULT;
        case .UPLOAD;    return .UPLOAD;
        case .READBACK;  return .READBACK;
    }
}

to_d3d12_dimension :: (d: Dimension) -> D3D12_RESOURCE_DIMENSION {
    if #complete d == {
        case ._1D;       return .TEXTURE1D;
        case ._2D;       return .TEXTURE2D;
        case ._2D_ARRAY; return .TEXTURE2D;
        case ._3D;       return .TEXTURE3D;
        case .CUBE;      return .TEXTURE2D;
    }
}

to_d3d12_resource_flags :: (using usage: Usage_Flags) -> D3D12_RESOURCE_FLAGS {
    flags: D3D12_RESOURCE_FLAGS;
    if usage & .STORAGE                   flags |= .ALLOW_UNORDERED_ACCESS;
    if usage & .COLOR_ATTACHMENT          flags |= .ALLOW_RENDER_TARGET;
    if usage & .DEPTH_STENCIL_ATTACHMENT  flags |= .ALLOW_DEPTH_STENCIL;
    return flags;
}

to_dxgi_format :: (format: Format) -> DXGI_FORMAT {
    if #complete format == {
        case .UNDEFINED;           return .UNKNOWN;       

        case .R8_UNORM;            return .R8_UNORM;                                      
        case .RG8_UNORM;           return .R8G8_UNORM;                       
        case .RGBA8_UNORM;         return .R8G8B8A8_UNORM;                       
        case .BGRA8_UNORM;         return .B8G8R8A8_UNORM;                       
        case .RGBA8_UNORM_SRGB;    return .R8G8B8A8_UNORM_SRGB;                        
        case .BGRA8_UNORM_SRGB;    return .B8G8R8A8_UNORM_SRGB;                        

        case .R16_UNORM;           return .R16_UNORM;                       
        case .RG16_UNORM;          return .R16G16_UNORM;                       
        case .RGBA16_UNORM;        return .R16G16B16A16_UNORM;                       

        case .R16F;                return .R16_FLOAT;
        case .RG16F;               return .R16G16_FLOAT;
        case .RGBA16F;             return .R16G16B16A16_FLOAT;

        case .R32F;                return .R32_FLOAT;
        case .RG32F;               return .R32G32_FLOAT;
        case .RGBA32F;             return .R32G32B32A32_FLOAT;

        case .D32F;                return .D32_FLOAT;

        case .BC1_UNORM;           return .BC1_UNORM;                       
        case .BC1_UNORM_SRGB;      return .BC1_UNORM_SRGB;                       
        case .BC3_UNORM;           return .BC3_UNORM;                       
        case .BC3_UNORM_SRGB;      return .BC3_UNORM_SRGB;                       
        case .BC4_UNORM;           return .BC4_UNORM;                       
        case .BC5_UNORM;           return .BC5_UNORM;                       
        case .BC6H_UFLOAT;         return .BC6H_UF16;                       
        case .BC7_UNORM;           return .BC7_UNORM;                       
        case .BC7_UNORM_SRGB;      return .BC7_UNORM_SRGB;                       
    }
}

to_d3d12_blend_factor :: (factor: Blend_Factor) -> D3D12_BLEND {
    if #complete factor == {
        case .ZERO;                 return .ZERO;
        case .ONE;                  return .ONE;

        case .SRC_COLOR;            return .SRC_COLOR;
        case .ONE_MINUS_SRC_COLOR;  return .INV_SRC_COLOR;  
        case .DST_COLOR;            return .DEST_COLOR;              
        case .ONE_MINUS_DST_COLOR;  return .INV_DEST_COLOR;  

        case .SRC_ALPHA;            return .SRC_ALPHA;
        case .ONE_MINUS_SRC_ALPHA;  return .INV_SRC_ALPHA;
        case .DST_ALPHA;            return .DEST_ALPHA;
        case .ONE_MINUS_DST_ALPHA;  return .INV_DEST_ALPHA;    
    }
}

to_d3d12_blend_op :: (op: Blend_Op) -> D3D12_BLEND_OP {
    if #complete op == {
        case .ADD;     return .ADD;
        case .SUB;     return .SUBTRACT;
        case .REV_SUB; return .REV_SUBTRACT;
        case .MIN;     return .MIN;
        case .MAX;     return .MAX;
    }
}

to_d3d12_fill_mode :: (mode: Fill_Mode) -> D3D12_FILL_MODE {
    if #complete mode == {
        case .SOLID;     return .SOLID;
        case .WIREFRAME; return .WIREFRAME;
    }
}

to_d3d12_barrier_sync :: (state: Resource_State) -> D3D12_BARRIER_SYNC {
    if state == {
        case .COMMON;
            return .ALL;

        case .VERTEX_AND_CONSTANT_BUFFER;
            return .ALL_SHADING;

        case .INDEX_BUFFER;
            return .INDEX_INPUT;

        case .RENDER_TARGET;
            return .RENDER_TARGET;

        case .UNORDERED_ACCESS;
            return .ALL_SHADING;

        case .DEPTH_WRITE; #through;
        case .DEPTH_READ;
            return .DEPTH_STENCIL;

        case .NON_PIXEL_SHADER_RESOURCE;
            return .NON_PIXEL_SHADING;

        case .PIXEL_SHADER_RESOURCE;
            return .PIXEL_SHADING;

        case .INDIRECT_ARGUMENT;
            return .EXECUTE_INDIRECT;

        case .COPY_DEST; #through;
        case .COPY_SOURCE;
            return .COPY;

        case .RAYTRACING_ACCELERATION_STRUCTURE;
            return .RAYTRACING | .BUILD_RAYTRACING_ACCELERATION_STRUCTURE | .COPY_RAYTRACING_ACCELERATION_STRUCTURE;

        case .GENERIC_READ;
            return .ALL_SHADING | .INDEX_INPUT | .EXECUTE_INDIRECT | .COPY;

        case .ALL_SHADER_RESOURCE;
            return .ALL_SHADING;

        case .PRESENT;
            return .ALL;

        case;
            return .ALL;
    }
}

to_d3d12_barrier_access :: (state: Resource_State) -> D3D12_BARRIER_ACCESS { 
    if state == {
        case .COMMON;
            return .COMMON;

        case .VERTEX_AND_CONSTANT_BUFFER;
            return .VERTEX_BUFFER | .CONSTANT_BUFFER;

        case .INDEX_BUFFER;
            return .INDEX_BUFFER;

        case .RENDER_TARGET;
            return .RENDER_TARGET;

        case .UNORDERED_ACCESS;
            return .UNORDERED_ACCESS;

        case .DEPTH_WRITE;
            return .DEPTH_STENCIL_WRITE;

        case .DEPTH_READ;
            return .DEPTH_STENCIL_READ;

        case .NON_PIXEL_SHADER_RESOURCE; #through;
        case .PIXEL_SHADER_RESOURCE; #through;
        case .ALL_SHADER_RESOURCE;
            return .SHADER_RESOURCE;

        case .INDIRECT_ARGUMENT;
            return .INDIRECT_ARGUMENT;

        case .COPY_DEST;
            return .COPY_DEST;

        case .COPY_SOURCE;
            return .COPY_SOURCE;

        case .RAYTRACING_ACCELERATION_STRUCTURE;
            return .RAYTRACING_ACCELERATION_STRUCTURE_READ | .RAYTRACING_ACCELERATION_STRUCTURE_WRITE;

        case .GENERIC_READ;
            return .VERTEX_BUFFER | .CONSTANT_BUFFER | .INDEX_BUFFER | .SHADER_RESOURCE | .INDIRECT_ARGUMENT | .COPY_SOURCE;

        case .PRESENT;
            return .COMMON;

        case;
            return .COMMON;
    }
}

to_d3d12_barrier_layout :: (state: Resource_State) -> D3D12_BARRIER_LAYOUT {
    if state == {
        case .COMMON;
            return .COMMON;

        case .RENDER_TARGET;
            return .RENDER_TARGET;

        case .UNORDERED_ACCESS;
            return .UNORDERED_ACCESS;

        case .DEPTH_WRITE;
            return .DEPTH_STENCIL_WRITE;

        case .DEPTH_READ;
            return .DEPTH_STENCIL_READ;

        case .NON_PIXEL_SHADER_RESOURCE; #through;
        case .PIXEL_SHADER_RESOURCE; #through;
        case .ALL_SHADER_RESOURCE;
            return .SHADER_RESOURCE;

        case .COPY_DEST;
            return .COPY_DEST;

        case .COPY_SOURCE;
            return .COPY_SOURCE;

        case .GENERIC_READ;
            return .GENERIC_READ;

        case .PRESENT;
            return .PRESENT;

        case;
            return .COMMON;
    }
}

to_srv_desc :: (using texture: *Texture) -> D3D12_SHADER_RESOURCE_VIEW_DESC {
    using result := D3D12_SHADER_RESOURCE_VIEW_DESC.{
        Format                  = to_dxgi_format(texture.format),
        Shader4ComponentMapping = cast(u32) D3D12_DEFAULT_SHADER_4_COMPONENT_MAPPING(),
    };

    if #complete dimension == {
        case ._1D;
            ViewDimension = .TEXTURE1D;
            Texture1D = .{
                MostDetailedMip = 0,
                MipLevels       = mip_levels,
            };
        case ._2D; 
            ViewDimension = .TEXTURE2D;
            Texture2D = .{
                MostDetailedMip = 0,
                MipLevels       = mip_levels,
            };
        case ._2D_ARRAY;
            ViewDimension = .TEXTURE2DARRAY;
            Texture2DArray = .{
                MostDetailedMip = 0,
                MipLevels       = mip_levels,
                FirstArraySlice = 0,
                ArraySize       = num_layers,
            };
        case ._3D;
            ViewDimension = .TEXTURE3D;
            Texture3D = .{
                MostDetailedMip = 0,
                MipLevels       = mip_levels
            };
        case .CUBE;
            ViewDimension = .TEXTURECUBE;
            TextureCube = .{
                MostDetailedMip = 0,
                MipLevels       = mip_levels
            };
    }

    return result;
}

to_uav_desc :: (using texture: *Texture) -> D3D12_UNORDERED_ACCESS_VIEW_DESC {
    using result := D3D12_UNORDERED_ACCESS_VIEW_DESC.{
        Format = to_dxgi_format(texture.format),
    };

    if #complete dimension == {
        case ._1D;
            ViewDimension = .TEXTURE1D;
            Texture1D = .{
                MipSlice = 0
            };

        case ._2D; 
            ViewDimension = .TEXTURE2D;
            Texture2D = .{
                MipSlice   = 0,
                PlaneSlice = 0
            };

        case ._2D_ARRAY; #through;
        case .CUBE;
            ViewDimension = .TEXTURE2DARRAY;
            Texture2DArray = .{
                MipSlice        = 0,
                FirstArraySlice = 0,
                ArraySize       = num_layers,
                PlaneSlice      = 0,
            };

        case ._3D;
            // @Study: Unsure of WSlice and WSize.
            ViewDimension = .TEXTURE3D;
            Texture3D = .{
                MipSlice    = 0,
                FirstWSlice = 0,
                WSize       = num_layers
            };
    }

    return result;
}

to_rtv_desc :: (using texture: *Texture) -> D3D12_RENDER_TARGET_VIEW_DESC {
    using result := D3D12_RENDER_TARGET_VIEW_DESC.{
        Format = to_dxgi_format(texture.format),
    };

    if #complete dimension == {
        case ._1D;
            ViewDimension = .TEXTURE1D;
            Texture1D = .{
                MipSlice = 0
            };

        case ._2D; 
            ViewDimension = .TEXTURE2D;
            Texture2D = .{
                MipSlice   = 0,
                PlaneSlice = 0
            };

        case ._2D_ARRAY; #through;
        case .CUBE;
            ViewDimension = .TEXTURE2DARRAY;
            Texture2DArray = .{
                MipSlice        = 0,
                FirstArraySlice = 0,
                ArraySize       = num_layers,
                PlaneSlice      = 0
            };

        case ._3D;
            // @Study: Unsure of WSlice and WSize.
            ViewDimension = .TEXTURE3D;
            Texture3D = .{
                MipSlice    = 0,
                FirstWSlice = 0,
                WSize       = num_layers
            };
    }

    return result;
}

to_dsv_desc :: (using texture: *Texture) -> D3D12_DEPTH_STENCIL_VIEW_DESC {
    using result := D3D12_DEPTH_STENCIL_VIEW_DESC.{
        Format = to_dxgi_format(texture.format),
    };

    if #complete dimension == {
        case ._1D;
            ViewDimension = .TEXTURE1D;
            Texture1D = .{
                MipSlice = 0
            };

        case ._2D; 
            ViewDimension = .TEXTURE2D;
            Texture2D = .{
                MipSlice   = 0,
            };

        case ._2D_ARRAY;
            ViewDimension = .TEXTURE2DARRAY;
            Texture2DArray = .{
                MipSlice        = 0,
                FirstArraySlice = 0,
                ArraySize       = num_layers
            };

        case .CUBE; #through;
        case ._3D;
            assert(false, "Invalid texture view type for depth stencil target.");
    }

    return result;
}

init_command_queue :: (device: *Device, queue: *Command_Queue, type: D3D12_COMMAND_LIST_TYPE) -> bool {
    desc: D3D12_COMMAND_QUEUE_DESC = .{
        Type     = type,
        Priority = xx D3D12_COMMAND_QUEUE_PRIORITY.NORMAL,
    };

    hr := ID3D12Device_CreateCommandQueue(device.device_0, *desc, *uid(ID3D12CommandQueue_UUID), xx *queue.queue_0);
    if FAILED(hr) {
        log_error("Failed to create command queue.");
        return false;
    }

    queue.type = type;

    return true;
}

deinit_command_queue :: (using queue: *Command_Queue) {
    IUnknown_Release(xx queue_0);
    queue_0 = null;
}

init_descriptor_heap :: (device: *Device, 
                         heap:   *Descriptor_Heap,
                         type:    D3D12_DESCRIPTOR_HEAP_TYPE, 
                         count:   int) -> bool {
    heap.type = type;

    remember_allocators(heap,, device.allocator);

    flags: D3D12_DESCRIPTOR_HEAP_FLAGS = .NONE;

    if is_shader_visible(type)  flags = .SHADER_VISIBLE;

    heap.allocated = align_forward(count, 64);

    heap_desc : D3D12_DESCRIPTOR_HEAP_DESC = .{
        Type           = type,
        NumDescriptors = cast(u32) heap.allocated,
        Flags          = flags,
    };

    hr := ID3D12Device_CreateDescriptorHeap(device.device_0, *heap_desc, *uid(ID3D12DescriptorHeap_UUID), xx *heap.heap_0);
    if FAILED(hr) {
        log_error("ID3D12Device_CreateDescriptorHeap failed.");
        return false;
    }

    // Get base CPU and GPU handle.
    heap.base_cpu_handle = ID3D12DescriptorHeap_GetCPUDescriptorHandleForHeapStart(heap.heap_0);
    if flags & .SHADER_VISIBLE {
        heap.base_gpu_handle = ID3D12DescriptorHeap_GetGPUDescriptorHandleForHeapStart(heap.heap_0);
    }

    // Get descriptor size.
    heap.descriptor_size = ID3D12Device_GetDescriptorHandleIncrementSize(device.device_0, type);


    // Make a free list
    {
        node_count := heap.allocated / 64;
        sz := size_of(u64) * node_count;

        heap.node_count = node_count;
        heap.free_list  = alloc(sz,, heap.allocator);

        memset(heap.free_list, 0xff, sz); // fill with 1s
    }

    return true;
}

deinit_descriptor_heap :: (using heap: *Descriptor_Heap) {
    safe_release(*heap_0);
    free(free_list,, allocator);
    memset(heap, 0, size_of(Descriptor_Heap));
}

is_shader_visible :: (type: D3D12_DESCRIPTOR_HEAP_TYPE) -> bool {
    return type == .CBV_SRV_UAV || type == .SAMPLER;
}

// From d3dx12.h
D3D12CalcSubresource :: (MipSlice: u32, ArraySlice: u32, PlaneSlice: u32, MipLevels: u32, ArraySize: u32) -> u32 {
    return MipSlice + ArraySlice * MipLevels + PlaneSlice * MipLevels * ArraySize;
}

#import "Windows";
#import "Windows_Utf8";
#import "d3d_compiler";
#import "ThirdParty/DXGI";
#import "ThirdParty/D3D12";
#load   "D3D12MemoryAllocator/bindings.jai";
