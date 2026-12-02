/** Text as one string plus a cursor offset; lines are joined with "\n". */
export interface Buffer {
	text: string;
	offset: number;
}

type CharClass = "space" | "word" | "punct";

const classOf = (ch: string | undefined, bigWord: boolean): CharClass => {
	if (ch === undefined || /\s/.test(ch)) return "space";
	if (bigWord || /\w/.test(ch)) return "word";
	return "punct";
};

export const lineStart = (text: string, offset: number): number => text.lastIndexOf("\n", offset - 1) + 1;

export const lineEnd = (text: string, offset: number): number => {
	const end = text.indexOf("\n", offset);
	return end === -1 ? text.length : end;
};

export const firstNonBlank = (text: string, offset: number): number => {
	let i = lineStart(text, offset);
	const end = lineEnd(text, offset);
	while (i < end && /[ \t]/.test(text[i]!)) i++;
	return i;
};

/** Last column a normal-mode cursor may occupy on the line containing offset. */
export const clampNormal = (text: string, offset: number): number => {
	const start = lineStart(text, offset);
	const end = lineEnd(text, offset);
	return Math.max(start, Math.min(offset, end - 1));
};

export function wordForward(text: string, offset: number, bigWord: boolean): number {
	let i = offset;
	const start = classOf(text[i], bigWord);
	if (start !== "space") while (i < text.length && classOf(text[i], bigWord) === start) i++;
	while (i < text.length && classOf(text[i], bigWord) === "space") i++;
	return i;
}

export function wordBackward(text: string, offset: number, bigWord: boolean): number {
	let i = offset - 1;
	while (i > 0 && classOf(text[i], bigWord) === "space") i--;
	const cls = classOf(text[i], bigWord);
	while (i > 0 && classOf(text[i - 1], bigWord) === cls) i--;
	return Math.max(0, i);
}

export function wordEnd(text: string, offset: number, bigWord: boolean): number {
	let i = offset + 1;
	while (i < text.length && classOf(text[i], bigWord) === "space") i++;
	const cls = classOf(text[i], bigWord);
	while (i + 1 < text.length && classOf(text[i + 1], bigWord) === cls) i++;
	return Math.min(i, Math.max(0, text.length - 1));
}

/** f/F/t/T: the target offset, or undefined when the character is not on the line. */
export function findChar(text: string, offset: number, char: string, kind: "f" | "F" | "t" | "T"): number | undefined {
	if (kind === "f" || kind === "t") {
		const hit = text.indexOf(char, offset + 1);
		if (hit === -1 || hit >= lineEnd(text, offset)) return undefined;
		return kind === "f" ? hit : hit - 1;
	}
	const hit = text.lastIndexOf(char, offset - 1);
	if (hit === -1 || hit < lineStart(text, offset)) return undefined;
	return kind === "F" ? hit : hit + 1;
}

/** Offset of the same column on the line delta lines away, clamped to that line. */
export function verticalMove(text: string, offset: number, delta: number): number {
	const col = offset - lineStart(text, offset);
	let start = lineStart(text, offset);
	for (let n = 0; n < Math.abs(delta); n++) {
		if (delta > 0) {
			const end = lineEnd(text, start);
			if (end >= text.length) break;
			start = end + 1;
		} else {
			if (start === 0) break;
			start = lineStart(text, start - 1);
		}
	}
	return Math.min(start + col, lineEnd(text, start));
}
