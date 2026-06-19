# vulkraft

A high-performance barebones voxel renderer inspired by Minecraft, built with [Odin](https://odin-lang.org/) and Vulkan. Features perlin noise world generation, chunk-based rendering with block types, and a Dear ImGui debug overlay.

![screenshot](screenshot.png)

### Building (Nix devshell)

```bash
nix develop

./build.sh        # release
./build.sh debug  # debug
```
