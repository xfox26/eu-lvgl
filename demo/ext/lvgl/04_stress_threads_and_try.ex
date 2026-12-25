-- Demo 04: Stress test combining concurrent worker threads, std/try.e error
-- handling (try_call), channel backpressure (lvgl_try_post), and safe shutdown
-- (RISK-061).
--
-- Run: eui demo/ext/lvgl/04_stress_threads_and_try.ex
-- Headless CI: SDL_VIDEODRIVER=dummy EULVGL_DEMO_FRAMES=15 eui demo/ext/lvgl/04_stress_threads_and_try.ex

include std/error.e
include std/get.e
include std/thread.e
include std/try.e
include ext/lvgl/lvgl.e

function demo_max_frames()
	object env = getenv("EULVGL_DEMO_FRAMES")
	if sequence(env) and length(env) > 0 then
		sequence v = value(env)
		if v[1] = GET_SUCCESS and v[2] > 0 then
			return floor(v[2])
		end if
	end if
	return 15
end function

constant NUM_WORKERS = 4
constant ITERS_PER_WORKER = 100

integer g_ok_msgs = 0
integer g_caught_errs = 0
integer g_lbl = 0

function handle_msg_inner(object msg)
	if sequence(msg) and equal(msg[1], "boom") then
		crash("simulated UI message error")
	end if
	return 1
end function

procedure on_stress_msg(object msg)
	sequence res = try_call(routine_id("handle_msg_inner"), {msg})
	if res[1] = TRY_ERROR then
		g_caught_errs += 1
	else
		g_ok_msgs += 1
		if remainder(g_ok_msgs, 25) = 0 then
			ui_set_text(g_lbl, sprintf("Processed %d msgs (%d caught errors)", {g_ok_msgs, g_caught_errs}))
		end if
	end if
end procedure

function worker_send_one(integer wid, integer i, atom ch_ui)
	if i = 50 and wid = 1 then
		return lvgl_try_post(ch_ui, {"boom", i})
	end if
	return lvgl_try_post(ch_ui, {"ok", wid, i})
end function

procedure stress_worker(integer wid, atom ch_ui, atom stop_flag)
	for i = 1 to ITERS_PER_WORKER do
		if shared_get(stop_flag) != 0 then
			exit
		end if
		{} = try_call(routine_id("worker_send_one"), {wid, i, ch_ui})
	end for
end procedure

integer win = ui_window("eu-lvgl Stress Test", 520, 260)
integer card = ui_card(win)
ui_title(card, "Concurrent Stress & std/try.e")
g_lbl = ui_label(card, "Starting workers...")

atom ch_ui = chan_create(128)
atom stop_flag = shared_create(0)
sequence threads = {}

for i = 1 to NUM_WORKERS do
	threads = append(threads, thread_create(routine_id("stress_worker"), {i, ch_ui, stop_flag}, 1))
end for

ui_run(ch_ui, routine_id("on_stress_msg"), demo_max_frames())

-- Shut down while workers may still be posting/waking (RISK-061).
shared_set(stop_flag, 1)
chan_close(ch_ui)
for i = 1 to length(threads) do
	{} = thread_join(threads[i])
end for
chan_destroy(ch_ui)
shared_destroy(stop_flag)

-- Confirm wake after shutdown is a safe no-op.
{} = lvgl_wake()
printf(1, "PASS: stress demo finished (ok_msgs=%d caught_errs=%d)\n", {g_ok_msgs, g_caught_errs})
