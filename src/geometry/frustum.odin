package geometry

import glm "core:math/linalg/glsl"

Plane :: struct {
    normal: glm.vec3,
    distance: f32,
}

plane_normalize :: proc(plane: Plane) -> Plane {
    l := glm.length(plane.normal)
    return {
        plane.normal / l,
        plane.distance / l,
    }
}

plane_signed_distance :: proc(plane: Plane, pos: glm.vec3) -> f32 {
    return glm.dot(plane.normal, pos) + plane.distance
}

Frustum :: distinct [6]Plane

frustum_make :: proc(mvp: glm.mat4) -> (frustum: Frustum) {
    left := mvp[3] + mvp[0]
    frustum[0] = {glm.vec3(left.xyz), left.w}

    right := mvp[3] - mvp[0]
    frustum[1] = {glm.vec3(right.xyz), right.w}

    top := mvp[3] + mvp[1]
    frustum[2] = {glm.vec3(top.xyz), top.w}

    bottom := mvp[3] - mvp[1]
    frustum[3] = {glm.vec3(bottom.xyz), bottom.w}

    near := mvp[3] + mvp[2]
    frustum[4] = {glm.vec3(near.xyz), near.w}

    far := mvp[3] - mvp[2]
    frustum[5] = {glm.vec3(far.xyz), far.w}

    for &plane in frustum {
        plane = plane_normalize(plane)
    }

    return
}

Aabb :: struct {
    min, max: glm.vec3,
}

aabb_outside_plane :: proc(aabb: Aabb, plane: Plane) -> bool {
    pos, neg := aabb.min, aabb.max

    if plane.normal.x >= 0 {
        pos.x, neg.x = neg.x, pos.x
    }

    if plane.normal.y >= 0 {
        pos.y, neg.y = neg.y, pos.y
    }

    if plane.normal.z >= 0 {
        pos.z, neg.z = neg.z, pos.z
    }

    if plane_signed_distance(plane, pos)  < 0 {
        return true
    }

    return false
}

frustum_test_aabb :: proc(frustum: Frustum, aabb: Aabb) -> bool {
    for plane in frustum {
        if aabb_outside_plane(aabb, plane) {
            return false
        }
    }
    return true
}
