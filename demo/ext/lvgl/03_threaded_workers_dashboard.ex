-- Demo 03: Multi-threaded worker dashboard using Layer 1 (ui_*) + std/thread.e.
-- Workers NEVER touch LVGL directly; they send messages via ui_post(chan, msg)
-- which safely wakes the main UI thread.
--
-- Run: eui demo/ext/lvgl/03_threaded_workers_dashboard.ex
-- Headless CI: SDL_VIDEODRIVER=dummy EULVGL_DEMO_FRAMES=20 eui demo/ext/lvgl/03_threaded_workers_dashboard.ex

include std/get.e
include std/os.e
include std/thread.e
include ext/lvgl/lvgl.e

function demo_max_frames()
	object env = getenv("EULVGL_DEMO_FRAMES")
	if sequence(env) and length(env) > 0 then
		sequence v = value(env)
		if v[1] = GET_SUCCESS and v[2] > 0 then
			return floor(v[2])
		end if
	end if
	return 0
end function

constant NUM_WORKERS = 3
sequence g_bars = repeat(0, NUM_WORKERS)
sequence g_lbls = repeat(0, NUM_WORKERS)
integer g_lbl_total = 0
integer g_total_msgs = 0

procedure on_worker_msg(object msg)
	if not sequence(msg) or length(msg) != 2 then
		return
	end if
	integer wid = msg[1]
	integer pct = msg[2]
	if wid >= 1 and wid <= NUM_WORKERS then
		g_total_msgs += 1
		ui_set_value(g_bars[wid], pct)
		ui_set_text(g_lbls[wid], sprintf("Worker #%d — %d%% complete", {wid, pct}))
		ui_set_text(g_lbl_total, sprintf("Total updates received: %d", {g_total_msgs}))
	end if
end procedure

procedure worker_task(integer wid, atom ch_ui, atom stop_flag)
	integer pct = 0
	for step = 1 to 10 do
		if shared_get(stop_flag) != 0 then
			exit
		end if
		pct = step * 10
		if ui_post(ch_ui, {wid, pct}) != CHAN_OK then
			exit
		end if
		sleep(0.02 * wid)
	end for
end procedure

integer win = ui_window("Threaded Workers Dashboard", 640, 420)
ui_title(win, "Worker Telemetry (Main Thread Owns UI)")
g_lbl_total = ui_label(win, "Total updates received: 0", 14, COLOR_MUTED)

for i = 1 to NUM_WORKERS do
	integer card = ui_card(win, 12, 6)
	g_lbls[i] = ui_label(card, sprintf("Worker #%d — waiting...", {i}))
	g_bars[i] = ui_progress(card, 0, 100)
end for

atom ch_ui = chan_create(64)
atom stop_flag = shared_create(0)
sequence threads = {}

for i = 1 to NUM_WORKERS do
	threads = append(threads, thread_create(routine_id("worker_task"), {i, ch_ui, stop_flag}, 1))
end for

integer max_f = demo_max_frames()
if max_f = 0 then
	ui_run(ch_ui, routine_id("on_worker_msg"))
else
	ui_run(ch_ui, routine_id("on_worker_msg"), max_f)
end if

-- Clean shutdown: signal workers, close channel, join all workers.
shared_set(stop_flag, 1)
chan_close(ch_ui)
for i = 1 to length(threads) do
	{} = thread_join(threads[i])
end for
chan_destroy(ch_ui)
shared_destroy(stop_flag)
printf(1, "Dashboard closed cleanly (%d worker updates processed).\n", {g_total_msgs})
