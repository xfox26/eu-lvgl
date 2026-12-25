--**
-- **Layer 2 — Events & Thread Bridge API** (`namespace lvgl_events`).
--
-- Provides two event delivery models:
-- 1. **Built-in polled queue (recommended):** `lvgl_bind_event()` + `lvgl_poll_event()`
--    with zero C callbacks or `call_back()` trampolines.
-- 2. **Direct C callback:** `lvgl_on_event()` (automatically applies `'+'` `cdecl`
--    on Windows 32-bit; requires a Euphoria **`function`** returning `0`).
--
-- Also provides the `std/thread.e` channel bridge (`lvgl_post()`, `lvgl_try_post()`,
-- `lvgl_drain_channel()`, `lvgl_run_loop()`). Worker threads must **never** call
-- widget APIs directly; send messages over a channel via `lvgl_post()` so the
-- main thread applies UI updates safely.

namespace lvgl_events

include std/thread.e
include ext/lvgl/loader.e
include ext/lvgl/widgets.e

public constant
	-- Subscribe to all event types on a widget.
	EVENT_ALL           = 0,
	-- Pointer button pressed down on widget.
	EVENT_PRESSED       = 1,
	-- Pointer button released.
	EVENT_RELEASED      = 2,
	-- Short press and release click.
	EVENT_CLICKED       = 3,
	-- Press held past long-press threshold.
	EVENT_LONG_PRESSED  = 4,
	-- Widget value, text, checked state, or selection changed.
	EVENT_VALUE_CHANGED = 5,
	-- Input confirmed (e.g. Enter pressed in a single-line TextArea).
	EVENT_READY         = 6,
	-- Action cancelled (e.g. Escape key pressed).
	EVENT_CANCEL        = 7,
	-- Widget gained keyboard/input focus.
	EVENT_FOCUSED       = 8,
	-- Widget lost keyboard/input focus.
	EVENT_DEFOCUSED     = 9,
	-- Widget is being deleted (emitted right before memory is freed).
	EVENT_DELETE        = 10

--**
-- Subscribe a widget to `event_code` using the built-in zero-callback event queue.
-- The subscription is cleaned up automatically when the widget is deleted.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `event_code`: one of `EVENT_*` (e.g. `EVENT_CLICKED`, `EVENT_VALUE_CHANGED`).
-- - `tag`: optional integer/atom identifier echoed back by `lvgl_poll_event()` (default `0`).
--
-- Returns:
-- Positive registration ID (`>= 1`) suitable for `lvgl_off_event()`, or `0` on failure.
--
-- Example:
-- ```euphoria
-- integer reg = lvgl_bind_event(btn, EVENT_CLICKED, 1)
-- ```
public function lvgl_bind_event(atom obj, integer event_code, atom tag = 0)
	return c_func(C_BIND_EVENT, {obj, event_code, tag})
end function

--**
-- Pop the next event from the built-in event queue (non-blocking).
--
-- Returns:
-- Empty sequence `{}` when no events are pending, or a 3-element sequence
-- `{obj, event_code, tag}`.
--
-- Example:
-- ```euphoria
-- sequence ev = lvgl_poll_event()
-- if length(ev) = 3 and ev[2] = EVENT_CLICKED then
--     printf(1, "Clicked tag=%d\n", {ev[3]})
-- end if
-- ```
public function lvgl_poll_event()
	if c_func(C_POLL_EVENT, {}) = 0 then
		return {}
	end if
	return {
		c_func(C_EVENT_OBJ, {}),
		c_func(C_EVENT_CODE, {}),
		c_func(C_EVENT_TAG, {})
	}
end function

--**
-- Register a direct Euphoria callback on `obj`.
-- Because Euphoria's `call_back()` does not accept procedures, `rid` **must**
-- refer to a **`function`** with signature:
-- `function handler(atom obj, integer code, atom user_data)` returning `0`.
-- On Windows 32-bit, `'+'` (`cdecl`) is applied automatically (`[EINS-002]`).
--
-- Parameters:
-- - `obj`: widget handle.
-- - `event_code`: one of `EVENT_*`.
-- - `rid`: `routine_id()` of a Euphoria **function** taking 3 arguments.
-- - `user_data`: optional atom passed through to the callback (default `0`).
--
-- Returns:
-- Positive registration ID (`>= 1`) suitable for `lvgl_off_event()`, or `0` on failure.
--
-- Example:
-- ```euphoria
-- function on_btn(atom obj, integer code, atom tag)
--     printf(1, "Event %d on tag %d\n", {code, tag})
--     return 0
-- end function
-- integer reg = lvgl_on_event(btn, EVENT_CLICKED, routine_id("on_btn"), 42)
-- ```
public function lvgl_on_event(atom obj, integer event_code, integer rid, atom user_data = 0)
	atom cb_ptr = make_c_callback(rid)
	return c_func(C_ON_EVENT, {obj, event_code, cb_ptr, user_data})
