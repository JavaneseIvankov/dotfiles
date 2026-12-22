import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

// Unlimited retry for 503s from selected models.
//
// Pi's agent-level retry cap (settings `retry.maxRetries`) is global. Some 9router
// combos (e.g. `evil`) return 503 while their upstreams churn through capacity, and
// those always clear eventually. For the targets below, a 503 that has exhausted
// Pi's built-in retries is dropped from context and the turn is re-run, so Pi's own
// retry/backoff cycle starts again. Repeats until success, a non-503 error, or Esc.
//
// PI_RETRY503_TARGETS   comma-separated "provider/modelId" (default: 9router/evil)
// PI_RETRY503_DELAY_MS  pause before each extra round (default: 3000)
const TARGETS = new Set(
	(process.env.PI_RETRY503_TARGETS ?? "9router/evil")
		.split(",")
		.map((s) => s.trim())
		.filter(Boolean),
);
const DELAY_MS = Math.max(0, Number(process.env.PI_RETRY503_DELAY_MS ?? 3000) || 0);
const STATUS_503 = /(?<![a-z0-9])503(?![a-z0-9])/i;
const STATUS_KEY = "retry-503";

export default function (pi: ExtensionAPI) {
	let rounds = 0;

	pi.on("agent_before_settle", async (event, ctx) => {
		if (event.outcome !== "error") return;
		const last = [...event.context.contextEntries].reverse().find((e) => e.messages.length > 0);
		const entry = last?.sourceEntry;
		if (entry?.type !== "message") return;
		const msg = entry.message as any;
		if (msg.role !== "assistant" || msg.stopReason !== "error") return;
		if (!TARGETS.has(`${msg.provider}/${msg.model}`)) return;
		if (!STATUS_503.test(String(msg.errorMessage ?? ""))) return;

		rounds++;
		if (ctx.hasUI) ctx.ui.setStatus(STATUS_KEY, `503 retry round ${rounds} on ${msg.model} (Esc to stop)`);
		if (DELAY_MS > 0) await new Promise((resolve) => setTimeout(resolve, DELAY_MS));

		return {
			// Omit the failed attempt so the context ends on the user/tool turn again.
			entries: [...event.entries, { type: "context_edit", targetId: entry.id, replacement: null }],
			continue: true,
		};
	});

	pi.on("agent_settled", (_event, ctx) => {
		rounds = 0;
		if (ctx.hasUI) ctx.ui.setStatus(STATUS_KEY, undefined);
	});
}
