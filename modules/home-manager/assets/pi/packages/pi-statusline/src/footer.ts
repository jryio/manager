import type { Component } from "@earendil-works/pi-tui";
import { truncateToWidth, visibleWidth } from "@earendil-works/pi-tui";
import type { Icons } from "./icons.ts";
import { type Paint, SEGMENTS, type SegmentId, type StatusFacts } from "./segments.ts";

export interface StatusLineLayout {
	left: SegmentId[];
	right: SegmentId[];
	/** Placed between segments; oh-my-pi's "none" separator is two spaces. */
	separator: string;
}

/** One-line footer: left segments from the left edge, right segments flush right. */
export class StatusLine implements Component {
	constructor(
		private readonly facts: () => StatusFacts,
		private readonly layout: StatusLineLayout,
		private readonly icons: Icons,
		private readonly paint: Paint,
	) {}

	invalidate(): void {}

	render(width: number): string[] {
		const facts = this.facts();
		const join = (ids: SegmentId[]) =>
			ids
				.map((id) => SEGMENTS[id](facts, this.icons, this.paint))
				.filter((text): text is string => Boolean(text))
				.join(this.layout.separator);
		const left = ` ${join(this.layout.left)}`;
		const right = join(this.layout.right);
		const gap = width - visibleWidth(left) - visibleWidth(right) - 1;
		if (!right || gap < 2) return [truncateToWidth(left, width)];
		return [`${left}${" ".repeat(gap)}${right} `];
	}
}
