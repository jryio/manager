import {
	type Buffer,
	clampNormal,
	findChar,
	firstNonBlank,
	lineEnd,
	lineStart,
	verticalMove,
	wordBackward,
	wordEnd,
	wordForward,
} from "./motions.ts";

export type VimMode = "insert" | "normal";

/** What a key did. The host applies buffer and mode, and forwards `passthrough` keys untouched. */
export interface VimResult {
	buffer?: Buffer;
	mode?: VimMode;
	undo?: true;
	/** Key the host editor should handle natively (history, submit, app shortcuts). */
	passthrough?: string;
}

interface Range {
	from: number;
	to: number;
	linewise: boolean;
}

interface Register {
	text: string;
	linewise: boolean;
}

const KEY_UP = "\x1b[A";
const KEY_DOWN = "\x1b[B";

/**
 * A vim normal-mode interpreter over plain text. It holds only pending keys and the
 * unnamed register; the text and cursor always come from the caller.
 */
export class VimMachine {
	private pending = "";
	private register: Register = { text: "", linewise: false };

	reset(): void {
		this.pending = "";
	}

	/** Feed one normal-mode key. Returns undefined while a command is still incomplete. */
	feed(key: string, buffer: Buffer): VimResult | undefined {
		this.pending += key;
		const result = this.parse(this.pending, buffer);
		if (result === "incomplete") return undefined;
		this.pending = "";
		return result ?? {};
	}

	private parse(keys: string, buf: Buffer): VimResult | "incomplete" | null {
		const counted = /^([1-9]\d*)?(.*)$/s.exec(keys)!;
		const count = Number(counted[1] ?? 1);
		const rest = counted[2]!;
		if (rest === "") return "incomplete";

		const op = rest[0];
		if (op === "d" || op === "c" || op === "y") {
			const target = rest.slice(1);
			if (target === "") return "incomplete";
			const range =
				target === op ? this.lines(buf, count) : this.motionRange(target, buf, count, op === "c");
			if (range === "incomplete") return range;
			if (!range) return null;
			return this.operate(op, range, buf);
		}

		const motion = this.motion(rest, buf, count);
		if (motion === "incomplete") return motion;
		if (motion !== undefined) return motion;
		return this.command(rest, buf, count);
	}

	private motion(keys: string, buf: Buffer, count: number): VimResult | "incomplete" | undefined {
		if (keys === "j" || keys === "k") return { passthrough: (keys === "j" ? KEY_DOWN : KEY_UP).repeat(count) };
		const target = this.motionTarget(keys, buf, count);
		if (target === "incomplete") return target;
		if (target === undefined) return undefined;
		return { buffer: { text: buf.text, offset: clampNormal(buf.text, target.to) } };
	}

	/** Where a motion lands; `inclusive` motions cover the character under the target. */
	private motionTarget(
		keys: string,
		buf: Buffer,
		count: number,
	): { to: number; inclusive: boolean; linewise?: boolean } | "incomplete" | undefined {
		const { text, offset } = buf;
		const repeat = (step: (at: number) => number) => {
			let at = offset;
			for (let n = 0; n < count; n++) at = step(at);
			return at;
		};
		switch (keys) {
			case "h":
				return { to: Math.max(lineStart(text, offset), offset - count), inclusive: false };
			case "l":
				return { to: Math.min(lineEnd(text, offset), offset + count), inclusive: false };
			case "0":
				return { to: lineStart(text, offset), inclusive: false };
			case "^":
				return { to: firstNonBlank(text, offset), inclusive: false };
			case "$":
				return { to: Math.max(lineStart(text, offset), lineEnd(text, offset) - 1), inclusive: true };
			case "w":
			case "W":
				return { to: repeat((at) => wordForward(text, at, keys === "W")), inclusive: false };
			case "b":
			case "B":
				return { to: repeat((at) => wordBackward(text, at, keys === "B")), inclusive: false };
			case "e":
			case "E":
				return { to: repeat((at) => wordEnd(text, at, keys === "E")), inclusive: true };
			case "G":
				return { to: lineStart(text, text.length), inclusive: false, linewise: true };
			case "g":
				return "incomplete";
			case "gg":
				return { to: 0, inclusive: false, linewise: true };
		}
		if (/^[fFtT]$/.test(keys)) return "incomplete";
		if (/^[fFtT].$/s.test(keys)) {
			const to = repeat((at) => findChar(text, at, keys[1]!, keys[0] as "f") ?? at);
			return { to, inclusive: keys[0] === "f" || keys[0] === "t" };
		}
		return undefined;
	}

