{
  description = "Trying to make a minecraft clone with Odin and Vulkan";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = {
    nixpkgs,
    flake-utils,
    ...
  }:
    flake-utils.lib.eachDefaultSystem (
      system: let
        pkgs = nixpkgs.legacyPackages.${system};
      in {
        devShells = {
          default =
            pkgs.mkShell.override {
              stdenv = pkgs.clangStdenv;
            } {
              packages = with pkgs; [
                premake5
                odin
                libcxx
                ols
                pkg-config
                cmake
                shaderc
                glfw
                vulkan-headers
                vulkan-loader
                vulkan-validation-layers
                vulkan-memory-allocator
              ];
            };
        };
      }
    );
}
