package vulkraft

import "core:log"
_ :: log

import "core:container/queue"
import "core:mem"
import "core:sync"
import "core:thread"
import "core:time"

Work_Proc :: #type proc(wq: ^Work_Queue, chunk: ^Chunk)

Work_Queue :: struct {
	workers:  [12]^thread.Thread,
	queues:   [Work_Type]queue.Queue(^Chunk),
	procs:    [Work_Type]Work_Proc,
	mutex:    sync.Mutex,
	cond:     sync.Cond,
	cmd_mutex: sync.Mutex,
	barrier:  sync.Barrier,
	active:   int,
	exit:     bool,
}

Work_Data :: struct {
	work_queue: ^Work_Queue,
	num:        int,
}

Work_Type :: enum {
	Generate,
	Mesh,
}

work_queue_create :: proc(wq: ^Work_Queue, alloc: mem.Allocator) {
	for &q in wq.queues {
		queue.init(&q, allocator = alloc)
	}

	wq.procs[.Generate] = proc(wq: ^Work_Queue, chunk: ^Chunk) {
		chunk_generate(chunk)
	}
	wq.procs[.Mesh] = proc(wq: ^Work_Queue, chunk: ^Chunk) {
		chunk_mesh(chunk)
		if sync.guard(&wq.cmd_mutex) {
			chunk_load_buffers(chunk)
		}
	}

	sync.barrier_init(&wq.barrier, len(wq.workers))

	for &t, i in g_world.work_queue.workers {
		t = thread.create_and_start_with_poly_data(
			Work_Data{&g_world.work_queue, i},
			work_queue_thread_proc,
			init_context = context,
		)
	}
}


work_queue_append :: proc(wq: ^Work_Queue, type: Work_Type, chunk: ^Chunk) {
	if sync.guard(&wq.mutex) {
		queue.append(&wq.queues[type], chunk)
	}
}

// Notify workers to start doing work.
work_queue_start_work :: proc(wq: ^Work_Queue) {
	if sync.guard(&wq.mutex) {
		sync.broadcast(&wq.cond)
	}
}

// Check if all queues are empty.
work_queue_queues_empty :: proc(wq: ^Work_Queue) -> bool {
	for q in wq.queues {
		if queue.len(q) > 0 {
			return false
		}
	}
	return true
}

work_queue_idle :: proc(wq: ^Work_Queue) -> bool {
	if !work_queue_queues_empty(wq) {
		return false
	}

    return wq.active == 0
}

// Busy wait until all work is finished. Do not call this in the game loop!
work_queue_busy_wait_idle :: proc(wq: ^Work_Queue) {
	for {
		if work_queue_idle(wq) {
			return
		}
		time.sleep(time.Millisecond)
	}
}

// Exit workers gracefully. Allocated resources must be freed with the allocator passed to create.
work_queue_destroy :: proc(wq: ^Work_Queue) {
	if sync.guard(&wq.mutex) {
		g_world.work_queue.exit = true
		sync.broadcast(&wq.cond)
	}

	for &t in wq.workers {
		thread.join(t)
		thread.destroy(t)
	}
}

work_queue_thread_proc :: proc(data: Work_Data) {
	work :: proc(wq: ^Work_Queue, type: Work_Type) {
		for {
			all_queued: bool
			chunk: ^Chunk

			if sync.guard(&wq.mutex) {
				if queue.len(wq.queues[type]) > 0 {
					chunk = queue.pop_front(&wq.queues[type])
				} else {
					all_queued = true
				}
			}

			if !all_queued {
				wq.procs[type](wq, chunk)
			} else {
				// there is no task left for this thread
				return
			}
		}
	}

	wq := data.work_queue
	loop: for {
		if sync.guard(&wq.mutex) {
			// wait for work to become available
			for !wq.exit && work_queue_queues_empty(wq) {
				sync.wait(&wq.cond, &wq.mutex)
			}
		}

		if wq.exit {
			break loop
		}

        sync.atomic_add(&wq.active, 1)

		// wait for all workers to be ready
		sync.barrier_wait(&wq.barrier)
		work(wq, .Generate)

		// only start producing meshes once we are sure that all neighbouring chunks have data
		sync.barrier_wait(&wq.barrier)

		work(wq, .Mesh)

        sync.atomic_sub(&wq.active, 1)
	}
}
