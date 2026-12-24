# nexus-runtime-plugins

[![CI](https://github.com/gwnexus/nexus-runtime-plugins/actions/workflows/ci.yml/badge.svg)](https://github.com/gwnexus/nexus-runtime-plugins/actions/workflows/ci.yml)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE)
[![Node.js 22+](https://img.shields.io/badge/node-22%2B-green.svg)](https://nodejs.org)
[![OpenCode 1.14+](https://img.shields.io/badge/opencode-1.14%2B-black.svg)](https://opencode.ai)

OpenCode plugins for the [Nexus](https://nexus.gatewarden.eu) platform. This
repo has migrated to a runtime-neutral `core/` + `adapters/`
structure so plugins can also run under Claude Code; `nexus-session-guard`,
`nexus-headroom-intercept`, `nexus-compaction-plus`, `nexus-routing-guard`,
and `nexus-cost-control` are migrated (OpenCode + Claude Code adapters both
available for each). `nexus-attribution-headers` remains OpenCode-only by
design.

These plugins extend the coding agent with deep Nexus integration. Each plugin
targets a specific problem in the agent lifecycle: session continuity across
compaction events, cost visibility via session timeline recording, and context
budget management through pre-injection compression of Nexus MCP outputs.

Plugins not yet migrated are standalone `.ts` files — no build step, no
monorepo toolchain — and are independently installable via the OpenCode
auto-discovery mechanism (`.opencode/plugins/`). Migrated plugins (see
`core/` + `adapters/`) share core logic across runtime-specific adapters.

## Plugins

| Plugin | Version | Description |
| --- | --- | --- |
| [**Compaction Plus**](./adapters/opencode/compaction-plus/README.md) | `v1.8.7` | Preserves Nexus session context across compaction events (OpenCode + Claude Code adapters) |
| [**Cost Control**](./adapters/opencode/cost-control/README.md) | `v1.2.6` | Token usage and cost tracking via native runtime aggregation, with optional Helicone enrichment (OpenCode + Claude Code adapters) |
| [**Headroom Intercept**](./adapters/opencode/headroom-intercept/README.md) | `v0.5.26` | Pre-injection context compression for Nexus MCP tool outputs (OpenCode + Claude Code adapters) |
| [**Session Guard**](./adapters/opencode/session-guard/README.md) | `v1.2.4` | Enforces session append discipline after code-changing tool calls (OpenCode + Claude Code adapters) |
| [**Routing Guard**](./adapters/opencode/routing-guard/README.md) | `v1.1.1` | Detects model routing divergence between Nexus config and the effective provider catalog (OpenCode + Claude Code adapters) |
| [**Dispatch Inbox**](./adapters/claude-code/dispatch-inbox/README.md) | `v1.0.2` | Registers running sessions with the Nexus CLI's Dispatch runner and adds missed Dispatch notices at session start (Claude Code only) |
| [**Attribution Headers**](./600-attribution-headers/README.md) | `v1.0.0` | Injects session/actor attribution headers on outgoing requests to the Nexus gateway provider |

## Claude Code plugin marketplace

**`nexus-core` · [`plugins/nexus-core`](./plugins/nexus-core) · marketplace `gatewarden-nexus`**

The five migrated plugins are also
distributed as a single installable Claude Code plugin, `nexus-core`, via a
`.claude-plugin/marketplace.json` at the repo root:

```
/plugin marketplace add gwnexus/nexus-runtime-plugins
/plugin install nexus-core@gatewarden-nexus
```

`nexus-core` also ships four review agents (`architect`, `reviewer`,
`security-reviewer`, `documentation-reviewer`); since 1.2.0 it ships no
workflow skills. See
[`plugins/nexus-core/README.md`](./plugins/nexus-core/README.md) for install
options, the generated-bundle build step, and versioning/tagging
conventions. This is an addition to, not a replacement for, the individual
Claude Code adapters documented below -- installing them directly (copying
the adapter `.ts` files) remains supported for anyone who doesn't want the
full plugin/marketplace mechanism.

## Compaction Plus

**`v1.8.7` · [`adapters/opencode/compaction-plus`](./adapters/opencode/compaction-plus) (OpenCode) · [`adapters/claude-code/compaction-plus`](./adapters/claude-code/compaction-plus) (Claude Code)**

> Migrated to the `core/` + `adapters/` structure. State extraction,
> context building, and the Nexus API call live in
> [`core/compaction-plus/`](./core/compaction-plus), shared between both
> adapters. The Claude Code adapter is a `partial`-parity plugin per
> `capability-matrix.v1.json` -- `PreCompact`/`PostCompact` hook behavior
> across interactive vs. headless (`claude -p`) sessions has not yet been
> verified identical; see the Claude Code adapter README for details.

OpenCode compacts long conversations to manage context budget. During
compaction, the LLM generates a continuation summary from the conversation
history — but Nexus state (active session, open tasks, recent ADRs, project
directives) is not part of that history in a structured way, so it risks being
lost or summarized away.

This plugin solves that by hooking directly into the compaction lifecycle:

- **`experimental.session.compacting`** -- Before the LLM generates the
  continuation summary, the plugin injects structured Nexus context: active
  session ID, open tasks, recent ADRs, enabled directives, and key file paths.
  The compacted summary retains awareness of ongoing Nexus work.

- **`session.compacted`** -- After compaction completes, the plugin appends a
  `compaction` entry to the active Nexus session via MCP. This creates an
  auditable trail of compaction events in the session timeline.

**Required:** Nexus MCP server (`NEXUS_API_URL`, `NEXUS_PRIVATE_TOKEN`)

## Cost Control

**`v1.2.6` · [`adapters/opencode/cost-control`](./adapters/opencode/cost-control) (OpenCode) · [`adapters/claude-code/cost-control`](./adapters/claude-code/cost-control) (Claude Code)**

> Migrated to the `core/` + `adapters/` structure (the last plugin in this
> restructure pass). Credential resolution, state
> extraction, the Helicone client, formatting, and the Nexus API call live
> in [`core/cost-control/`](./core/cost-control), shared between both
> adapters. The Claude Code adapter is `partial` parity per
> `capability-matrix.v1.json` -- no idle-detection event exists in Claude
> Code, so cost recording happens around the `Stop` hook instead of
> `session.idle`, on a different cadence; the on-demand
> `nexus_cost_summary` tool is not implemented as a Claude Code hook (no
> custom-tool-registration mechanism there) and needs a Nexus-MCP-server-side
> follow-up, same as the headroom-intercept retrieval tool gap.

Makes token usage and cost visible in the Nexus session timeline by connecting
[Helicone](https://helicone.ai) -- an LLM observability proxy -- to the Nexus
session recording pipeline.

- **Session grouping** -- injects the active Nexus session ID as a
  `Helicone-Session-Id` property so every LLM call in a session is grouped and
  queryable in the Helicone dashboard.

- **`session.idle` recording** -- when the agent finishes a work burst, queries
  Helicone for cumulative token and cost data and appends a structured summary
  to the Nexus session timeline. Recording is debounced (5-minute minimum
  interval) to avoid timeline noise.

- **`nexus_cost_summary` tool** -- exposes an agent-callable tool for on-demand
  live cost snapshots at any point in a session.

**Required:** `HELICONE_API_KEY`, Nexus MCP server  
**Roadmap:** `v2.0.0` will read cost data from OpenCode native message data,
removing the Helicone dependency.

## Headroom Intercept

**`v0.5.26` · [`adapters/opencode/headroom-intercept`](./adapters/opencode/headroom-intercept) (OpenCode) · [`adapters/claude-code/headroom-intercept`](./adapters/claude-code/headroom-intercept) (Claude Code)**

> Migrated to the `core/` + `adapters/` structure. All policy,
> compression, cache, and credential-resolution logic lives in
> [`core/headroom-intercept/`](./core/headroom-intercept), shared between
> both adapters. The Claude Code adapter is a `full`-parity target per
> `capability-matrix.v1.json` (its `PostToolUse` hook natively supports
> replacing tool output); the retrieval tool
> (`nexus_headroom_intercept_retrieve`) is not implemented as a Claude Code
> adapter feature since no custom-tool-registration hook exists there — see
> the Claude Code adapter README for the follow-up needed on the Nexus MCP
> server side.

Nexus MCP tools can return large payloads -- `kb_memory` at `depth: deep`,
`dispatch_inbox` with many entries, `kb_search` result sets -- that consume
significant context budget before the agent can decide whether to compress
them. The Headroom MCP tools (`headroom_compress`, `headroom_retrieve`)
operate post-hoc: by the time the agent calls them, the original output is
already in the context window.

This plugin moves compression to the runtime layer via the `tool.execute.after`
hook, intercepting Nexus MCP outputs before they enter the agent context:

```
MCP tool executes -> result returned -> tool.execute.after fires
  -> plugin evaluates policy -> if threshold exceeded: store original,
    replace output with compact summary -> compact result enters context
```

Compression is policy-based and per-tool: each Nexus MCP tool has an explicit
action (`compress`, `passthrough`, `skip`) with a configurable token threshold
and compression profile. Originals are retrievable via the plugin's own
`nexus_headroom_intercept_retrieve` tool (in-memory + disk cache, 24h TTL).

**Default mode:** `observe` (metrics only, no mutation -- safe for all environments)  
**Transform mode:** requires `HEADROOM_MODE=transform`

## Session Guard

**`v1.2.4` · [`adapters/opencode/session-guard`](./adapters/opencode/session-guard) (OpenCode) · [`adapters/claude-code/session-guard`](./adapters/claude-code/session-guard) (Claude Code)**

> This plugin has been migrated to the `core/` + `adapters/` structure
> as the pilot. Shared trigger-detection logic lives in
> `core/session-guard/logic.ts`; the OpenCode and Claude Code adapters each
> wire it to their respective runtime hooks.

Agents frequently skip `nexus_session_append` calls after completing work
packages, leaving gaps in the session audit trail. This plugin detects
code-changing tool completions and reminds the agent to append a session entry
before proceeding.

- **`tool.execute.after`** -- detects trigger tools (`Edit`, `Write`,
  `MultiEdit`, mutating `Bash`, `nexus_task_create`, `nexus_adr_create`,
  `nexus_adr_decide`) and injects a `<system-reminder>` into tool output when
  `nexus_session_append` hasn't been called since the last user instruction.

- **`event (message.created)`** -- tracks user turn index to determine work
  unit boundaries. The reminder fires once per user turn until an append is
  recorded.

- **Bash heuristic** -- read-only commands (`cat`, `grep`, `git status`,
  `ls`, `npm ls`, etc.) are excluded from triggers to avoid false positives.

**Required:** Nexus MCP server (session must be active)

## Routing Guard

**`v1.1.1` · [`adapters/opencode/routing-guard`](./adapters/opencode/routing-guard) (OpenCode) · [`adapters/claude-code/routing-guard`](./adapters/claude-code/routing-guard) (Claude Code)**

> Migrated to the `core/` + `adapters/` structure. The pure
> divergence-detection function lives in
> [`core/routing-guard/`](./core/routing-guard), shared between both
> adapters. The Claude Code adapter is `partial` parity per
> `capability-matrix.v1.json`: there is no continuous in-session validation
> equivalent to OpenCode's `experimental.chat.system.transform`, so the
> Claude Code adapter only validates once at `SessionStart` -- this gap is
> disclosed rather than worked around. It reads its provider catalog and
> agent routing table from `.nexus/generated/routing-catalog.json` /
> `agent-routing.json`, confirmed live against `nexus-cli` v0.17.2 (2026-09-20);
> see the Claude Code adapter README.

Nexus writes agent-to-provider/model routing into a project's
`opencode.json`, but that routing can silently diverge from what the running
OpenCode instance can actually serve (merged global + project provider
catalog). This plugin detects the divergence directly from the running
server, at model granularity rather than provider granularity, since a
provider can be entirely valid while a single model id is wrong.

- **`experimental.chat.system.transform`** -- reliably informs the agent of
  any divergence and instructs it to relay the warning to the operator.

- **`tool.execute.after`** -- injects a deterministic, one-shot banner into
  the first tool call's output of the session when a divergence is detected.
  Silent when the config is clean; never repeats within a session.

- **Warning codes:** `unknown_provider` (provider absent from the instance
  catalog), `unknown_model` (provider present, model id not in its catalog).

**Required:** none (no Nexus MCP session needed)

## Dispatch Inbox

**`v1.0.2` · [`adapters/claude-code/dispatch-inbox`](./adapters/claude-code/dispatch-inbox) (Claude Code only)**

Lets the Nexus CLI's Dispatch runner (`nexus dispatch listen`) reach running
Claude Code sessions, so a new Dispatch or a reply shows up as a short notice
in the session without a manual sweep.

- **`SessionStart`** -- writes `~/.config/nexus/state/dispatch/sessions/<session_id>.json`
  (socket and messaging token of the session's cross-session inbox, mode
  0600, atomic). It then adds notices queued while no session ran as context,
  newest first, each exactly once.
- **`SessionEnd`** -- removes the session file.

The token never leaves the 0600 file. Notices never carry a Dispatch body;
notices that quote a peer-written title are fenced as untrusted data.

**Required:** Nexus CLI with `nexus dispatch listen` (the runner); Claude Code's cross-session inbox

## Attribution Headers

**`v1.0.0` · [`600-attribution-headers`](./600-attribution-headers)**

The Nexus gateway records usage events for cost and routing analytics, but
without session/actor attribution headers on the outgoing request, it has
no way to tell which OpenCode session or agent a given request belongs to.
This plugin closes that gap.

- **`chat.headers`** -- when the request is routed through the `nexus`
  provider, sets `x-nexus-session-id` always, plus either
  `x-nexus-primary-slot` (for `nexus-plan`/`nexus-act`/`nexus-review`) or
  `x-nexus-actor-slug` (for every other agent name, including OpenCode's
  own internal calls). Attribution-only; never used for routing or auth.

- **Provider-scoped** -- guards on the runtime shape of `input.provider`,
  which does not match the hook's documented TypeScript type (see the
  plugin README for the discrepancy). Never touches non-`nexus` providers.

**Required:** none (no Nexus MCP session needed)

## Installation

Each plugin is a single `.ts` file. Drop it into `.opencode/plugins/` and
OpenCode auto-discovers it on the next start.

```bash
# Example: install Compaction Plus (OpenCode adapter)
cp adapters/opencode/compaction-plus/nexus-compaction-plus.ts /path/to/project/.opencode/plugins/
```

Declare the SDK dependency in `.opencode/package.json`:

```json
{
  "dependencies": {
    "@opencode-ai/plugin": "^1.14.0"
  }
}
```

Set the shared environment variables:

```bash
export NEXUS_API_URL="https://nexus.gatewarden.eu"
export NEXUS_PRIVATE_TOKEN="nxs_pat_..."
```

See each plugin's README for plugin-specific configuration.

When using `nexus init` or `nexus pull`, recommended plugins are downloaded
automatically based on your project configuration.

## Environment layers

Every environment variable belongs to exactly one layer, and the layer decides
where it is set. `nexus run` injects `.env.nexus.local` into every agent
process, so that file holds the nexus layer only.

| Layer | Where | Purpose |
|---|---|---|
| nexus | `.env.nexus.local` (git-ignored, mode 600) | Nexus access for the CLI and agents |
| plugin | `.nexus/plugin.env` | Plugin tuning; written by `nexus pull`, do not edit by hand |
| operator | shell profile or `~/.config/nexus/` | Personal credentials and settings outside the repository |
| test | `.env.e2e` (git-ignored, mode 600) | Credentials for end-to-end runs |

Variables the plugins read:

| Variable | Layer | Read by |
|---|---|---|
| `NEXUS_API_URL` | nexus | all plugins that call the Nexus API |
| `NEXUS_PRIVATE_TOKEN` | nexus | all plugins that call the Nexus API |
| `NEXUS_PROJECT_ID` | nexus (optional) | dispatch-inbox, session-guard; falls back to `.nexus/AGENTS.md` |
| `NEXUS_TRUSTED_API_URLS` | operator | token pairing across config sources |
| `HELICONE_API_KEY` | operator | cost-control; or `helicone_api_key` in `~/.config/nexus/config.toml` |
| `HEADROOM_MODE`, `HEADROOM_REQUIRE_PREFLIGHT`, `HEADROOM_DEBUG`, `HEADROOM_RETRIEVAL_MAX_CHARS`, `HEADROOM_RETRIEVAL_MAX_LINES` | plugin | headroom-intercept |
| `NEXUS_ROUTING_GUARD_ENABLED`, `NEXUS_ROUTING_GUARD_CATALOG_PATH`, `NEXUS_ROUTING_GUARD_AGENTS_PATH` | plugin | routing-guard |
| `NEXUS_SESSION_GUARD_RELEASE_NUDGE` | plugin | session-guard |
| `NEXUS_DISPATCH_INBOX`, `NEXUS_DISPATCH_STATE_DIR` | plugin | dispatch-inbox |
| `NEXUS_AGENTIC_ROOT` | plugin | agent-observer |

Never put provider or tool keys (for example `GITHUB_TOKEN`) into
`.env.nexus.local`: every agent and every tool it starts would see them.

## Project Structure

```
nexus-runtime-plugins/
  600-attribution-headers/
    nexus-attribution-headers.ts -- plugin source
    README.md
  core/                            -- runtime-agnostic shared logic
    logger.ts
    state-store.ts
    session-guard/
      logic.ts
    headroom-intercept/
      types.ts
      policies.ts
      compression.ts
      store.ts
      structured-logger.ts
      config.ts
      engine.ts
    compaction-plus/
      types.ts
      config.ts
      state.ts
      api.ts
    routing-guard/
      types.ts
      detect.ts
      format.ts
      nexus-cli-catalog.ts
    cost-control/
      types.ts
      config.ts
      state.ts
      helicone.ts
      format.ts
      api.ts
    dispatch-inbox/
      types.ts
      sessions.ts
      notices.ts
  adapters/                        -- per-runtime hook wiring
    opencode/
      session-guard/
        nexus-session-guard.ts
        README.md
      headroom-intercept/
        nexus-headroom-intercept.ts
        README.md
      compaction-plus/
        nexus-compaction-plus.ts
        README.md
      routing-guard/
        nexus-routing-guard.ts
        README.md
      cost-control/
        nexus-cost-control.ts
        README.md
    claude-code/
      session-guard/
        nexus-session-guard.ts
        README.md
      headroom-intercept/
        nexus-headroom-intercept.ts
        README.md
      compaction-plus/
        nexus-compaction-plus.ts
        README.md
      routing-guard/
        nexus-routing-guard.ts
        README.md
      cost-control/
        nexus-cost-control.ts
        README.md
      dispatch-inbox/              -- Claude Code only
        nexus-dispatch-inbox.ts
        README.md
```

Session Guard, Headroom Intercept, Compaction Plus, Routing Guard, and Cost
Control are the plugins migrated so far: out of their flat
`400-session-guard/` / `300-headroom-intercept/` / `100-compaction-plus/` /
`500-routing-guard/` / `200-cost-control/` directories into `core/` +
`adapters/opencode/` + `adapters/claude-code/`. `600-attribution-headers` is
explicitly not ported to Claude Code and stays as the only flat plugin
directory. With Cost Control migrated, the per-plugin restructure is complete
pending the follow-ups flagged in each adapter's README.

## Requirements

- [OpenCode](https://opencode.ai) `v1.14+` with plugin support
- Node.js `>= 22` (for local typecheck)
- Nexus platform account with MCP access configured
- `NEXUS_API_URL` and `NEXUS_PRIVATE_TOKEN` environment variables
- `HELICONE_API_KEY` for `nexus-cost-control` (v1.0.x only)

## Development

```bash
# Install tooling
npm install

# Type-check all plugins
npm run typecheck

# Run tests
npm test

# Run tests in watch mode
npm run test:watch
```

## Related

- [nexus-cli](https://github.com/gwnexus/nexus-cli) -- Nexus command-line interface
- [nexus-mcp](https://github.com/gwnexus/nexus-mcp) -- Nexus MCP server
- [Gatewarden Nexus](https://nexus.gatewarden.eu) -- platform

## License

Apache-2.0 — Copyright 2025-2026 RELICFROG Holding UG, contributed by Patrick Paechatz. See [LICENSE](./LICENSE).
