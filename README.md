# minizip External Build (Windows)

Standalone CMake formula for building classic `minizip` (from zlib 1.3.1 `contrib/minizip`) as a shared library on Windows using the `external_build.txt` scheme, modeled after `port/external_build/openssl` and `port/external_build/ffmpeg`.

Legacy repository contents (ca2 vcxproj with Terry Thorsen-era unzip/ioapi/crypt sources) are preserved under `_collection/`.

Outputs are normalized to the package name: `minizip.dll`, `minizip.lib` (MSVC) / `libminizip.dll.a` (MinGW) and `minizip.pdb` (MSVC Debug).

## Presets

- `windows-debug` / `windows-release`: Recent Windows (MSVC, Ninja)
- `xp-debug` / `xp-release`: Windows XP / ReactOS (`__REACTOS__=ON`, 32-bit MinGW MSVCRT)

## Layout

- Downloads: `<project_root>/../operating_system/external_build/.downloads/minizip`
- Verified source: `<project_root>/../operating_system/external_build/minizip`
- Build tree: `<project_root>/../operating_system/external_build/.build/minizip/<toolchain>/<architecture>/<configuration>`
- Staged outputs: `<project_root>/../operating_system/storage-windows/<architecture>/<configuration>/{include,library,binary}`

## Usage

```powershell
cmake --preset windows-debug
cmake --build --preset windows-debug
```

Or via `application_build_helper`:

```powershell
application_build_helper --build port/base/minizip x64 Debug
```

## Dependencies

Requires `port/base/zlib` staged in `storage-windows/<architecture>/<configuration>` (links `zlib.lib` / `zlib.dll`). Headers are staged under `include/minizip/`.

