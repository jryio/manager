import type { AssistantMessage } from "@earendil-works/pi-ai";
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import { StatusLine, type StatusLineLayout } from "./footer.ts";
import { type Icons, NERD_ICONS } from "./icons.ts";
import type { Paint, StatusFacts, Tone } from "./segments.ts";

export { StatusLine, type StatusLineLayout } from "./footer.ts";
export { type Icons, NERD_ICONS, UNICODE_ICONS } from "./icons.ts";
export { SEGMENTS, type Segment, type SegmentId, type StatusFacts, type Tone } from "./segments.ts";

export interface StatusLineOptions {
	layout: StatusLineLayout;
	icons: Icons;
	/** Truecolor overrides for tones pi themes do not define. */
	extraTones: Partial<Record<Tone, string>>;
}

/** oh-my-pi's layout from ~/.omp/agent/config.yml, with dark-equinox's violet and cyan. */
export const OMP_DEFAULTS: StatusLineOptions = {
	layout: { left: ["model", "git", "context_pct", "cost", "status"], right: ["session_name"], separator: "  " },
	icons: NERD_ICONS,
	extraTones: { model: "#a494f6", cool: "#36c1dd" },
};

const hexFg = (hex: string, text: string): string => {
	const n = Number.parseInt(hex.slice(1), 16);
	return `\x1b[38;2;${n >> 16};${(n >> 8) & 255};${n & 255}m${text}\x1b[39m`;
};

interface GitCounts {
	staged: number;
	unstaged: number;
	untracked: number;
}

/** Counts from `git status --porcelain`; undefined outside a repository. */
async function gitCounts(pi: ExtensionAPI, cwd: string): Promise<GitCounts | undefined> {
	const result = await pi.exec("git", ["status", "--porcelain"], { cwd }).catch(() => undefined);
	if (!result || result.code !== 0) return undefined;
	const counts = { staged: 0, unstaged: 0, untracked: 0 };
	for (const line of result.stdout.split("\n")) {
		if (line.startsWith("??")) counts.untracked++;
		else if (line.length > 1) {
			if (line[0] !== " ") counts.staged++;
			if (line[1] !== " ") counts.unstaged++;
		}
	}
	return counts;
}

function sessionCost(ctx: ExtensionContext): number {
	let total = 0;
	for (const entry of ctx.sessionManager.getBranch()) {
		if (entry.type === "message" && entry.message.role === "assistant") {
			total += (entry.message as AssistantMessage).usage?.cost?.total ?? 0;
		}
	}
	return total;
}

/** Builds the extension; the default export uses OMP_DEFAULTS. */
export function statusLine(options: StatusLineOptions = OMP_DEFAULTS) {
	return (pi: ExtensionAPI) => {
		let vimMode: string | undefined;
		let counts: GitCounts | undefined;
		let requestRender = () => {};

		pi.events.on("vim:mode", (mode) => {
			vimMode = String(mode);
			requestRender();
		});

		const refreshGit = async (ctx: ExtensionContext) => {
			counts = await gitCounts(pi, ctx.cwd);
			requestRender();
		};

		pi.on("session_start", (_event, ctx) => {
			if (!ctx.hasUI) return;
			void refreshGit(ctx);
			ctx.ui.setFooter((tui, theme, footerData) => {
				requestRender = () => tui.requestRender();
				const unsubscribe = footerData.onBranchChange(() => void refreshGit(ctx));
				const paint: Paint = (tone, text) => {
					const hex = options.extraTones[tone];
					return hex ? hexFg(hex, text) : theme.fg(tone as Exclude<Tone, "model" | "cool">, text);
				};
				const facts = (): StatusFacts => {
					const branch = footerData.getGitBranch();
					const usage = ctx.getContextUsage();
					return {
						model: ctx.model && { name: ctx.model.name ?? ctx.model.id, reasoning: Boolean(ctx.model.reasoning) },
						thinkingLevel: pi.getThinkingLevel(),
						git: branch && counts ? { branch, ...counts } : undefined,
						context: usage && { percent: usage.percent, window: usage.contextWindow },
						autoCompact: true,
						cost: sessionCost(ctx),
						sessionName: pi.getSessionName(),
						vimMode,
						statuses: [...footerData.getExtensionStatuses().values()],
					};
				};
				const line = new StatusLine(facts, options.layout, options.icons, paint);
				return Object.assign(line, { dispose: unsubscribe });
			});
		});

		pi.on("agent_settled", (_event, ctx) => void refreshGit(ctx));
	};
}

export default statusLine();
