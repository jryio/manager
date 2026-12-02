/** Glyph sets matching oh-my-pi's symbol presets. */
export interface Icons {
	model: string;
	branch: string;
	context: string;
	autoCompact: string;
	cost: string;
	thinking: Record<string, string>;
	vim: Record<string, string>;
}

export const NERD_ICONS: Icons = {
	model: "\uec19",
	branch: "\uf126",
	context: "\ue70f",
	autoCompact: "\u{f0068}",
	cost: "\uf155",
	thinking: {
		minimal: "\u{f0a9e} min",
		low: "\u{f0a9f} low",
		medium: "\u{f0aa1} med",
		high: "\u{f0aa3} high",
		xhigh: "\u{f0aa5} xhi",
		max: "\uf06d max",
	},
	vim: { normal: "\uf0c8", insert: "\uf040" },
};

export const UNICODE_ICONS: Icons = {
	model: "⬢",
	branch: "⑂",
	context: "◫",
	autoCompact: "⟲",
	cost: "$",
	thinking: { minimal: "○ min", low: "◔ low", medium: "◑ med", high: "◒ high", xhigh: "◕ xhigh", max: "◉ max" },
	vim: { normal: "■", insert: "▎" },
};
