// @ts-nocheck
// Give pi-notify's notification enough context to be actionable: which identity
// produced it (profile), which project, how long the turn took, and the model.
//
// pi-notify emits "pi-notify:before-notify" synchronously immediately before it
// sends, so edits made in that handler are applied to the notification. piw
// exports PIW_PROFILE for interactive launches; a bare `pi --agent-dir ...`
// simply yields a title without a profile segment.
import path from "node:path";

const PROFILE = (process.env.PIW_PROFILE || "").trim();

function elapsed(from) {
	if (!from) return "";
	const ms = Date.now() - from;
	if (ms < 1000) return "";
	const s = Math.round(ms / 1000);
	if (s < 60) return `${s}s`;
	return `${Math.floor(s / 60)}m ${s % 60}s`;
}

export default function (pi) {
	let project = "";
	let model = "";
	let startedAt = 0;

	pi.on("session_start", (_event, ctx) => {
		project = path.basename(ctx.cwd || "");
		model = ctx.model?.id || "";
	});

	pi.on("model_select", (event) => {
		model = event.model?.id || model;
	});

	pi.on("agent_start", () => {
		startedAt = Date.now();
	});

	pi.events.on("pi-notify:before-notify", (data) => {
		// A named session already says what this is, so the "π <profile>" label is
		// noise there. Read the name live: it can be set after session_start.
		const sessionName = (pi.getSessionName?.() || "").trim();
		const title = sessionName || [PROFILE ? `π ${PROFILE}` : "π", project].filter(Boolean).join(" · ");
		const body = ["Ready", elapsed(startedAt), model].filter(Boolean).join(" · ");
		if (title) data.title = title;
		if (body) data.body = body;
	});
}
