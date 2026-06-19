package vulkraft

import "core:log"
_ :: log

import glm "core:math/linalg/glsl"

Camera :: struct {
	position, direction, up: glm.vec3,
	fov, yaw, pitch:         f32,
	view, proj:              glm.mat4,
	speed, sensitivity:      f32,
	near, far:               f32,
}

camera_init :: proc(c: ^Camera) {
	c.yaw = 0
	c.pitch = 0

	c.direction = {0, 0, 1}
	c.up = {0, 1, 0}

	c.fov = 60

	c.sensitivity = 0.08
	c.speed = 60

	c.near = 0.1
    c.far = 1000
}

camera_rotate :: proc(c: ^Camera, x, y: f32) {
	c.yaw += x * c.sensitivity
	c.pitch += y * c.sensitivity
	c.pitch = clamp(c.pitch, -89, 89)
}

camera_update_direction :: proc(c: ^Camera) {
	f: glm.vec3
	f.x = glm.cos(glm.radians(c.pitch)) * glm.sin(glm.radians(c.yaw))
	f.y = glm.sin(glm.radians(c.pitch))
	f.z = glm.cos(glm.radians(c.pitch)) * glm.cos(glm.radians(c.yaw))
	c.direction = glm.normalize(f)
}

camera_update_proj :: proc(c: ^Camera, aspect: f32) {
	perspective :: proc(fov, aspect, near, far: f32) -> (m: glm.mat4) {
		f := 1 / glm.tan(0.5 * fov)
		m[0, 0] = f / aspect
		m[1, 1] = -f
        m[2, 2] = near / (far - near)
		m[2, 3] = (far * near) / (far - near)
		m[3, 2] = -1
		return
	}

	c.proj = perspective(glm.radians(c.fov), aspect, c.near, c.far)
}

camera_update_view :: proc(c: ^Camera) {
	look_at :: proc(eye, center, up: glm.vec3) -> (m: glm.mat4) {
		f := glm.normalize(center - eye)
		r := glm.normalize(glm.cross(up, f))
		u := glm.cross(f, r)
		m[0] = {r.x, u.x, f.x, 0}
		m[1] = {r.y, u.y, f.y, 0}
		m[2] = {r.z, u.z, f.z, 0}
		m[3] = {-glm.dot(r, eye), -glm.dot(u, eye), -glm.dot(f, eye), 1}
		return
	}

	c.view = look_at(c.position, c.position + c.direction, c.up)
}

camera_move_forward :: proc(c: ^Camera, delta: f32) {
	c.position -= c.speed * delta * glm.normalize(c.direction * {1, 0, 1})
}

camera_move_backward :: proc(c: ^Camera, delta: f32) {
	c.position += c.speed * delta * glm.normalize(c.direction * {1, 0, 1})
}

camera_move_left :: proc(c: ^Camera, delta: f32) {
	c.position += c.speed * delta * glm.normalize(glm.cross(c.direction, c.up))
}

camera_move_right :: proc(c: ^Camera, delta: f32) {
	c.position -= c.speed * delta * glm.normalize(glm.cross(c.direction, c.up))
}

camera_move_up :: proc(c: ^Camera, delta: f32) {
	c.position += c.speed * delta * c.up
}

camera_move_down :: proc(c: ^Camera, delta: f32) {
	c.position -= c.speed * delta * c.up
}
