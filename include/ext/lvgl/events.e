--**
-- **Layer 2 — Events & Thread Bridge API** (`namespace lvgl_events`).
--
-- Provides two event delivery models:
-- 1. **Built-in polled queue (recommended):** `lvgl_bind_event()` + `lvgl_poll_event()`
--    with zero C callbacks or `call_back()` trampolines.
-- 2. **Direct C callback:** `lvgl_on_event()` (automatically applies `'+'` `cdecl`
--    on Windows 32-bit).
--
-- Also provides the `std/thread.e` channel bridge (`lvgl_post()`, `lvgl_try_post()`,
-- `lvgl_run_loop()`). Worker threads must NEVER call widget APIs directly; send
-- messages over a channel via `lvgl_post()` so the main thread applies UI updates.

namespace lvgl_events

include std/thread.e
include ext/lvgl/loader.e
include ext/lvgl/widgets.e

public constant
	-- Subscribe to all events.
	EVENT_ALL           = 0,
	-- Pointer pressed down on widget.
	EVENT_PRESSED       = 1,
	-- Pointer released.
	EVENT_RELEASED      = 2,
	-- Short press & release click.
	EVENT_CLICKED       = 3,
	-- Long press threshold reached.
	EVENT_LONG_PRESSED  = 4,
	-- Widget value/text/selection changed.
	EVENT_VALUE_CHANGED = 5,
	-- Input confirmed (e.g. Enter pressed in TextArea).
	EVENT_READY         = 6,
	-- Action cancelled (e.g. Escape key).
	EVENT_CANCEL        = 7,
	-- Widget gained focus.
	EVENT_FOCUSED       = 8,
	-- Widget lost focus.
	EVENT_DEFOCUSED     = 9,
	-- Widget is being deleted.
	EVENT_DELETE        = 10

--**
-- Subscribe `obj` to `event_code` on the built-in zero-callback event queue.
-- Returns a registration ID (`>= 1`) or `0` on failure.
public function lvgl_bind_event(atom obj, integer event_code, atom tag = 0)
	return c_func(C_BIND_EVENT, {obj, event_code, tag})
end function

--**
-- Pop the next queued event. Returns `{}` if empty, or `{obj, event_code, tag}`.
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
-- Register a raw Euphoria callback `function cb(atom obj, integer code, atom user_data)`
-- (returning `0`; Euphoria's `call_back()` requires a function, not a procedure)
-- on `obj`. Uses `{'+', rid}` (`cdecl`) automatically on Windows 32-bit (`[EINS-002]`).
-- Returns a registration ID (`>= 1`) or `0` on failure.
public function lvgl_on_event(atom obj, integer event_code, integer rid, atom user_data = 0)
	atom cb_ptr = make_c_callback(rid)
	return c_func(C_ON_EVENT, {obj, event_code, cb_ptr, user_data})
end function

--**
-- Remove an event subscription created by `lvgl_bind_event()` or `lvgl_on_event()`.
public procedure lvgl_off_event(integer reg_id)
	c_proc(C_OFF_EVENT, {reg_id})
end procedure

--**
-- Thread-safe: send `payload` to `chan_ui` and immediately wake the UI event loop.
-- Returns `CHAN_OK` (`1`) on success, `CHAN_CLOSED` (`-1`) if closed.
public function lvgl_post(atom chan_ui, object payload)
	integer ok = chan_send(chan_ui, payload)
	if ok = CHAN_OK then
		{} = lvgl_wake()
	end if
	return ok
end function

--**
-- Thread-safe non-blocking variant of `lvgl_post()`.
-- Returns `CHAN_OK` (`1`) if enqueued, `CHAN_FULL` (`0`), or `CHAN_CLOSED` (`-1`).
public function lvgl_try_post(atom chan_ui, object payload)
	integer ok = chan_try_send(chan_ui, payload)
	if ok = CHAN_OK then
		{} = lvgl_wake()
	end if
	return ok
end function

--**
-- Drain pending messages from `chan_ui` (if non-zero) and invoke `on_message_rid(msg)`.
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
-- Run the event-driven main loop until window close, `lvgl_request_quit()`, or
-- optional `max_frames` limit (`0` = unlimited).
--
-- Parameters:
-- - `chan_ui`: optional `std/thread.e` channel handle for worker -> UI messages (`0` = none).
-- - `on_message_rid`: optional `routine_id` of `procedure on_msg(object msg)` (`-1` = none).
-- - `max_wait_ms`: max milliseconds to sleep in `SDL_WaitEventTimeout()` (`16` default).
-- - `on_event_rid`: optional `routine_id` of `procedure on_ev(atom obj, integer code, atom tag)` (`-1` = none).
-- - `max_frames`: stop after N frames when `> 0` (useful for headless CI tests).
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
