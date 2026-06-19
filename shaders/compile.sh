#!/usr/bin/env bash

for shader in ./*vert.glsl; do
  name=$(basename "$shader" .glsl)
  glslc -fshader-stage=vert "$shader" -o "$name.spv"
done

for shader in ./*frag.glsl; do
  name=$(basename "$shader" .glsl)
  glslc -fshader-stage=frag "$shader" -o "$name.spv"
done
