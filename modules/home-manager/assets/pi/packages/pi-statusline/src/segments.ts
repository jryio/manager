import type { Icons } from "./icons.ts";

/** Everything a segment may show, gathered by the host from pi. */
export interface StatusFacts {
	model?: { name: string; reasoning: boolean };
	thinkingLevel: string;
	git?: { branch: string; staged: number; unstaged: number; untracked: number };
	context?: { percent: number | null; window: number };
	autoCompact: boolean;
	cost: number;
	sessionName?: string;
	vimMode?: string;
	statuses: string[];
}

/** Color roles; the host maps them onto its theme. */
export type Tone = "model" | "accent" | "success" | "warning" | "error" | "muted" | "dim" | "cool";

export type Paint = (tone: Tone, text: string) => string;

export type SegmentId = "model" | "git" | "context_pct" | "cost" | "session_name" | "vim" | "status";

export type Segment = (facts: StatusFacts, icons: Icons, paint: Paint) => string | undefined;

const compactNumber = (n: number): string => {
	if (n >= 1_000_000) return `${+(n / 1_000_000).toFixed(1)}M`;
	if (n >= 1_000) return `${Math.round(n / 1_000)}k`;
	return String(n);
};

const model: Segment = ({ model, thinkingLevel }, icons, paint) => {
	if (!model) return undefined;
	const level = model.reasoning ? icons.thinking[thinkingLevel] : undefined;
	return paint("model", `${icons.model} ${model.name}${level ? ` · ${level}` : ""}`);
};

const git: Segment = ({ git }, icons, paint) => {
	if (!git) return undefined;
	const dirty = git.staged + git.unstaged > 0;
	const parts = [paint(dirty ? "warning" : "success", `${icons.branch} ${git.branch}${git.unstaged ? ` *${git.unstaged}` : ""}`)];
	if (git.staged) parts.push(paint("success", `+${git.staged}`));
	if (git.untracked) parts.push(paint("cool", `?${git.untracked}`));
	return parts.join(" ");
};

const contextPct: Segment = ({ context, autoCompact }, icons, paint) => {
	if (!context?.window) return undefined;
	const { percent, window } = context;
	const tone: Tone = percent === null || percent < 70 ? "muted" : percent < 90 ? "warning" : "error";
	const used = percent === null ? "?" : `${percent.toFixed(1)}%`;
	const text = `${icons.context} ${paint(tone, `${used}/${compactNumber(window)}`)}`;
	return autoCompact ? `${text} ${paint(tone, icons.autoCompact)}` : text;
};

const cost: Segment = ({ cost }, icons, paint) =>
	cost > 0 ? paint("accent", `${icons.cost}${cost.toFixed(2)}`) : undefined;

const sessionName: Segment = ({ sessionName }, _icons, paint) => (sessionName ? paint("accent", sessionName) : undefined);

const vim: Segment = ({ vimMode }, icons, paint) => {
	if (!vimMode) return undefined;
	return paint(vimMode === "normal" ? "accent" : "success", icons.vim[vimMode] ?? vimMode);
};

const status: Segment = ({ statuses }, _icons, paint) =>
	statuses.length ? statuses.map((s) => paint("accent", s)).join(paint("dim", " · ")) : undefined;

export const SEGMENTS: Record<SegmentId, Segment> = {
	model,
	git,
	context_pct: contextPct,
	cost,
	session_name: sessionName,
	vim,
	status,
};