end function

--**
-- Remove an event subscription previously created by `lvgl_bind_event()` or
-- `lvgl_on_event()`.
--
-- Parameters:
-- - `reg_id`: registration ID returned by `lvgl_bind_event()` or `lvgl_on_event()`.
public procedure lvgl_off_event(integer reg_id)
	c_proc(C_OFF_EVENT, {reg_id})
end procedure

--**
-- Thread-safe blocking send: push `payload` to `chan_ui` and immediately wake
-- the main UI event loop via `lvgl_wake()`.
--
-- Parameters:
-- - `chan_ui`: `std/thread.e` channel handle created by `chan_create()`.
-- - `payload`: any Euphoria object (integer, atom, string, sequence).
--
-- Returns:
-- `CHAN_OK` (`1`) on success, or `CHAN_CLOSED` (`-1`) if the channel was closed.
--
-- Example:
-- ```euphoria
-- {} = lvgl_post(ch_ui, {"progress", 75})
-- ```
public function lvgl_post(atom chan_ui, object payload)
	integer ok = chan_send(chan_ui, payload)
	if ok = CHAN_OK then
		{} = lvgl_wake()
	end if
	return ok
end function

--**
-- Thread-safe non-blocking send: enqueue `payload` if space is available and
-- wake the UI event loop. Ideal for high-frequency worker updates with backpressure.
--
-- Parameters:
-- - `chan_ui`: `std/thread.e` channel handle created by `chan_create()`.
-- - `payload`: any Euphoria object.
--
-- Returns:
-- `CHAN_OK` (`1`) if enqueued, `CHAN_FULL` (`0`) if full, or `CHAN_CLOSED` (`-1`) if closed.
public function lvgl_try_post(atom chan_ui, object payload)
	integer ok = chan_try_send(chan_ui, payload)
	if ok = CHAN_OK then
		{} = lvgl_wake()
	end if
	return ok
end function

--**
-- Drain all currently queued messages from `chan_ui` without blocking and pass
-- each message to `on_message_rid(msg)`. Stops cleanly when empty or closed.
--
-- Parameters:
-- - `chan_ui`: `std/thread.e` channel handle (`0` is a safe no-op).
-- - `on_message_rid`: `routine_id()` of `procedure handler(object msg)` (`-1` is a safe no-op).
public procedure lvgl_drain_channel(atom chan_ui, integer on_message_rid)
	if chan_ui = 0 or on_message_rid < 0 then
		return
	end if
	while 1 do
		object res = chan_try_recv(chan_ui)
		if atom(res) or length(res) < 2 or res[1] != CHAN_OK then
			exit
		end if
		call_proc(on_message_rid, {res[2]})
	end while
end procedure

--**
-- Run the event-driven Layer 2 main loop until the window is closed,
-- `lvgl_request_quit()` is called, or `max_frames` is reached.
-- Does **not** call `lvgl_shutdown()` automatically — call it after this loop exits.
--
-- Parameters:
-- - `chan_ui`: optional `std/thread.e` channel handle for worker -> UI messages (default `0`).
-- - `on_message_rid`: optional `routine_id()` of `procedure on_msg(object msg)` (default `-1`).
-- - `max_wait_ms`: max milliseconds to sleep in `SDL_WaitEventTimeout()` (default `16`).
-- - `on_event_rid`: optional `routine_id()` of `procedure on_ev(atom obj, integer code, atom tag)` (default `-1`).
-- - `max_frames`: stop after N frames when `> 0` (useful for headless CI tests; default `0` = unlimited).
--
-- Example:
-- ```euphoria
-- lvgl_run_loop(ch_ui, routine_id("on_worker_msg"), 16, routine_id("on_ui_event"))
-- lvgl_shutdown()
-- ```
public procedure lvgl_run_loop(atom chan_ui = 0, integer on_message_rid = -1,
                               integer max_wait_ms = 16, integer on_event_rid = -1,
                               integer max_frames = 0)
	integer frames = 0
	while lvgl_is_running() do
		lvgl_drain_channel(chan_ui, on_message_rid)

		while 1 do
			sequence ev = lvgl_poll_event()
			if length(ev) = 0 then
				exit
			end if
			if on_event_rid >= 0 then
				call_proc(on_event_rid, ev)
			end if
		end while

		if lvgl_step(max_wait_ms) = 0 then
			exit
		end if

		frames += 1
		if max_frames > 0 and frames >= max_frames then
			exit
		end if
	end while
end procedure
