# Native Zig build

Requires Zig 0.17.1, glslang and Python 3. Build the x86-64 Windows D3D11 and DXGI DLLs directly.

    zig build --release=fast -j4
    zig fmt --check build.zig build.zig.zon build/

Zig compiles C and C++, generates shader headers, compiles Windows resources, applies DLL exports and links the DLLs. Meson and Ninja are not invoked. Vulkan-Headers, SPIRV-Headers, DXBC-SPIRV and libdisplay-info use exact revisions and content hashes in build.zig.zon. Their Git submodules are not needed by this build.

The shader compiler and monitor-name table generator remain code generators. Pass -Dpnp-ids=/path/to/pnp.ids to include monitor vendor names from hwdata. Otherwise the upstream generator emits its valid empty lookup table. Review build/sources.zig and build/shaders.zig on rebases.

Outputs are zig-out/bin/d3d11.dll and dxgi.dll with corresponding debug and import files. Zig supplies the C++ runtime. Only x86-64 D3D11/DXGI has been validated. Other API DLLs and architectures remain outside this native build.

The native pair passed D3D11 shader rendering and 180 presentations on Wine's Wayland driver with the Zig-built Wine Unix components. This is offline validation. No installed Steam runtime was replaced.