	private motionRange(keys: string, buf: Buffer, count: number, change: boolean): Range | "incomplete" | null {
		if (keys === "j" || keys === "k") {
			const other = verticalMove(buf.text, buf.offset, keys === "j" ? count : -count);
			return this.lineSpan(buf.text, Math.min(buf.offset, other), Math.max(buf.offset, other));
		}
		// cw behaves like ce on a word, as in vim.
		const motion = change && (keys === "w" || keys === "W") && !/\s/.test(buf.text[buf.offset] ?? " ") ? (keys === "w" ? "e" : "E") : keys;
		const target = this.motionTarget(motion, buf, count);
		if (target === "incomplete") return target;
		if (!target) return null;
		if (target.linewise) return this.lineSpan(buf.text, Math.min(buf.offset, target.to), Math.max(buf.offset, target.to));
		const from = Math.min(buf.offset, target.to);
		const to = Math.max(buf.offset, target.to) + (target.inclusive ? 1 : 0);
		return { from, to, linewise: false };
	}

	private lines(buf: Buffer, count: number): Range {
		const last = verticalMove(buf.text, buf.offset, count - 1);
		return this.lineSpan(buf.text, buf.offset, last);
	}

	private lineSpan(text: string, from: number, to: number): Range {
		return { from: lineStart(text, from), to: lineEnd(text, to), linewise: true };
	}

	private operate(op: string, range: Range, buf: Buffer): VimResult {
		const { text } = buf;
		this.register = { text: text.slice(range.from, range.to), linewise: range.linewise };
		if (op === "y") return { buffer: { text, offset: range.from } };
		if (op === "c") {
			return { buffer: { text: text.slice(0, range.from) + text.slice(range.to), offset: range.from }, mode: "insert" };
		}
		if (!range.linewise) {
			const next = text.slice(0, range.from) + text.slice(range.to);
			return { buffer: { text: next, offset: clampNormal(next, range.from) } };
		}
		// Linewise delete also removes one adjoining newline.
		const from = range.to < text.length ? range.from : Math.max(0, range.from - 1);
		const to = range.to < text.length ? range.to + 1 : range.to;
		const next = text.slice(0, from) + text.slice(to);
		return { buffer: { text: next, offset: firstNonBlank(next, Math.min(from, next.length)) } };
	}

	private command(keys: string, buf: Buffer, count: number): VimResult | "incomplete" | null {
		const { text, offset } = buf;
		const insertAt = (at: number, next = text): VimResult => ({ buffer: { text: next, offset: at }, mode: "insert" });
		switch (keys) {
			case "i":
				return insertAt(offset);
			case "a":
				return insertAt(Math.min(offset + 1, lineEnd(text, offset)));
			case "I":
				return insertAt(firstNonBlank(text, offset));
			case "A":
				return insertAt(lineEnd(text, offset));
			case "o": {
				const end = lineEnd(text, offset);
				return insertAt(end + 1, `${text.slice(0, end)}\n${text.slice(end)}`);
			}
			case "O": {
				const start = lineStart(text, offset);
				return insertAt(start, `${text.slice(0, start)}\n${text.slice(start)}`);
			}
			case "x":
			case "X":
			case "D":
			case "C":
			case "s":
			case "S": {
				const alias = { x: "dl", X: "dh", D: "d$", C: "c$", s: "cl", S: "cc" }[keys];
				return this.parse(`${count > 1 ? count : ""}${alias}`, buf);
			}
			case "p":
			case "P":
				return this.put(buf, keys === "P");
			case "u":
				return { undo: true };
			case "r":
				return "incomplete";
		}
		if (/^r.$/s.test(keys) && offset < lineEnd(text, offset)) {
			return { buffer: { text: text.slice(0, offset) + keys[1] + text.slice(offset + 1), offset } };
		}
		return null;
	}

	private put(buf: Buffer, before: boolean): VimResult {
		const { text, offset } = buf;
		const reg = this.register;
		if (!reg.text) return {};
		if (reg.linewise) {
			const at = before ? lineStart(text, offset) : lineEnd(text, offset);
			const next = before ? `${text.slice(0, at)}${reg.text}\n${text.slice(at)}` : `${text.slice(0, at)}\n${reg.text}${text.slice(at)}`;
			return { buffer: { text: next, offset: before ? at : at + 1 } };
		}
		const at = before || text.length === 0 ? offset : Math.min(offset + 1, lineEnd(text, offset));
		const next = text.slice(0, at) + reg.text + text.slice(at);
		return { buffer: { text: next, offset: at + reg.text.length - 1 } };
	}
}
