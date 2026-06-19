#usr/bin/env bash

FLAGS=(-use-separate-modules -show-timings -out:bin/blocks -collection:libs=libs -extra-linker-flags="-lvulkan")

pushd () {
    command pushd "$@" > /dev/null || return
}

popd () {
    command popd > /dev/null || return
}

function compile_shaders () {
    echo "Compiling shaders"
    pushd shaders || return
    ./compile.sh
    popd || return
}

compile_shaders

if [[ "$1" == "debug" ]]
then
    echo "Building in debug mode"
    odin build ./src -debug -o:none "${FLAGS[@]}"
else
    echo "Building in release mode"
    odin build ./src -o:speed -disable-assert -no-bounds-check "${FLAGS[@]}"
fi

