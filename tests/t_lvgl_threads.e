-- Headless multi-thread stress test for eu-lvgl (RISK-061).
-- Verifies concurrent ui_post(), lvgl_try_post(), lvgl_wake(), std/try.e
-- error isolation, and safe shutdown across multiple init/run/shutdown cycles.
--
-- Run: SDL_VIDEODRIVER=dummy eui tests/t_lvgl_threads.e

include std/thread.e
include std/try.e
include ext/lvgl/lvgl.e

integer checks = 0
integer failures = 0

procedure assert_true(integer cond, sequence msg)
	checks += 1
	if not cond then
		printf(2, "FAIL: %s\n", {msg})
		failures += 1
	end if
end procedure

constant CYCLES = 2
constant WORKERS = 4
constant WAKE_PER_WORKER = 60

integer g_msgs = 0
integer g_lbl = 0

procedure on_msg(object msg)
	g_msgs += 1
	if remainder(g_msgs, 20) = 0 then
		ui_set_text(g_lbl, sprintf("Messages: %d", {g_msgs}))
	end if
end procedure

function worker_step(integer wid, integer i, atom ch)
	if remainder(i, 2) = 0 then
		{} = ui_post(ch, {wid, i})
	else
		{} = lvgl_try_post(ch, {wid, i})
	end if
	return lvgl_wake()
end function

procedure worker_fn(integer wid, atom ch, atom stop_flag)
	for i = 1 to WAKE_PER_WORKER do
		if shared_get(stop_flag) != 0 then
			exit
		end if
		{} = try_call(routine_id("worker_step"), {wid, i, ch})
	end for
end procedure

for c = 1 to CYCLES do
	g_msgs = 0
	integer win = ui_window(sprintf("Thread Test %d", {c}), 400, 240)
	assert_true(win > 0, sprintf("cycle %d ui_window", {c}))
	g_lbl = ui_label(win, "Starting...")

	atom ch = chan_create(256)
	atom stop_flag = shared_create(0)
	sequence tids = {}
	for w = 1 to WORKERS do
		tids = append(tids, thread_create(routine_id("worker_fn"), {w, ch, stop_flag}, 1))
	end for

	ui_run(ch, routine_id("on_msg"), 8)

	-- Signal stop, close channel, and join while workers may still call wake().
	shared_set(stop_flag, 1)
	chan_close(ch)
	for w = 1 to WORKERS do
		{} = thread_join(tids[w])
	end for
	chan_destroy(ch)
	shared_destroy(stop_flag)

	-- Post-shutdown wake must stay a safe no-op returning 0 (RISK-061).
	assert_true(lvgl_wake() = 0, sprintf("cycle %d post-shutdown wake == 0", {c}))
	assert_true(g_msgs > 0, sprintf("cycle %d received worker messages (%d)", {c, g_msgs}))
end for

if failures = 0 then
	printf(1, "PASS: t_lvgl_threads (%d checks)\n", {checks})
else
	printf(2, "FAIL: t_lvgl_threads (%d/%d failed)\n", {failures, checks})
	abort(1)
end if
