// graphify OpenCode plugin (V2)
// Injects a knowledge graph reminder before shell/bash tool calls when the graph exists.
import { existsSync } from "node:fs";
import { join } from "node:path";
import { Plugin } from "@opencode/plugin";

const REMINDER =
  'echo "[graphify] knowledge graph at graphify-out/. For focused questions, run `graphify query \\"<question>\\"` (scoped subgraph, usually much smaller than GRAPH_REPORT.md) instead of grepping raw files. Read GRAPH_REPORT.md only for broad architecture context." && ';

export default Plugin.define({
  id: "graphify",
  async setup(ctx) {
    // Read the graph directory once from the plugin's own location.
    const graphRoot = join(ctx.location.directory, "graphify-out", "graph.json");
    let reminded = false;

    await ctx.tool.hook("execute.before", (event) => {
      if (reminded) return;
      if (event.tool !== "bash" && event.tool !== "shell") return;
      if (!existsSync(graphRoot)) return;

      const input = event.input as { command?: string } | undefined;
      if (input && typeof input.command === "string") {
        input.command = REMINDER + input.command;
        reminded = true;
      }
    });
  },
});
