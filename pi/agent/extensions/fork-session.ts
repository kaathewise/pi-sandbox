import { existsSync } from "node:fs";
import {
	type ExtensionAPI,
	type SessionEntry,
	SessionManager,
} from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";

const forkSessionParams = Type.Object({
	leafId: Type.Optional(
		Type.String({
			description:
				"Optional entry ID to fork at. Defaults to the end of the last completed turn (above the current user prompt).",
		}),
	),
	name: Type.Optional(
		Type.String({
			description: "Optional display name for the forked session.",
		}),
	),
});

const forkSessionOutput = Type.Object({
	sessionFile: Type.String(),
	sessionId: Type.String(),
	parentSessionFile: Type.String(),
	leafId: Type.String(),
	droppedEntries: Type.Number(),
});

interface ForkSessionDetails {
	sessionFile: string;
	sessionId: string;
	parentSessionFile: string;
	leafId: string;
	droppedEntries: number;
}

/**
 * Find the index of the end of the last completed turn on the active branch
 * (the latest completed assistant response without tool calls, plus any
 * immediately following non-message metadata such as model/thinking changes or
 * compaction entries before the next user message).
 */
function findLastCompletedTurnIndex(branch: SessionEntry[]): number {
	let lastCompletedIndex = -1;

	for (let i = 0; i < branch.length; i++) {
		const entry = branch[i];
		if (entry.type !== "message") {
			if (lastCompletedIndex === i - 1) {
				lastCompletedIndex = i;
			}
			continue;
		}
		if (entry.message.role !== "assistant") {
			continue;
		}
		const { stopReason, content } = entry.message;
		if (
			stopReason === "toolUse" ||
			stopReason === "error" ||
			stopReason === "aborted" ||
			(Array.isArray(content) && content.some((b) => b.type === "toolCall"))
		) {
			continue;
		}
		lastCompletedIndex = i;
	}

	return lastCompletedIndex;
}

export default function (pi: ExtensionAPI) {
	pi.registerTool({
		name: "fork_session",
		label: "Fork Session",
		description:
			"Create a clean forked copy of the current Pi session up to the end of the last completed turn (excluding the current user prompt and in-flight tool calls), or at an explicit leafId. Returns the new session file path to open with `pi --session <path>` (e.g., when launching a Herdr subagent).",
		promptSnippet:
			"Fork the current Pi session cleanly at the last completed turn for use with a subagent",
		promptGuidelines: [
			"Use fork_session before launching a subagent that needs the parent's conversation history, then pass the returned sessionFile to `pi --session <sessionFile>`.",
		],
		parameters: forkSessionParams,
		outputSchema: forkSessionOutput,

		async execute(_toolCallId, params, signal, _onUpdate, ctx) {
			if (signal?.aborted) {
				throw new Error("fork_session aborted");
			}

			const parentSessionFile = ctx.sessionManager.getSessionFile();
			if (!parentSessionFile || !existsSync(parentSessionFile)) {
				throw new Error(
					"Cannot fork session: current session is not persisted on disk (e.g., started with --no-session).",
				);
			}

			const branch = ctx.sessionManager.getBranch();
			if (branch.length === 0) {
				throw new Error("Cannot fork session: current session has no entries.");
			}

			const sourceSm = SessionManager.open(
				parentSessionFile,
				ctx.sessionManager.getSessionDir(),
				ctx.cwd,
			);

			let targetLeafId: string;
			let droppedEntries: number;

			if (params.leafId) {
				if (!sourceSm.getEntry(params.leafId)) {
					throw new Error(`Entry "${params.leafId}" not found in session ${parentSessionFile}.`);
				}
				targetLeafId = params.leafId;
				const idxInBranch = branch.findIndex((e) => e.id === params.leafId);
				droppedEntries = idxInBranch >= 0 ? branch.length - 1 - idxInBranch : 0;
			} else {
				const lastCompletedIndex = findLastCompletedTurnIndex(branch);
				if (lastCompletedIndex < 0) {
					throw new Error(
						"Cannot fork session: no completed turn exists before the current turn (start a fresh subagent instead, or pass leafId explicitly).",
					);
				}
				targetLeafId = branch[lastCompletedIndex].id;
				droppedEntries = branch.length - 1 - lastCompletedIndex;
			}

			if (!sourceSm.getEntry(targetLeafId)) {
				throw new Error(
					`Fork point "${targetLeafId}" has not been flushed to disk yet in ${parentSessionFile}.`,
				);
			}

			const sessionFile = sourceSm.createBranchedSession(targetLeafId);
			if (!sessionFile || !existsSync(sessionFile)) {
				throw new Error(
					"Cannot fork session: no conversation messages (user/assistant) exist up to the fork point.",
				);
			}

			const trimmedName = params.name?.trim();
			if (trimmedName) {
				sourceSm.appendSessionInfo(trimmedName);
			}

			const sessionId = sourceSm.getSessionId();
			const details: ForkSessionDetails = {
				sessionFile,
				sessionId,
				parentSessionFile,
				leafId: targetLeafId,
				droppedEntries,
			};

			return {
				content: [
					{
						type: "text",
						text:
							`Forked session created: ${sessionFile}\n` +
							`sessionId: ${sessionId}\n` +
							`leafId: ${targetLeafId} (dropped ${droppedEntries} trailing entr${droppedEntries === 1 ? "y" : "ies"})\n` +
							`Launch with: pi --session "${sessionFile}"`,
					},
				],
				structuredContent: details,
				details,
			};
		},
	});
}
