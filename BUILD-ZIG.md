# Zig build interface

Requires Zig 0.17.1, Meson, Ninja and the project's existing cross compiler and shader tools. This stage keeps Meson underneath the Zig entry point.

```sh
zig build configure -Dcross-file=build-win64.txt -Dconfigure-arg=-Dbuildtype=release
zig build -Djobs=4
zig build test
zig build install --prefix ./zig-out
```

Use -Dbuild-dir to choose an existing out-of-tree build. Configuration is explicit. Repeat -Dconfigure-arg for Meson setup options. Cross compilation still requires the pinned headers, nested projects and shader tools from the existing DXVK build. Meson install stages under Zig's installation prefix as a DESTDIR.

Validated build graph configuration with zig build -h. Windows DLL compilation through this adapter remains unverified. Native Zig migration still needs the DXBC-SPIRV library, shader code generation, DLL exports, headers and both supported architectures.
