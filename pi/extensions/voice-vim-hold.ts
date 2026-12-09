// @ts-nocheck
// Hold a vim normal-mode key to dictate: press starts voice recording, release
// stops it, exactly like better-pi-voice's own hold-to-talk chord.
//
// Two pieces make this possible:
//   - pi-vim emits `pi-vim:mode-change` on Pi's extension event bus, so this
//     extension knows whether 's' is a command (normal) or a character (insert).
//   - better-pi-voice listens for `pi-voice:press|repeat|release` and drives its
//     single controller with them, so dictation uses the same backend, status
//     line, keyterms and editor sink as the built-in shortcut.
//
// The key is swallowed only in normal mode, so typing 's' in insert mode is
// unaffected; normal-mode `s` (substitute) is given up in exchange.
import { isKeyRelease, isKeyRepeat, matchesKey } from "@earendil-works/pi-tui";

const HOLD_KEY = "s";

export default function (pi) {
	let vimMode = "insert";
	let recording = false;

	const voice = (name) => {
		try {
			pi.events.emit(name, {});
		} catch {
			// voice not loaded, or a listener threw: never break editing
		}
	};

	pi.events.on("pi-vim:mode-change", (event) => {
		const mode = event?.mode ?? "insert";
		// Leaving normal mode mid-recording would otherwise leave the microphone
		// open until the hold fallback fires: release on the way out.
		if (recording && mode !== "normal") {
			recording = false;
			voice("pi-voice:release");
		}
		vimMode = mode;
	});

	pi.on("session_start", (_event, ctx) => {
		if (ctx.mode !== "tui") return;
		const off = ctx.ui.onTerminalInput((data) => {
			if (vimMode !== "normal") return undefined;
			if (!matchesKey(data, HOLD_KEY)) return undefined;

			if (isKeyRelease(data)) {
				recording = false;
				voice("pi-voice:release");
			} else if (isKeyRepeat(data)) {
				if (recording) voice("pi-voice:repeat");
			} else {
				recording = true;
				voice("pi-voice:press");
			}
			return { consume: true };
		});
		pi.on("session_shutdown", () => {
			off?.();
		});
	});
}
