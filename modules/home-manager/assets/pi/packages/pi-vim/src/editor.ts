import { CustomEditor, type KeybindingsManager } from "@earendil-works/pi-coding-agent";
import { type EditorTheme, matchesKey, type TUI, visibleWidth } from "@earendil-works/pi-tui";
import type { Buffer } from "./motions.ts";
import { clampNormal } from "./motions.ts";
import { VimMachine, type VimMode } from "./vim.ts";

export interface VimEditorOptions {
	/** Drawn before the first input line, e.g. "❯ ". Continuation lines are indented to match. */
	prompt?: string;
	/** Colors the border by mode; without it the host's border color stays. */
	borderColor?: (mode: VimMode) => ((text: string) => string) | undefined;
	onModeChange?: (mode: VimMode) => void;
}

/** DECSCUSR shapes: steady block in normal mode, steady bar while inserting, 0 = terminal default. */
const CURSOR_SHAPE: Record<VimMode | "default", string> = { normal: "\x1b[2 q", insert: "\x1b[6 q", default: "\x1b[0 q" };

/** The Editor fields this class reads and writes; they are private in pi-tui's typings. */
interface EditorInternals {
	state: { lines: string[]; cursorLine: number; cursorCol: number };
	renderedVisibleLineCount: number;
	lastAction: unknown;
	pushUndoSnapshot(): void;
	undo(): void;
	setCursorCol(col: number): void;
}

/** pi's editor with vim insert and normal modes, a mode-shaped hardware cursor and a prompt glyph. */
export class VimEditor extends CustomEditor {
	private mode: VimMode = "insert";
	private readonly vim = new VimMachine();
	private shapeWritten: string | undefined;

	constructor(
		tui: TUI,
		theme: EditorTheme,
		keybindings: KeybindingsManager,
		private readonly options: VimEditorOptions = {},
	) {
		super(tui, theme, keybindings, { paddingX: 0 });
		// The fake cursor is always a block; the terminal cursor can change shape.
		tui.setShowHardwareCursor(true);
	}

	getMode(): VimMode {
		return this.mode;
	}

	/** Hand the cursor shape back to the terminal, e.g. on shutdown. */
	restoreCursor(): void {
		this.tui.terminal.write(CURSOR_SHAPE.default);
		this.shapeWritten = undefined;
	}

	handleInput(data: string): void {
		if (this.mode === "insert") {
			if (matchesKey(data, "escape") && !this.isShowingAutocomplete()) {
				const { text, offset } = this.readBuffer();
				this.writeBuffer({ text, offset: clampNormal(text, offset - 1) });
				this.setMode("normal");
				return;
			}
			super.handleInput(data);
			return;
		}

		const printable = data.length === 1 && data >= " " && data !== "\x7f";
		if (!printable) {
			this.vim.reset();
			super.handleInput(data);
			return;
		}

		const result = this.vim.feed(data, this.readBuffer());
		if (!result) return;
		if (result.undo) this.internals.undo();
		if (result.buffer) this.writeBuffer(result.buffer);
		if (result.passthrough) super.handleInput(result.passthrough);
		if (result.mode) this.setMode(result.mode);
		this.tui.requestRender();
	}

	render(width: number): string[] {
		const color = this.options.borderColor?.(this.mode);
		if (color) this.borderColor = color;
		this.syncCursorShape();

		const prompt = this.options.prompt ?? "";
		const indent = visibleWidth(prompt);
		if (indent === 0) return super.render(width);

		const lines = [...super.render(Math.max(1, width - indent))];
		const bottom = this.internals.renderedVisibleLineCount + 1;
		const extend = this.borderColor("─".repeat(indent));
		return lines.map((line, i) => {
			if (i === 0 || i === bottom) return line + extend;
			if (i < bottom) return (i === 1 ? prompt : " ".repeat(indent)) + line;
			return line;
		});
	}

	private setMode(mode: VimMode): void {
		if (mode === this.mode) return;
		this.mode = mode;
		this.vim.reset();
		this.options.onModeChange?.(mode);
		this.tui.requestRender();
	}

	private syncCursorShape(): void {
		const shape = CURSOR_SHAPE[this.mode];
		if (!this.focused || shape === this.shapeWritten) return;
		this.tui.terminal.write(shape);
		this.shapeWritten = shape;
	}

	private get internals(): EditorInternals {
		return this as unknown as EditorInternals;
	}

	private readBuffer(): Buffer {
		const { lines, cursorLine, cursorCol } = this.internals.state;
		let offset = cursorCol;
		for (let i = 0; i < cursorLine; i++) offset += lines[i]!.length + 1;
		return { text: lines.join("\n"), offset };
	}

	private writeBuffer({ text, offset }: Buffer): void {
		const editor = this.internals;
		if (text !== this.getText()) {
			editor.pushUndoSnapshot();
			editor.lastAction = null;
			// A fresh state object keeps the undo snapshot intact.
			editor.state = { ...editor.state, lines: text.split("\n") };
			this.onChange?.(text);
		}
		const before = text.slice(0, offset).split("\n");
		editor.state.cursorLine = before.length - 1;
		editor.setCursorCol(before.at(-1)!.length);
	}
}
