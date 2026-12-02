import { describe, expect, test } from "bun:test";
import { VimMachine, type VimResult } from "../src/vim.ts";

/** Runs keys from "text|cursor" notation; returns the result in the same notation. */
function run(start: string, keys: string[]): { state: string; last: VimResult } {
	const vim = new VimMachine();
	let text = start.replace("|", "");
	let offset = start.indexOf("|");
	let last: VimResult = {};
	for (const key of keys) {
		const result = vim.feed(key, { text, offset });
		if (!result) continue;
		last = result;
		if (result.buffer) ({ text, offset } = result.buffer);
	}
	return { state: `${text.slice(0, offset)}|${text.slice(offset)}`, last };
}

const keys = (s: string) => [...s];

describe("motions", () => {
	test.each([
		["|foo bar.baz", "w", "foo |bar.baz"],
		["|foo bar.baz", "ww", "foo bar|.baz"],
		["|foo bar.baz", "W", "foo |bar.baz"],
		["foo bar|.baz", "b", "foo |bar.baz"],
		["|foo bar", "e", "fo|o bar"],
		["|a b c", "2w", "a b |c"],
		["  fo|o", "0", "|  foo"],
		["  fo|o", "^", "  |foo"],
		["|foo", "$", "fo|o"],
		["|a,b,c", "f,", "a|,b,c"],
		["|a,b,c", "t,", "|a,b,c"],
		["a,b,|c", "F,", "a,b|,c"],
		["one\ntw|o", "gg", "|one\ntwo"],
	])("%p + %p", (start, k, want) => expect(run(start, keys(k)).state).toBe(want));
});

describe("operators", () => {
	test.each([
		["|foo bar", "dw", "|bar"],
		["|foo bar", "cw", "| bar"],
		["foo |bar baz", "de", "foo | baz"],
		["foo |bar", "d$", "foo| "],
		["foo |bar", "D", "foo| "],
		["fo|o", "x", "f|o"],
		["one\nt|wo\nthree", "dd", "one\n|three"],
		["one\ntwo\nthr|ee", "dd", "one\n|two"],
		["o|ne\ntwo\nthree", "dj", "|three"],
		["o|ne\ntwo", "yyp", "one\n|one\ntwo"],
		["|ab", "ylp", "a|ab"],
		["|abc", "rx", "|xbc"],
		["fo|o", "cc", "|"],
	])("%p + %p", (start, k, want) => expect(run(start, keys(k)).state).toBe(want));

	test("cw enters insert mode", () => expect(run("|foo", keys("cw")).last.mode).toBe("insert"));
});

describe("mode and host commands", () => {
	test.each([
		["fo|o", "a", "foo|"],
		["fo|o", "A", "foo|"],
		["  fo|o", "I", "  |foo"],
		["fo|o", "o", "foo\n|"],
		["fo|o", "O", "|\nfoo"],
	])("%p + %p enters insert", (start, k, want) => {
		const { state, last } = run(start, keys(k));
		expect(state).toBe(want);
		expect(last.mode).toBe("insert");
	});

	test("j and k use the editor's own line movement", () => {
		expect(run("|a", ["2", "k"]).last.passthrough).toBe("\x1b[A\x1b[A");
	});

	test("u asks the host to undo", () => expect(run("|a", ["u"]).last.undo).toBe(true));

	test("unknown keys are ignored", () => expect(run("|a", ["Z"]).state).toBe("|a"));
});
