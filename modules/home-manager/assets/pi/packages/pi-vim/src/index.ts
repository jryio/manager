import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { VimEditor } from "./editor.ts";
import type { VimMode } from "./vim.ts";

export { VimEditor, type VimEditorOptions } from "./editor.ts";
export { VimMachine, type VimMode, type VimResult } from "./vim.ts";

/** Event bus channel carrying the current VimMode, for status lines and other extensions. */
export const VIM_MODE_EVENT = "vim:mode";

const MODE_COLOR: Record<VimMode, "success" | "accent"> = { insert: "success", normal: "accent" };

export default function vim(pi: ExtensionAPI) {
	let editor: VimEditor | undefined;

	pi.on("session_start", (_event, ctx) => {
		if (!ctx.hasUI) return;
		ctx.ui.setEditorComponent((tui, theme, keybindings) => {
			editor = new VimEditor(tui, theme, keybindings, {
				prompt: "❯ ",
				borderColor: (mode) => (text) => ctx.ui.theme.fg(MODE_COLOR[mode], text),
				onModeChange: (mode) => pi.events.emit(VIM_MODE_EVENT, mode),
			});
			pi.events.emit(VIM_MODE_EVENT, editor.getMode());
			return editor;
		});
	});

	pi.on("session_shutdown", () => {
		editor?.restoreCursor();
		editor = undefined;
	});
}
