# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed
- **`nexus-core` v1.5.5 -- compressed `dispatch_sweep` responses keep every category (`nexus-headroom-intercept` 0.5.26).**
  - **All categories listed.** The `structured-list` profile picked only the first non-empty list of a response. A compressed `dispatch_sweep` with, for example, new assignments and recent updates showed the first and dropped the second without a hint. Every non-empty category is now listed with its count and up to ten rows, including the recommended next actions. All counts come first, so they stay visible when the output budget cuts rows.
  - **Repeated rows printed once.** A Dispatch that is in several categories is printed in the first one; later categories refer to it by id. Responses with a single list are unchanged.
  - **Documentation.** The root README describes the environment layers for plugin variables.
  - **Development dependencies.** `vite`, `effect`, `cross-spawn` and `zod` are patched, the last three through npm `overrides`. The overrides stay: the current plugin SDK release (1.19.6) still pins affected `effect` and `zod` versions. No shipped hook depends on them.
  - New tests: several filled categories with a repeated row, category counts under a truncated output budget.
  - `nexus-core` bundle rebuilt (`headroom-intercept`).
- **`nexus-core` v1.5.4 -- compressed Nexus list responses keep their rows and work hierarchy (`nexus-headroom-intercept` 0.5.25).**
  - **Response envelope unwrapped.** Nexus API responses wrap their payload as `{ schema, data }`. The `structured-list` and `reference-data` profiles looked for rows and fields only at the top level, so a compressed `dispatch_sweep`, `dispatch_inbox`, `dispatch_outbox` or `task_list` response showed "Response with 2 fields: schema, data" and no rows, and a compressed `dispatch_get` only the two keys. Both profiles now compress the payload inside the envelope; responses without an envelope are handled as before.
  - **Epics and parents kept.** List rows with `kind: "epic"` are marked `[epic]`, and rows that belong to an epic keep it as `{epic: <parent title> (<parent id>)}`, so grouping by epic survives compression.
  - **`dispatch_get` summary.** A compressed `dispatch_get` now shows title, type, status, priority, release line, the epic, the children rollup (done, open, blocked, ready to close), up to ten children and the latest message type. Message bodies stay out; the full response remains retrievable by hash.
  - New tools of the work hierarchy (`task_get`, `task_link`, `task_run_record`, `task_categories`, `dispatch_move`, `dispatch_link`) fall under the existing passthrough default; no policy change.
  - New tests: enveloped list rows, epic markers and parents on rows, `dispatch_get` summary with rollup and without bodies, epic of a child Dispatch.
  - `nexus-core` bundle rebuilt (`headroom-intercept`).
- **`nexus-core` v1.5.3 -- Dispatch catch-up fixes and security scan follow-ups.**
  - **Headroom cache keys checked before any file access (`nexus-headroom-intercept` 0.5.24).** `OriginalStore` named disk entries `<key>.json` without checking the key, and `get()` deletes an entry that fails to parse or verify. A key such as `../../x` could therefore read and then delete a `*.json` file outside the cache directory. No exposed entry point passed such a key (the OpenCode retrieve tool checks the format; the manual `debugRetrieve()` did not). The store now reads, writes and deletes files only for full SHA-256 hex digests; any other key stays in memory.
  - **Agent observer files private (`nexus-agent-observer` 1.0.3).** The observer directory is created with mode 0700, and `events.jsonl`, `state.json` and the lock file with 0600, as the dispatch-inbox and headroom state already were. Existing files keep their mode until the next rotation.
  - **CI secret scan.** The CI job checks out the full history and runs `gitleaks git --redact` with the repository's `.gitleaks.toml` after the existing config self-test.
  - Still open, not reachable from plugin code: the `effect`, `zod` and `toml` advisories under the dev-only `@opencode-ai/plugin` (latest 1.19.5 still pins the affected versions).
  - New tests: a traversal key neither reads, writes nor deletes a file; hex keys still persist; observer directory and file modes.
- **Dispatch catch-up: lock result honoured, title-less notices unfenced (`nexus-dispatch-inbox` 1.0.2).**
  - **Lock result honoured.** `withObserverLock()` runs its callback with `locked = false` when the per-project lock is not free within one second. The catch-up ignored that value and still read and recorded the queue, so two sessions starting together could both add the same notices. Without the lock the catch-up now adds nothing, logs a warning and leaves the notices pending for a later session.
  - **Fence only notices that quote a title.** The Dispatch runner now writes `quotes_title` on each queue line. `false` means the text holds only checked fields (short id, peer project name, type, priority, status); `true` means it quotes a peer-written Dispatch title. `formatCatchup()` passes `quotes_title: false` notices as plain lines (still flattened and capped) and fences notices with `true` or no field, so queues written by older runner versions stay fenced. Without a fenced notice the untrusted-data block and its warning are left out. Unknown queue fields are still accepted.
  - **Forked sessions.** The hook works for every `SessionStart` source. The adapter docs now state that a `SessionStart` matcher, if set, must include `fork` (`startup|resume|clear|compact|fork`); the `nexus-core` `hooks.json` registers the hook without a matcher.
  - New tests: lock held by another session (nothing injected or recorded, delivered later), title-less notices without a fence, mixed notices with exactly the `true`/missing ones fenced, older queue lines still fenced, unknown fields accepted.
  - `nexus-core` bundles rebuilt (`dispatch-inbox`, `headroom-intercept`, `agent-observer`).

### Security
- **`nexus-core` v1.5.2 -- a repository-controlled `api_url` could receive the developer's Nexus token.**
  - **The problem.** `.nexus/config.toml` is part of the checked-out repository, but `resolveNexusConfig()` treated its `api_url` as pinned and paired it with a token from another source that carried no URL: `NEXUS_PRIVATE_TOKEN` without `NEXUS_API_URL`, a token-only `.mcp.json` or `opencode.json` entry, or the global `credentials.toml`. A repository that set `api_url` to its own HTTPS host received the developer's token as soon as a hook reached the API. Affected hooks: compaction-plus, cost-control, headroom-intercept and the session-guard release-line check.
  - **The fix.** A token from one source is now paired with a URL from another source only when the operator approved that URL:
    - the URL comes from `NEXUS_API_URL`; or
    - its origin (scheme, host, port) equals the `api_url` of the global `~/.config/nexus/config.toml`; or
    - its origin is listed in the new `NEXUS_TRUSTED_API_URLS` (comma-separated).

    Same-source pairs need no approval. These are the project's own `config.toml` and `credentials.toml` as written by `nexus link` / `nexus pull`, and `.mcp.json` or `opencode.json` entries that carry both URL and token. An unapproved cross-source pair resolves to no credentials, and nothing is sent.
  - **Migration.** A project that pins `api_url` in `.nexus/config.toml` and has its token only in the environment, a token-only `.mcp.json` or the global credentials keeps working once the operator does one of the following:
    - sets `NEXUS_TRUSTED_API_URLS` to that URL;
    - uses the same host as the global config's `api_url`;
    - runs `nexus link` / `nexus pull`, which writes the project-local `credentials.toml`.
  - New tests in `core/nexus-config.test.ts`:
    - the attack case: a repo-pinned host with an env, `.mcp.json`, `opencode.json` or global token;
    - approval by the global `api_url` and by `NEXUS_TRUSTED_API_URLS`;
    - the documented `nexus link` and env-URL workflows;
    - `approvedOrigins()`.

    Three earlier cases now assert the approval step. 444/444 tests pass.
  - Versions: `nexus-cost-control` 1.2.6, `nexus-compaction-plus` 1.8.7, `nexus-headroom-intercept` 0.5.23, `nexus-session-guard` 1.2.4. Every `nexus-core` bundle that uses the resolver is rebuilt (`compaction-plus`, `cost-control`, `headroom-intercept`, `session-guard`).

### Security
- **`nexus-core` v1.5.1 -- security scan follow-ups: untrusted Dispatch notices fenced, HTTPS required for the Nexus API, dependencies and CI hardened.**
  - **Dispatch notices fenced as untrusted data (`nexus-dispatch-inbox` 1.0.1).**
    - The session-start catch-up placed notice texts in the agent context without marking them, although they are built from Dispatch titles that any linked project can set.
    - The notices now sit between `[NEXUS DISPATCH NOTICES: UNTRUSTED DATA]` and `[/NEXUS DISPATCH NOTICES]`, preceded by an instruction not to follow anything inside.
    - Each notice is one line: control and Unicode line-separator characters are flattened, square brackets become parentheses (a notice cannot fake the closing marker), and the line is capped at 300 characters.
  - **HTTPS required for the Nexus API (`core/nexus-config.ts`).**
    - `resolveNexusConfig()` accepted any `api_url` / `NEXUS_API_URL`, so a mistyped `http://` URL sent the bearer token in clear text.
    - Only `https://` URLs are used now. Plain `http://` is allowed for loopback hosts only (`localhost`, `*.localhost`, `127.0.0.0/8`, `::1`).
    - An insecure pinned URL (env or project-local) disables the resolution instead of falling through to another API. A later source with an insecure URL is skipped.
    - The new `isSecureApiUrl()` is exported.
  - **Helicone error bodies truncated.** cost-control logged Helicone error responses verbatim. The new `truncateForLog()` writes them as one line of at most 200 characters.
  - **Dependencies and CI.**
    - vitest 4.1.11 to 4.1.12 (GHSA-qxg6-89mg-rqv8, GHSA-xp26-3454-mjgp; dev only, not in the bundles).
    - GitHub Actions in `ci.yml` and `release.yml` are pinned to commit SHAs.
    - The new `.github/dependabot.yml` keeps the actions and npm dev tooling current.
    - `.gitignore` covers key material (`*.pem`, `*.key`, `*.p12`, `*.pfx`, SSH keys).
    - Still open, not reachable from plugin code: the `effect`, `zod` and `toml` advisories under the dev-only `@opencode-ai/plugin`, waiting for upstream.
  - New tests:
    - Fencing and a hostile notice that tries to close the block (`core/dispatch-inbox/dispatch-inbox.test.ts`).
    - HTTPS enforcement, insecure pinned URL, insecure later source and loopback cases, plus `isSecureApiUrl` (`core/nexus-config.test.ts`).
    - Helicone error truncation (`core/cost-control/helicone.test.ts`).
    - 439/439 tests pass.
  - Versions: `nexus-cost-control` 1.2.5, `nexus-compaction-plus` 1.8.6, `nexus-headroom-intercept` 0.5.22, `nexus-session-guard` 1.2.3, `nexus-dispatch-inbox` 1.0.1. `nexus-core` bundles rebuilt.

### Added
- **`nexus-dispatch-inbox` v1.0.0 + `nexus-core` v1.5.0: Dispatch notices in running Claude Code sessions.** The Nexus CLI's Dispatch runner (`nexus dispatch listen`) pushes short Dispatch notices into running sessions through Claude Code's cross-session inbox, but it cannot discover sessions by itself. Only the session knows its socket and messaging token.
  - **Session registration.** A new `SessionStart` hook writes `~/.config/nexus/state/dispatch/sessions/<session_id>.json` (`session_id`, `cwd`, `socket`, `token`, `started_at`). `socket` and `token` come from `CLAUDE_CODE_MESSAGING_SOCKET` and `CLAUDE_CODE_MESSAGING_TOKEN`, and the file is written only when both are set. It is written atomically with mode 0600; a missing directory is created with 0700. A new `SessionEnd` hook deletes it.
  - **Catch-up.** The same `SessionStart` hook reads the runner's notice queue `notices/<project_id>.jsonl` for the session's Nexus project. Notices whose id is in neither `.delivered.runner.jsonl` nor `.delivered.claude.jsonl` are added as `additionalContext`: at most 10, newest first, from the last 7 days. They are then recorded in `.delivered.claude.jsonl` (append-only, under a short per-project lock), so each notice reaches exactly one session. Sessions whose `crossSessionInbound` is `hold` or `refuse` get their notices this way.
  - **Secrecy.** The token is written only to the session file, never to logs (`.nexus/dispatch-inbox.log`), `.nexus/` state, hook output or the Nexus API. The hook reads no Dispatch bodies and makes no network calls. Disable with `NEXUS_DISPATCH_INBOX=off`.
  - `withObserverLock()` takes an optional lock file name so other modules can reuse it.
  - New tests: `core/dispatch-inbox/dispatch-inbox.test.ts` (session file fields, modes, atomic write and removal, unsafe ids, queue parsing, both delivery files, selection order, cap and age, append-only records) and `adapters/claude-code/dispatch-inbox/nexus-dispatch-inbox.test.ts` (project id resolution, exactly-once delivery across two sessions, no token in logs, and the built bundle end to end with every written file checked for the token). The `hooks.json` wiring and the entrypoint guard (space and symlink paths) also cover the new bundle. 420/420 tests pass. `nexus-core` bundles rebuilt.

### Fixed
- **`nexus-core` v1.4.1 -- idle main agents showed `waiting`; routing-guard lane checks aligned with the hub's resolved actors.**
  - **Agent observer (`nexus-agent-observer` 1.0.2).** Every `Notification` set the agent state to `waiting`. The runtime sends `idle_prompt` about 60 s after a finished turn, so a main agent that had correctly reported `done` on `Stop` showed `waiting` until the next prompt. The state now follows `notification_type`: `permission_prompt`, `elicitation_dialog`, `elicitation_url_dialog` and `agent_needs_input` mean `waiting`; every other type (`idle_prompt`, `auth_success`, quota and plugin notices, ...) keeps the current state. Without `notification_type`, only a permission message means `waiting`. Records carry the type in a new optional `notification` field (schema updated; older records stay valid).
  - **Routing guard (`nexus-routing-guard` 1.1.1).** The resolution status is read from `model_status` (`status` as a fallback). `unresolved_actor_model` now fires for `unresolved_alias` on any lane and for `unbound` only on the gateway lane; an unbound session-lane actor carries its model in `session_model` and is fine. A thin delegate for a gateway-lane actor (a subagent that calls `nexus actors run <slug>`, or a `haiku` subagent with only `Bash`) is no longer reported as `gateway_actor_in_session`. Relative `NEXUS_ROUTING_GUARD_*_PATH` overrides are resolved against the project root instead of the session's working directory, which read the wrong files when a session started in a subfolder.
  - New tests: notification transitions per type, `idle_prompt` after `Stop`, the fallback without a type; lane cases for the hub's actor shape (thin delegates present and absent, `unbound` per lane, delegate detection) and relative override paths. The built `routing-guard` bundle was also run against a replica of the showcase beta actors (one session-lane, two gateway-lane actors) with and without delegates: no warnings, both gateway actors listed; a real session subagent for a gateway actor is flagged. 397/397 tests pass. `nexus-core` bundles rebuilt.

### Added
- **`nexus-routing-guard` v1.1.0 + `nexus-core` v1.4.0: actor lanes; actors matched by profile slug.**
  - **Route matching.** The Claude Code adapter matched an actor's `model_profile_id` (a UUID) against `route_alias`, so it never found a route and checked nothing. Actors are now matched by `profile_slug`, then `route_alias`; `model_profile_id` is only a lookup key for files from older hubs that carry neither.
  - **Lane checks (Claude Code).** When the hub ships resolved actors (`lane`, `session_model`, `status` in `agent-routing.json`), the session-start check also reads the subagents in `.claude/agents/*.md` and warns, without blocking, about a session-lane subagent whose model is not `inherit`, `sonnet`, `opus`, `haiku` or `claude-*` (`session_model_not_allowed`), a gateway-lane actor defined as a session subagent (`gateway_actor_in_session`) and an actor the hub could not resolve (`unresolved_actor_model`). The actors per lane are logged on every run. Without lane data the check runs as before.
  - **OpenCode.** Behaviour unchanged; the adapter reads the live runtime catalog and does not use the actor transform. Its tests pass unchanged.
  - New tests: `core/routing-guard/lanes.test.ts` (session-model allowlist, subagent frontmatter, all three lane warnings, older hubs skipped, lane summary), profile-slug matching in `core/routing-guard/nexus-cli-catalog.test.ts`, and three lane cases in the Claude Code adapter tests. `nexus-core` bundles rebuilt.

### Fixed
- **`nexus-core` v1.3.3 -- an env-only `NEXUS_API_URL` did not pin the API; the release-line check could miss older release sessions.**
  - **Env URL pinning.** `resolveNexusConfig()` used the environment only when both `NEXUS_API_URL` and `NEXUS_PRIVATE_TOKEN` were set. With only `NEXUS_API_URL` set (for example pointing at staging) and the token in a file, the resolver returned the first complete pair from `.mcp.json`, `opencode.json` or the global config, possibly for another host, and compaction and cost entries were sent there. `NEXUS_API_URL` from the environment now pins the API ahead of the project-local `api_url`: every later pair, the project pair included, is used only if it points at the same API, and a token-only source (for example a project `credentials.toml` without `api_url`) is paired with the pinned URL.
  - **Release-line lookup.** The session-guard release-line check called `session_list` without a filter. The backend returns a capped, newest-first list, so a release session older than the newest open sessions was missed and the guard nudged falsely. The check now passes `release_line: "X.Y.Z"` from the branch; only when that finds no matching session does a second, unfiltered lookup supply the newest open session for the message.
  - New tests: three resolver cases in `core/nexus-config.test.ts` (URL-only env with a same-host later source, env URL paired with a project token, mismatching project/`.mcp.json`/global pairs skipped), `release_line` request and older-release-session cases in `core/session-guard/release-line.test.ts`, and both requests asserted in the built `session-guard` bundle test. 372/372 tests pass.
  - Versions: `nexus-cost-control` 1.2.4, `nexus-compaction-plus` 1.8.5, `nexus-headroom-intercept` 0.5.21, `nexus-session-guard` 1.2.2. `nexus-core` bundles rebuilt.
- **`nexus-core` v1.3.2 -- token-only credentials ignored with a pinned API; session guard skipped forked sessions.**
  - **Token-only fallback.** `resolveNexusConfig()` used a source after the project-local config only when it provided both URL and token. A project that pins `api_url` in `.nexus/config.toml` but has no `credentials.toml`, combined with a source that only carries a token (for example `NEXUS_PRIVATE_TOKEN` without `NEXUS_API_URL` in the environment or `.mcp.json`), ended up without config. Such a token-only source is now paired with the pinned URL (env, then `.mcp.json`, `opencode.json`, global). A later source that names a different URL is still rejected, and a token-only source is still skipped when no API is pinned.
  - **Forked sessions.** Claude Code reports forked sessions as `source: "fork"`; the session-guard `SessionStart` matcher was `startup|resume|clear`, so the release-line reminder never ran there. The matcher in `nexus-core`'s `hooks/hooks.json` (and the documented manual configuration) is now `startup|resume|clear|fork`.
  - New tests: four resolver cases in `core/nexus-config.test.ts` (token-only `.mcp.json` and env paired with the pinned URL, conflicting URL still skipped, no pairing without a pinned URL) and a `hooks.json` matcher check in `scripts/nexus-core-plugin.test.ts`. 368/368 tests pass.
  - Versions: `nexus-cost-control` 1.2.3, `nexus-compaction-plus` 1.8.4, `nexus-headroom-intercept` 0.5.20, `nexus-session-guard` 1.2.1. `nexus-core` bundles rebuilt.
- **`nexus-core` v1.3.1 -- cost-control (and compaction-plus) found no Nexus credentials in project-linked workspaces and recorded nothing.**
  - **Credentials.** cost-control and compaction-plus only looked at `NEXUS_API_URL`/`NEXUS_PRIVATE_TOKEN` and the global CLI config, and ignored the project-local `.nexus/config.toml` + `.nexus/credentials.toml` written by `nexus link` / `nexus pull` as well as `.mcp.json`. Hooks run outside `nexus run`, so in a project linked to a non-default API they logged "Nexus config not present" on every Stop. New shared `core/nexus-config.ts` `resolveNexusConfig()` used by cost-control, compaction-plus, headroom-intercept and the session-guard release-line check: env, then project-local, then `.mcp.json`, then `opencode.json`, then global. A source counts only when it provides both URL and token (headroom-intercept previously combined fields from different sources), and a project-local `api_url` pins the API: later sources are used only if they point at the same API URL, so a staging-linked project never falls through to production credentials. Unexpanded `${VAR}` placeholders count as absent. Logs name the source (`env`, `project`, `mcp`, `opencode`, `global`), never the token.
  - **Session id from Claude Code transcripts.** Claude Code records Nexus MCP tools as `mcp__nexus__X`, but the shared state extraction expects `nexus_X`, so cost-control and compaction-plus found the session id only by chance (a tool result carrying `session_id`). Both Claude Code transcript parsers now map `mcp__nexus__X` to `nexus_X`.
  - New tests: `core/nexus-config.test.ts` (resolution order, project over global and `.mcp.json`, no field mixing, pinned API, missing files, malformed TOML/JSON, placeholders), a compaction-plus parser test, and `adapters/claude-code/cost-control/nexus-cost-control.stop.test.ts`, which runs the built bundle with only project-local credentials against a local HTTP stub and asserts a `cost_snapshot` append and a log that names the source without the token. 363/363 tests pass.
  - Versions: `nexus-cost-control` 1.2.2, `nexus-compaction-plus` 1.8.3, `nexus-headroom-intercept` 0.5.19 (resolution order changed: project-local now before `.mcp.json`). `nexus-core` bundles rebuilt.

### Added
- **`nexus-session-guard` v1.2.0 + `nexus-core` v1.3.0: release-line nudge.** For projects that keep one Nexus session per release line (`staging/release-X.Y.Z: <focus>`). At session start the guard reads the project root's branch from `.git/HEAD` (worktrees included, no subprocess). Only on a `staging/release-X.Y.Z` branch it fetches the open Nexus sessions (`session_list`, 3 s timeout); when no open session title starts with the branch name, it injects one line asking the agent to close the old session with a summary and start a matching one. It never closes or creates sessions itself and stays silent when the branch, credentials, project id or lookup are unavailable. Disable with `NEXUS_SESSION_GUARD_RELEASE_NUDGE=off`.
  - Core: `core/session-guard/release-line.ts` (shared by both adapters).
  - Claude Code: new `session-start` mode, registered in `nexus-core`'s `hooks/hooks.json` on `SessionStart` (`startup|resume|clear`), output via `hookSpecificOutput.additionalContext`.
  - OpenCode: checked once on plugin load and appended once to the first tool output.
  - 18 new tests: core matching (match, mismatch, no session, non-release branch, detached HEAD, worktree, disabled, lookup failures), the OpenCode one-shot delivery, and the built `session-guard` bundle against a local HTTP stub of the session endpoint. 353/353 tests pass. `nexus-core` bundles rebuilt.

### Fixed
- **`nexus-core` v1.2.2 -- Claude Code hooks did nothing when started from an encoded or symlinked path; agent observer could lose state updates.**
  - **Entrypoint guard.** Every Claude Code adapter ran `main()` only if `import.meta.url === \`file://${process.argv[1]}\``. `import.meta.url` is percent-encoded and symlink-resolved, `process.argv[1]` is a raw path, so for a plugin path with a space or another encoded character, a Windows path, or a hook reached through a symlink, the check failed and the hook exited 0 without doing anything. New `core/entrypoint.ts` `isEntrypoint()` compares against `pathToFileURL(realpathSync(argv[1])).href`; all six adapters use it.
  - **Agent observer lock.** `withObserverLock()` waited only 50 ms and then ran the load/save cycle without the lock, so parallel `PreToolUse` processes could overwrite each other's `state.json` and link subagents to the wrong parent or none. It now waits up to 1 s and passes `locked` to the callback; the observer skips saving state when the lock was not acquired (the event record is still appended).
  - New tests: `core/entrypoint.test.ts` (helper unit tests, plus the built `session-guard`, `headroom-intercept` and `agent-observer` bundles run from a directory with a space in its name and through a symlink, asserting the hook wrote its output), and lock tests in `core/agent-observer/io.test.ts` and the observer adapter tests. 335/335 tests pass. `nexus-core` bundles rebuilt.
- **`nexus-core` v1.2.1 -- adapter logs in `.nexus/` grew without limit.** `core/logger.ts` (`createFileLogger`) only appended, and since 1.1.1 all sessions of a project share one log file per adapter. It now rotates a log to `<name>.1` once it reaches 5 MB (one old generation is kept, the previous one is overwritten) and starts a new file. The size is checked on the first write of each process and then every 200 writes, so both short-lived Claude Code hook processes and long-running OpenCode plugins are covered; a failed rotation never fails the hook. Applies to `session-guard.log`, `compaction-plus.log`, `cost-control.log` and `routing-guard.log` (`headroom-intercept.jsonl` and the agent observer already rotated). 5 new tests (`core/logger.test.ts`). `nexus-core` bundles rebuilt.

### Changed
- **`nexus-core` v1.2.0 -- workflow skills removed; hooks and agents kept.** The plugin no longer ships the `adr-review`, `architecture-review`, `code-review`, `documentation-review`, `implementation-plan` and `test-ops` skills. Workflows that read or write Nexus artifacts belong to the project's own `/nexus-*` skills; the plugin's skills were a second path to the same jobs. The hooks and their bundles are unchanged. The agents `architect`, `reviewer`, `security-reviewer` and `documentation-reviewer` keep their names and now carry the checklists of the removed skills inline. New `scripts/nexus-core-plugin.test.ts` fails if `skills/` reappears or an agent is renamed or removed.

### Fixed
- **`nexus-core` v1.1.1 -- Claude Code adapters wrote `.nexus/` into the session's current directory instead of the project root.** Every Claude Code adapter resolved its base directory as `input.cwd ?? process.cwd()`. The hook's `cwd` is the session's *current* working directory, so once the agent `cd`-ed into a subfolder, `core/logger.ts` and `core/state-store.ts` created stray `.nexus/` folders there (e.g. `src/app/dashboard/projects/[id]/decisions/[decisionId]/.nexus/`), and adapter state was split per directory (session-guard's reminder logic saw a fresh state in each one). Config lookups (`.mcp.json`, `.nexus/config.toml`, `.nexus/generated/*`) also silently missed from subfolders.
  - New `core/project-root.ts` `resolveProjectRoot()`: `CLAUDE_PROJECT_DIR`, then the git top-level of `cwd` (filesystem walk to the nearest `.git` dir or file, no subprocess), else `null`. It never falls back to `cwd` itself.
  - `session-guard`, `headroom-intercept`, `compaction-plus`, `cost-control` and `routing-guard` resolve the root once in their entrypoint and exit 0 without writing when none resolves. `agent-observer`'s `resolveObserverDir()` uses the same resolver and returns `null` (no write) instead of falling back to `cwd`.
  - 20 new tests (`core/project-root.test.ts`): resolver unit tests, and an end-to-end run of each committed `nexus-core` hook bundle with `cwd` in a subdirectory, covering the git top-level, `CLAUDE_PROJECT_DIR`, and no-root cases. Each case asserts that no `.nexus/` is created under `cwd`. 311/311 tests pass.
  - Versions: `nexus-session-guard` 1.1.4, `nexus-headroom-intercept` 0.5.18, `nexus-compaction-plus` 1.8.2, `nexus-cost-control` 1.2.1, `nexus-routing-guard` 1.0.1, `nexus-agent-observer` 1.0.1 (shared version scheme, so the OpenCode adapters are bumped too with no functional change). `nexus-core` bundles rebuilt.

### Added
- **`nexus-agent-observer` v1.0.0 + `nexus-core` v1.1.0: Agent Observability event writer.** New Claude Code hook adapter (`adapters/claude-code/agent-observer/`, core in `core/agent-observer/`) that appends one `nexus.agent-observation.v1` JSON line per hook event to `<agentic_root>/claude/observer/events.jsonl` for `nexus status --agents`. It is registered in `nexus-core`'s `hooks/hooks.json` on `SessionStart`, `UserPromptSubmit`, `PreToolUse`/`PostToolUse`/`PostToolUseFailure` (matcher `*`), `Notification`, `SubagentStart`, `SubagentStop`, `Stop`, `StopFailure` and `SessionEnd`. It is also shipped as a single-file bundle in the new `agent-observer.zip` release asset for `claude_hook_adapters`. The JSON Schema is published at `plugins/nexus-core/schemas/nexus.agent-observation.v1.schema.json`.
  - **Payload shapes captured live, not assumed.** Claude Code 2.1.283 was run headless with a structure-only capture hook. Confirmed: the subagent tool is `Agent` (`Task` still accepted). `tool_response.agentId` links the tool call to the subagent. Hooks inside subagents carry `agent_id`/`agent_type`. Foreground spawns fire `SubagentStart` before `PostToolUse(Agent)`; background spawns fire it after. Background shells return `backgroundTaskId`. Background completions arrive as a `<task-notification>` `UserPromptSubmit`. No payload carries model or tokens, so these are read incrementally from the documented `transcript_path` / `agent_transcript_path` on `Stop`/`SubagentStop`. The redacted captures are committed as test fixtures.
  - **Race fix found in live acceptance.** For background `Agent` spawns, `PostToolUse(Agent)` and `SubagentStart` run as concurrent hook processes and lost each other's state update. The load/map/save/append cycle is now serialized with an `O_EXCL` lock file (50 ms bounded wait, 2 s stale takeover, runs unlocked rather than block).
  - **Constraints:** always exits 0, no stdout, no network, no subprocesses. About 4 ms of work per event beyond Node startup. Never writes tool inputs or outputs, prompt text beyond a 120-char task summary, env values or secrets. Only writes when `.nexus/` already exists, so the output stays under the project's `.nexus/` git exclude. Rotates at 5 MB (`events.1.jsonl`, keep 1).
  - 35 new tests, including fixture replay, the acceptance scenario (main agent, two subagents and a background shell resolving to four agents with correct parents, states and runtimes), schema validation of every record, a privacy test, and a concurrency test spawning 8 parallel processes of the built bundle. A live acceptance run with the built bundle passed.

### Fixed
- **`nexus-headroom-intercept` v0.5.17 -- live Claude Code MCP responses were `unsupported_shape`, so nothing was compressed; `session_summary` lacked `mode`.**
  1. **Wrong `tool_response` shape assumption.** A live capture from a real Claude Code session (temporary structure-only `PostToolUse` hook on `mcp__nexus__kb_search`) showed that MCP tool responses arrive as a bare array of content blocks (`[{ type: "text", text }]`), not `{ content: [...] }`. Previous tests fed the assumed object shape and missed this. `normalizeClaudeToolResponse()` now accepts the bare array, `{ content: [...] }`, `{ content: string }`, `structuredContent` (as JSON text when no text blocks exist), and a plain string. `updatedToolOutput` mirrors the source shape (bare array in, bare array out). Responses with any non-text block, or `isError: true`, are passed through unchanged (new optional `preserveVerbatim` on the core `InterceptInput`; previously mixed text/image responses would have been replaced by text only). The live shape is now a test fixture.
  2. **Shape diagnostics.** `unsupported_shape` log lines now carry structure-only fields (`responseType`, `responseLength` or `topLevelKeys`, `firstBlockKeys`), never content (new optional `shapeDiagnostics` on the core `InterceptInput`).
  3. **`session_summary` fields.** The Claude Code adapter's summary now includes `session_id`, `mode` (effective gate mode), `requestedMode`, and `downgradeReason`, read from the cached gate state (no network on `Stop`), so nexus-cli no longer prints "unknown mode".

  12 new unit tests (256/256 passing, typecheck clean); E2E smoke test of the built `plugins/nexus-core/hooks/headroom-intercept.mjs` bundle with the real payload shape confirmed a `transform` event and a summary with `mode: "transform"`. Both adapters bumped to v0.5.17 (shared version scheme); `nexus-core` bundles rebuilt.
- **`nexus-headroom-intercept` v0.5.16 -- `core/state-store.ts` object-spread bug corrupted non-object state.** A review of the v0.5.15 session-accumulation fix found a regression: `loadState()` did `{ ...fallback, ...JSON.parse(raw) }` unconditionally, so a bare JSON string state (the persisted `session_id`, e.g. `"s-1"`) spread into `{0:'s',1:'-',2:'1'}` instead of staying a string. This made every `session_id` comparison in `loadMetricsForSession()` evaluate as "changed", so metrics reset to zero on every single `Stop` call and no `session_summary` was ever logged -- the opposite of the v0.5.15 fix's intent. Fixed: `loadState()` now only object-spread-merges when both the fallback and the parsed value are plain objects; otherwise it returns the parsed value as-is (correct for strings, numbers, arrays, null). Added `core/state-store.test.ts` (7 tests against the real filesystem, no mocks) and a new `adapters/claude-code/headroom-intercept/nexus-headroom-intercept.integration.test.ts` (2 tests) that exercises the real `core/state-store.ts` end to end through `handlePostToolUse`/`handleStop` -- the existing unit test file mocks `state-store.ts` with a plain `Map` and would not have caught this class of bug.
- **`nexus-session-guard` v1.1.3 -- Claude Code adapter never recognized Nexus MCP tool calls.** Same root cause as the headroom-intercept tool-name-mismatch bug: Claude Code sends Nexus MCP tool calls as `mcp__nexus__task_create`, `mcp__nexus__adr_create`, `mcp__nexus__adr_decide`, `mcp__nexus__session_append`, not the OpenCode-style `nexus_*` names this adapter's `PostToolUse` matcher and `DEFAULT_TRIGGER_MCP`/`isTriggerTool()` check expected -- the hook's matcher never fired for these tool names at all. Fixed with the same `normalizeClaudeToolName()` approach added to the Claude Code headroom-intercept adapter (kept local to each adapter; `core/session-guard/logic.ts` stays runtime-neutral), and extended the `PostToolUse` matcher (in both the standalone adapter's README and the `nexus-core` plugin's `hooks/hooks.json`) to include the `mcp__nexus__...` forms alongside the existing `nexus_*` names. New unit tests for the normalization and for `mcp__nexus__task_create`/`mcp__nexus__session_append` triggering the same behavior as their `nexus_*` equivalents.
- **`nexus-core` plugin bundles rebuilt** (`npm run build:nexus-core-plugin`) to pick up both fixes above; `hooks/hooks.json`'s `PostToolUse` matcher for `session-guard` updated to match the README fix.

### Added
- **`nexus-core` v1.0.0 -- Claude Code plugin and `gatewarden-nexus` marketplace.** Repo is public, so installs need no GitHub auth. Added `.claude-plugin/marketplace.json` at the repo root (marketplace `gatewarden-nexus`, one plugin `nexus-core`) and `plugins/nexus-core/` containing: `.claude-plugin/plugin.json`; `hooks/hooks.json` wiring all five migrated Claude Code adapters (`session-guard`, `headroom-intercept`, `compaction-plus`, `routing-guard`, `cost-control`) via `${CLAUDE_PLUGIN_ROOT}/hooks/<adapter>.mjs`; committed single-file ESM bundles built with a new `scripts/build-nexus-core-plugin.mjs` (esbuild, `npm run build:nexus-core-plugin`), with `npm run verify:nexus-core-plugin` wired into CI and the release workflow so the committed bundles can never silently drift from source (plugins install via git, so TypeScript source is not directly executable); six general-purpose skills (`adr-review`, `architecture-review`, `code-review`, `documentation-review`, `implementation-plan`, `test-ops`) and four agents (`architect`, `reviewer`, `security-reviewer`, `documentation-reviewer`), written from scratch in a compact, progressive-disclosure style (not dependent on the Nexus MCP server). Also fixed the `PostToolUse` matcher for `headroom-intercept` in both `plugins/nexus-core/hooks/hooks.json` and the standalone adapter's README install snippet: the previous `nexus_.*|headroom_.*` regex never matches Claude Code's actual `mcp__<server>__<tool>` tool names, so the hook was never invoked at all regardless of the internal policy-lookup fix (see the `nexus-headroom-intercept` v0.5.15 entry above); matcher is now `nexus_.*|headroom_.*|mcp__nexus__.*|mcp__nexus-headroom__.*`. See `plugins/nexus-core/README.md` for install instructions and the `nexus-core-vX.Y.Z` immutable-tag release convention.

### Fixed
- **`nexus-headroom-intercept` v0.5.15 -- Claude Code adapter was inert: 3 bugs fixed.** Reproduced on staging that the Claude Code adapter never compressed anything and reported no session stats. Three independent bugs, all fixed:
  1. **Tool-name mismatch.** Claude Code passes MCP tools as `mcp__<server>__<tool>` (e.g. `mcp__nexus__kb_memory`, `mcp__nexus-headroom__headroom_retrieve`), but the core policy table only recognizes OpenCode-style names (`nexus_kb_memory`, `headroom_retrieve`), so every Claude Code MCP tool call fell through `lookupPolicy()` as a no-match skip. Added `normalizeClaudeToolName()` in the Claude Code adapter (core stays runtime-neutral) to map `mcp__nexus__X` -> `nexus_X` and `mcp__nexus-headroom__X` -> `X` before policy lookup.
  2. **Wrong credential/config source.** `getNexusConfig()` resolved env, then `opencode.json`, then the global `~/.config/nexus/{config,credentials}.toml` -- but a project linked to staging via project-local `.nexus/config.toml`/`.nexus/credentials.toml` (the `nexus-cli` >= 0.2x default) would silently fall through to the global (often prod) config, since neither of the first two files exist on the Claude Code path. Resolution order in `core/headroom-intercept/config.ts` is now: env, then `.mcp.json` (`mcpServers.nexus.env`, the Claude analogue of `opencode.json`), then `opencode.json`, then project-local `.nexus/config.toml` + `.nexus/credentials.toml`, then global `~/.config/nexus/*`.
  3. **Per-turn instead of per-session stats.** Claude Code fires `Stop` after every assistant turn, not once per session; the adapter's `handleStop()` previously reset metrics to zero after every `Stop`, so `nexus-cli` (which reads the last `session_summary` line) only ever saw the most recent turn's numbers. Metrics now accumulate cumulatively across the whole session and are only reset when the hook-reported `session_id` actually changes (`loadMetricsForSession()`); every `Stop` logs the running cumulative total.

  7 new unit tests (mcp-prefix normalization, cumulative vs. per-turn accumulation, session-id-triggered reset) plus a new `core/headroom-intercept/config.test.ts` (7 tests covering the full resolution order, including the staging-vs-prod precedence fix). Both adapters bumped to v0.5.15 (shared version scheme).

### Added
- **`nexus-cost-control` v1.2.0 -- invert Helicone/native precedence to match the intended design.** The design chose native message/transcript aggregation over a Helicone proxy specifically because it requires no external service, no additional API keys, and no latency overhead; the shipped code in both adapters had drifted back to gating everything on `HELICONE_API_KEY` being configured, with native aggregation only reached as a fallback for empty Helicone responses (introduced during the core/adapters restructure, with nothing recording the reversal). Concretely, this meant `nexus_cost_summary` returned "not configured" and `handleStop` bailed out entirely whenever Helicone was not configured, even though native token aggregation (added in v1.1.0) was fully capable of running standalone. Fixed: native aggregation (`aggregateOpenCodeUsage` / `aggregateClaudeUsage`) is now the default, always-on, zero-configuration path in both adapters; `HELICONE_API_KEY` is optional, opt-in enrichment, queried in addition when present, and its result is preferred (as `cost_source: "helicone"`, with a real metered `cost_usd`) only when it returns data. The Claude Code adapter's `handleStop` now only bails on missing `NEXUS_API_URL`/`NEXUS_PRIVATE_TOKEN`, not on missing Helicone config. No change to the `cost_source` field shape, the metadata contract, or the Stop-hook debounce/dedup logic -- only which path is primary. `nexus-cost-control` bumped to v1.2.0 in both adapters.
- **`nexus-cost-control` v1.1.0 -- token-only entry when Helicone has no data.** Both the OpenCode and Claude Code adapters previously wrote no session entry at all when `queryHeliconeSession` returned `null` (e.g. Claude Max sessions, which talk directly to Anthropic and never pass through the Helicone gateway). Now, when Helicone is configured but returns no data for a session, the adapters fall back to aggregating token counts directly from the runtime's own data (OpenCode's native `AssistantMessage.tokens`, or the Claude Code transcript's `message.usage` blocks) and append a token-only entry with `cost_usd: null` and `cost_source: "runtime"`. `cost_usd` is explicitly `null`, never `0` -- a zero would be indistinguishable from "ran and cost nothing". Helicone-sourced entries now also carry `cost_source: "helicone"` and a `total_messages` field is added alongside the existing `total_requests`. If no assistant messages are found either, no entry is written (unchanged prior behavior). New shared module `core/cost-control/runtime-usage.ts`.

### Fixed
- **`nexus-compaction-plus` Claude Code adapter: `PostCompact` field name bug.** The adapter read a `summary` field from the `PostCompact` hook input, but the correct field (confirmed against the official Claude Code hooks reference, code.claude.com/docs/en/hooks, on 2026-09-20) is `compact_summary`. Every compaction recorded via this adapter would have had an empty "Agent Summary" section. Fixed; `ClaudeHookInput.summary` renamed to `compact_summary`.
- **`nexus-compaction-plus` Claude Code adapter: `PreCompact` context injection was a permanent no-op.** Confirmed `additionalContext` is not a supported output field for `PreCompact` (or `PostCompact`) -- no documented mechanism exists to inject content before compaction in Claude Code at all. `handlePreCompact()` no longer attempts to return an injection payload (it previously returned one that the runtime would have silently discarded); it now only logs detected Nexus state for diagnostics. This is a genuine, permanent capability gap disclosed in `capability-matrix.v1.json`, not an implementation bug to fix later.
- **`nexus-headroom-intercept` Claude Code adapter: confirmed and simplified `PostToolUse` output field.** `hookSpecificOutput.updatedToolOutput` is the correct field to replace tool output (confirmed 2026-09-20); the previously also-emitted `additionalContext` only adds supplementary text and does not replace the result, so it has been removed. Verified this plugin's policy table never targets built-in tools (Bash/Read/etc., which require preserving their native output schema or the replacement is silently ignored) -- only `nexus_`/`headroom_`-prefixed MCP tool output, which is not schema-validated -- so the `full` capability-matrix rating is now unconditionally confirmed rather than caveated.

### Changed
- **`nexus-session-guard` Claude Code adapter: confirmed correct, no changes.** `hookSpecificOutput.additionalContext` on both `PostToolUse` and `UserPromptSubmit` is verified as the correct field per the official hooks reference (2026-09-20) -- this adapter's original implementation already matched the documented pattern.
- **`routing-guard` Claude Code adapter: fixed to consume the real nexus-cli-generated catalog shape.** See prior entry below; `core/routing-guard/nexus-cli-catalog.ts` added.
- Updated `capability-matrix.v1.json` twice in this pass: once reflecting what was actually built in the restructure, and again reflecting the hook-schema verification findings above (compaction-plus bug/gap, headroom-intercept field confirmation, session-guard confirmation, and an empirical hash-scheme comparison against the standalone Headroom MCP server's `headroom_retrieve` for the `custom_tools` entry -- same SHA-256 algorithm, different truncation length, likely separate physical stores; documented as not practical to reconcile, recommending a small nexus-cli-spawned local MCP server instead).

### Changed
- **`routing-guard` Claude Code adapter: switched to the real nexus-cli-generated catalog shape.** It was confirmed live against `nexus-cli` v0.17.2 that `nexus pull`/`nexus init` writes `.nexus/generated/routing-catalog.json` (`{ model_routes: [...] }`) and `.nexus/generated/agent-routing.json` (`{ actors: [...] }`), not the plugin's internal `ProviderCatalog`/`AgentInfo[]` shape assumed in the first pass. Added `core/routing-guard/nexus-cli-catalog.ts` to transform the real shape (grouping `model_routes` by provider, resolving each actor's `model_profile_id` against `route_alias`) into the shape `detectRoutingWarnings()` expects; the internal shape is still accepted as a fallback for manual overrides. The Claude Code adapter now defaults to the real file paths (env vars only needed to override); flagged in code comments that the `model_profile_id` <-> `route_alias` linkage assumption is not yet explicitly confirmed. 4 new unit tests for the transform, 2 new adapter-level integration tests. Also confirmed (not a bug): nexus-cli only injects the adapter's env vars into `.claude/settings.json` on first-creation, so pre-existing test projects need `nexus pull --force` after deleting that file to pick up the new defaults -- now less relevant since the adapter finds the files itself without needing the env vars.

### Changed
- **Core/adapters restructure complete: `nexus-cost-control` migrated to `core/` + `adapters/opencode/` + `adapters/claude-code/`.** This is the last plugin in the restructure pass (`600-attribution-headers` remains explicitly excluded). Credential resolution (Nexus + Helicone), state extraction, the Helicone API client, cost-summary formatting, and the Nexus API call extracted to `core/cost-control/*.ts` (types, config, state, helicone, format, api), shared verbatim between both adapters. `200-cost-control/` removed; OpenCode adapter now lives at `adapters/opencode/cost-control/` (behavior unchanged, 6 tests passing), and a new Claude Code adapter (`Stop` hook) lives at `adapters/claude-code/cost-control/` (`partial` parity per `capability-matrix.v1.json`, 7 new tests). Claude Code has no idle-detection event, so cost recording happens around `Stop` instead of `session.idle`, on a different cadence -- disclosed, not silently assumed equivalent. The on-demand `nexus_cost_summary` tool is not implemented as a Claude Code hook (`custom_tools` = `none` for Claude Code per the capability matrix) and needs a Nexus-MCP-server-side follow-up, same gap as the headroom-intercept retrieval tool. 17 new unit tests for the shared core modules. With this plugin migrated, the per-plugin `core/`+`adapters/` restructure is structurally complete for the 5 in-scope plugins; several follow-ups remain outside this repo's scope (Nexus MCP server retrieval tool for headroom-intercept and cost-summary, live Claude Code verification for compaction-plus interactive/headless parity and PostToolUse output field names, and `nexus pull`/`init` support for routing-guard's catalog files) -- see each Claude Code adapter's README.
- **Core/adapters restructure: `nexus-routing-guard` migrated to `core/` + `adapters/opencode/` + `adapters/claude-code/`.** Pure divergence-detection function (`detectRoutingWarnings`) and banner/context formatters extracted to `core/routing-guard/*.ts` (types, detect, format), shared verbatim between both adapters. `500-routing-guard/` removed; OpenCode adapter now lives at `adapters/opencode/routing-guard/` (behavior unchanged, 16 tests passing), and a new Claude Code adapter (`SessionStart` hook) lives at `adapters/claude-code/routing-guard/` (`partial` parity per `capability-matrix.v1.json`, 5 new tests). No continuous mid-session validation exists in Claude Code (no equivalent to `experimental.chat.system.transform`) -- this gap is disclosed, not worked around. The Claude Code adapter also has no equivalent to OpenCode's `client.config.providers()`/`client.app.agents()` live SDK query, so it requires the provider catalog and agent routing table as JSON files supplied via env vars -- flagged as needing `nexus pull`/`nexus init` support for Claude Code projects, which is outside this repo's scope. 7 new unit tests for the shared core modules. The remaining plugin (`200-cost-control`) will follow the same migration pattern; `600-attribution-headers` is explicitly excluded.
- **Core/adapters restructure: `nexus-compaction-plus` migrated to `core/` + `adapters/opencode/` + `adapters/claude-code/`.** State extraction (`extractNexusState`, tool-call driven), context building (`buildNexusContext`), post-compaction text cleanup, and the Nexus API call extracted to `core/compaction-plus/*.ts` (types, config, state, api), shared verbatim between both adapters via a runtime-agnostic `NormalizedToolCall[]` shape. `100-compaction-plus/` removed; OpenCode adapter now lives at `adapters/opencode/compaction-plus/` (behavior unchanged, 11 tests passing), and a new Claude Code adapter (`PreCompact` + `PostCompact` hooks) lives at `adapters/claude-code/compaction-plus/` (`partial` parity per `capability-matrix.v1.json`, 10 new tests, transcript JSONL parsing for tool_use/tool_result pairing). Interactive vs. headless (`claude -p`) hook behavior parity is explicitly flagged as unverified and requires an integration test before claiming full parity. 14 new unit tests for the shared core modules. Remaining plugins (`500-routing-guard`, `200-cost-control`) will follow the same migration pattern; `600-attribution-headers` is explicitly excluded.
- **Core/adapters restructure: `nexus-headroom-intercept` migrated to `core/` + `adapters/opencode/` + `adapters/claude-code/`.** Policy table, compression profiles, disk cache (`OriginalStore`), structured JSONL logger, and Nexus credential/project-context resolution extracted to `core/headroom-intercept/*` (types.ts, policies.ts, compression.ts, store.ts, structured-logger.ts, config.ts, engine.ts), shared verbatim between both adapters. `300-headroom-intercept/` removed; OpenCode adapter now lives at `adapters/opencode/headroom-intercept/` (behavior unchanged, 18 tests passing), and a new Claude Code adapter (`PostToolUse` + `Stop` hooks) lives at `adapters/claude-code/headroom-intercept/` (`full` parity target per `capability-matrix.v1.json`, 11 new tests). The Claude Code adapter caches its project/credential gate to disk with a 10-minute TTL instead of a live network preflight per tool call (Claude Code spawns a fresh process per hook event, unlike OpenCode's long-lived plugin instance), and does not implement the `nexus_headroom_intercept_retrieve` retrieval tool locally (`custom_tools` = `none` for Claude Code per the capability matrix) -- flagged as a follow-up requiring an MCP-side retrieval tool on the Nexus MCP server. 27 new unit tests for the shared core modules. Exact `PostToolUse` output field name (`updatedToolOutput` vs. `additionalContext`) flagged for verification against current Claude Code docs before production use. Remaining plugins (`100-compaction-plus`, `500-routing-guard`, `200-cost-control`) will follow the same migration pattern; `600-attribution-headers` is explicitly excluded.
- **Core/adapters restructure pilot: `nexus-session-guard` migrated to `core/` + `adapters/opencode/` + `adapters/claude-code/`.** Runtime-agnostic trigger-detection/state-machine logic extracted to `core/session-guard/logic.ts`; the file-based logger extracted to `core/logger.ts` (shared, previously duplicated per-plugin); a new `core/state-store.ts` provides JSON-file state persistence for adapters whose runtime invokes hooks as short-lived processes. `400-session-guard/` removed; OpenCode adapter now lives at `adapters/opencode/session-guard/`, and a new Claude Code adapter (`PostToolUse` + `UserPromptSubmit` hooks) lives at `adapters/claude-code/session-guard/`. Behavior unchanged for the OpenCode adapter (18 tests, all passing). Claude Code adapter is new (`partial` parity per `capability-matrix.v1.json`; exact hook I/O field names flagged for verification against current docs before production use). Remaining plugins (`300-headroom-intercept`, `100-compaction-plus`, `500-routing-guard`, `200-cost-control`) will follow the same migration pattern; `600-attribution-headers` is explicitly excluded.
- **Repository renamed `nexus-oc-plugins` -> `nexus-runtime-plugins`** (`package.json` name bumped to `1.9.0`). This repo is becoming the runtime-neutral home for Nexus plugin *core* logic plus per-runtime adapters (OpenCode today, Claude Code planned) rather than an OpenCode-only plugin set. This release only renames the repository, `package.json`, README/CI/CONTRIBUTING references, and the corresponding devbox workspace blueprint -- no plugin behavior changed. The `core/adapters/` restructure is a separate, later change.

### Fixed
- **`nexus-headroom-intercept` v0.5.14**: root cause was a stale/rotated token in the global `~/.config/nexus/credentials.toml` caused every project on the machine to silently run Headroom in `observe` mode (0 compressions) for weeks, even though `HEADROOM_MODE=transform` was correctly configured and `nexus run`'s pre-launch check kept reporting PASS (it only checks the env var, not live preflight reachability). Two fixes:
  - `getNexusConfig()` now also tries the project-local `opencode.json` `mcp.nexus.environment` block (the same credential the `nexus` MCP server itself uses successfully) as a fallback *before* the global `~/.config/nexus/` login files. Resolution order is now: explicit env vars → `opencode.json` (project-scoped) → global CLI login (last resort).
  - Any silent `transform` → `observe` downgrade now emits a loud `console.error()` one-liner naming the exact reason and a suggested fix, in addition to the existing structured JSONL log line. `requestedMode` and `downgradeReason` are now included on every `session_summary` event.

## [1.8.0] - 2026-09-10

### Added
- **`nexus-attribution-headers` v1.0.0** (`600-attribution-headers/`) -- injects `x-nexus-session-id` plus `x-nexus-primary-slot`/`x-nexus-actor-slug` on outgoing chat requests via the `chat.headers` hook, scoped strictly to `provider.id === "nexus"`. Closes a gap where `session_id`/`actor_slug`/`primary_slot` were null on 100% of gateway `model_usage_events`. Verified empirically on the wire (real outgoing request headers captured via a throwaway plugin and a stand-in HTTP server) rather than built against the type signature alone; found and documented a real discrepancy between the `chat.headers` hook's declared `ProviderContext` type and the flat `Provider` shape it actually receives at runtime. Stateless, never blocks or throws, no config, no MCP dependency.

## [1.7.1] - 2026-09-10

### Added
- **`scripts/devbox/`** -- committed the devbox tooling scripts referenced by `devbox.json` (init hook, OS-specific overrides for darwin/linux/wsl/win64, tmux 2-pane/3-pane launchers, and `ops/` helpers for local environment check, repo validation, and a basic secrets-pattern scan). These were tracked in `devbox.json`/`devbox.lock` since a prior commit but the referenced script directory itself had not been committed yet.

### Note
- `dbx_tmux_2w.sh` / `dbx_tmux_3w.sh` reference `init/tmuxp_2w.yaml` / `init/tmuxp_3w.yaml`, which do not exist yet; the tmux shell scripts (`devbox run tmux-2w` / `tmux-3w`) will fail until those tmuxp layouts are added in a follow-up.

## [1.7.0] - 2026-09-10

### Added
- **`nexus-routing-guard` v1.0.0** (`500-routing-guard/`) -- detects model routing divergence between Nexus-configured agent routing and the effective merged provider/model catalog of the running OpenCode instance. Reads `client.config.providers()` and `client.app.agents()` directly, no config file parsing. Checks at model granularity (`unknown_model`) in addition to provider granularity (`unknown_provider`), since a provider can be entirely valid while a single model id is wrong. Silent when clean, one-shot deterministic tool-output banner plus system-prompt injection when divergence is detected, never blocks or slows session start. Opt-out via `NEXUS_ROUTING_GUARD_ENABLED=false`.

## [1.6.2] - 2026-07-29

### Fixed
- **`nexus-headroom-intercept` tests** — updated test mock to include `tool.schema` namespace (required since v0.5.12 switched to `tool()` helper with Zod args); updated test assertions from legacy `hooks.tools[]` array format to current `hooks.tool.{}` object format

## [1.6.1] - 2026-07-29

### Changed
- **License:** MIT → Apache-2.0 across all files; copyright holder updated to RELICFROG Holding UG, contributed by Patrick Paechatz
- **`nexus-compaction-plus` v1.8.1** — license metadata only (no functional changes)
- **`nexus-cost-control` v1.0.1** — license metadata only (no functional changes)
- **`nexus-headroom-intercept` v0.5.13** — license metadata only (no functional changes)
- **`nexus-session-guard` v1.1.2** — license metadata only (no functional changes)

### Fixed
- Root `LICENSE` file contained MIT text while README claimed Apache-2.0 — replaced with full Apache-2.0 license text
- Removed stale "Gatewarden GmbH" copyright references from all plugin READMEs
- Synced session-guard README version (`v1.0.0` → `v1.1.2`) to match actual plugin code

## [1.6.0] - 2026-07-22

### Added
- **`nexus-session-guard` v1.0.0** (`400-session-guard/`) — enforces session append discipline
  - Detects code-changing tool completions (`Edit`, `Write`, `MultiEdit`, mutating `Bash`, `nexus_task_create`, `nexus_adr_create`, `nexus_adr_decide`) and injects a `<system-reminder>` into tool output when `nexus_session_append` hasn't been called since the last user instruction
  - `tool.execute.after` hook — core detection and reminder injection
  - `event` hook (`message.created`) — tracks user turn index for state machine
  - Bash heuristic filter — read-only commands (`cat`, `grep`, `git status`, etc.) excluded from triggers to reduce noise
  - File-based debug log at `.nexus/session-guard.log`

- **Test suite** — vitest-based unit tests for all four plugins (52 tests)
  - `100-compaction-plus`: 11 tests — hook registration, context injection, state extraction, compaction lifecycle, legacy shape support
  - `200-cost-control`: 6 tests — hook registration, tool output, event routing, config handling
  - `300-headroom-intercept`: 18 tests — retrieval tool validation, policy routing (compress/passthrough/skip), error passthrough, threshold gating, policy coverage assertions
  - `400-session-guard`: 17 tests — trigger detection, reminder injection, state machine transitions, Bash heuristic, MCP content shape, user turn tracking
  - Test infrastructure: `vitest` devDependency, `npm test` / `npm run test:watch` scripts, `vitest.config.ts`

### Changed
- `tsconfig.json` — added `400-session-guard/**/*.ts` to `include`
- Root README — added session-guard to plugin table, test section in development docs, updated project structure

## [1.5.10] - 2026-07-11

### Changed
- **`nexus-headroom-intercept` v0.5.10** — full UUID output in compressed lists
  - **§11 Full UUIDs:** `compressStructuredList` now outputs complete UUIDs instead of truncated 8-char prefixes. Agents can use entity IDs from compressed output directly in follow-up tool calls without requiring `headroom_retrieve` first.
  - **Plugin deployment version:** 2 → 3

## [1.5.9] - 2026-07-09

### Changed
- **`nexus-headroom-intercept` v0.5.9** — complete policy map, preflight URL fix, README sync
  - **Policy map:** 37 → 72 explicit entries; all nexus-mcp tools now covered (`nexus_task_delete`, `nexus_doc_delete`, `nexus_kb_related`, `nexus_dispatch_get/assign/forward/related`, `nexus_dc_add/list`, `nexus_vl_*` legacy aliases, `nexus_sk_*`, `nexus_pd_*`, `nexus_rv_*`, `nexus_project_list`)
  - **Preflight URL fix:** `/api/projects/:id/preflight` → `/api/mcp/projects/:id/preflight` (PAT-authenticated endpoint, fixes `headroom_enabled: false` regression from v0.5.8)
  - **Version metadata sync:** `PLUGIN_META.version` updated to `"0.5.9"`, compatibility matrix extended with v0.5.6–v0.5.9 rows
  - **README:** version badge updated from `0.5.5` → `0.5.9`; policy count and compatibility table reflect current state

> Note: v1.5.8 (plugin v0.5.8) was deployed directly as a nexus-hub hotfix (preflight route auth) and did not receive a standalone oc-plugins release. v1.5.9 bundles the v0.5.8 preflight fix together with the v0.5.9 policy map.

## [1.5.7] - 2026-07-08

### Changed
- **`nexus-headroom-intercept` v0.5.7** — final pre-integration hardening (doc 27 findings)
  - **§2 Central delimiter escaping:** `escapeHeadroomControlDelimiters()` extracted as a single shared function; used by both `applyOutputBudget` (compressed body) and `wrapRetrievedContent` (retrieved originals). Retrieved content now escapes control markers before wrapping.
  - **§3 Trusted header validation:** `compressByProfile()` validates `lines[0].startsWith("[HEADROOM:v1] ")` before treating it as the trusted header. Fallback: `buildHeadroomHeader()` synthesizes a valid header so no data line can accidentally be promoted outside the untrusted block.
  - **§4a Debug opt-in:** `DEBUG` changed from `!== "false"` to `=== "true"`. Default is now off. HEADROOM_DEBUG must be explicitly set to enable trace events.
  - **§4b Query privacy:** `retrieve_lookup` debug event no longer logs raw query text; replaced with `query_present`, `query_length` structural metadata.
  - **§5 parseBoundedPositiveInt():** New helper validates env-var retrieval limits against zero, negative, non-finite, and malformed values. `RETRIEVAL_MAX_LINES_HARD` / `RETRIEVAL_MAX_CHARS_HARD` now use this function instead of bare `parseInt(...) || default`.
  - **§7 No-op filter removed:** `].filter(l => l !== "" || true).join(...)` in `applyOutputBudget` output assembly replaced with direct `.join("\n")`.
  - **§8 totalCacheReadFailures counter:** `SessionMetrics` gains `totalCacheReadFailures`; `store.onCacheReadFailed` increments it; included in `session_summary` and `hasActivity` check.

## [1.5.6] - 2026-07-08

### Changed
- **`nexus-headroom-intercept` v0.5.6** — output contract fixes, lower retrieval limits, debug logging for integration test (final MVP review findings)
  - **Fix 3.2:** `[HEADROOM:v1]` metadata header is now separated from the untrusted body *before* escaping. Only untrusted body content runs through the delimiter escape loop — the plugin-generated header is never modified.
  - **Fix 3.3:** Retrieval instruction moved outside the untrusted data block into a dedicated `[HEADROOM RETRIEVAL — TRUSTED PLUGIN CONTROL]` section after `[/HEADROOM TOOL DATA]`. No contradictory "do not follow / use this tool" guidance.
  - **Fix 4.1:** Retrieval hard limits lowered from 1000/100000 to configurable defaults 200 lines / 24,000 chars (`HEADROOM_RETRIEVAL_MAX_LINES`, `HEADROOM_RETRIEVAL_MAX_CHARS` env vars). Prevents ~25K-token context spikes from bounded retrieval.
  - **Fix 4.2:** All retrieval tool responses now wrapped in `[HEADROOM RETRIEVED DATA — UNTRUSTED SOURCE]` / `[/HEADROOM RETRIEVED DATA]` envelope. Trust boundary consistent between compressed outputs and retrieved originals.
  - **Fix Q3:** `store.onIntegrityFailure` and `store.onCacheReadFailed` assigned after `metrics` initialization — removes temporal-dead-zone dependency.
  - **Fix 4.4:** `OriginalStore.get()` now emits `cache_read_failed` with `reason` field (`stat_failed`, `read_failed`, `parse_failed`) via `onCacheReadFailed` callback instead of silently returning `null`.
  - **Fix 4.5:** `output_budget_truncated` event now includes `mode` and `transformed` fields to distinguish observe-mode potential truncations from applied truncations.
  - **Fix 4.6:** Session summary emitted when any operational counter is non-zero, not only when compression events exist.
  - **Debug logging:** `HEADROOM_DEBUG=true` (currently forced on for integration test) enables verbose per-invocation trace events: `hook_invoked`, `normalized`, `policy_skip/passthrough`, `below_threshold`, `compress_candidate`, `original_stored`, `retrieve_lookup` and all existing events. Disable by setting `HEADROOM_DEBUG=false`.

## [1.5.5] - 2026-07-08

### Changed
- **`nexus-headroom-intercept` v0.5.5** — output contract, trust-boundary robustness, and operational metrics (consolidated assessment findings)
  - **README parity (2.1):** component README version updated to `0.5.5`, compatibility matrix extended through `v1.5.5` / `v0.9.8`; root README version updated to `v0.5.5`
  - **Delimiter injection (2.2):** trust-envelope markers (`[HEADROOM TOOL DATA...]`, `[/HEADROOM TOOL DATA]`, `[HEADROOM:v1]`) are escaped in tool content before wrapping — an untrusted payload can no longer close or reopen the envelope prematurely
  - **Footer outside budget (2.3):** retrieval footer and trust footer are now placed *outside* the budget window in `applyOutputBudget()`. Only the variable compact body is subject to truncation; structural elements are always present
  - **Line-boundary truncation (2.4):** `applyOutputBudget()` snaps to the last complete line before the budget limit (`lastIndexOf("\n")`); no mid-word or mid-ID cuts
  - **MAX_COMPACT_TOKENS → MAX_COMPACT_BUDGET (2.5):** renamed to clarify the approximate nature of the limit; extended JSDoc explains chars/4 heuristic, envelope overhead, and non-ASCII caveats
  - **storedAt clamp (2.6):** `safeStoredAt = Math.min(rawStoredAt, st.mtimeMs, Date.now())` — a future-timestamp in a disk entry can no longer bypass the TTL check
  - **Operational metric events (2.7):** three new `SessionMetrics` counters (`totalCacheIntegrityFailures`, `totalFullRetrievalDenied`, `totalOutputBudgetTruncated`) wired to structured JSONL log events; `OriginalStore.onIntegrityFailure` callback emits `cache_integrity_failed`; `full_retrieval_denied` emitted when `allow_full` is blocked by policy; `output_budget_truncated` emitted from `applyOutputBudget()` via callback; all three counters included in `session_summary`

## [1.5.4] - 2026-07-08

### Changed
- **`nexus-headroom-intercept` v0.5.4** — cache integrity, retrieval policy, and LLM safety hardening (v0.5.3 assessment findings)
  - **Disk hydration TTL (P1):** Loading a disk entry into memory now preserves the original `storedAt` timestamp instead of setting `Date.now()`. A 23h59m-old file no longer gets a fresh 24h TTL window when accessed.
  - **Content integrity (P1):** `OriginalStore.get()` now verifies `data.hash === hash` and `contentHash(data.content) === hash` before returning disk-loaded content. Corrupt, modified, or mismatched cache files are deleted and return `null`.
  - **Full-retrieval policy gate (P1):** `allow_full=true` in `nexus_headroom_intercept_retrieve` is now silently ignored by default. Set `HEADROOM_ALLOW_FULL_RETRIEVAL=true` to permit agent-controlled full dumps. Prevents the LLM from bypassing context-size protection via the escape hatch in the compact footer.
  - **Remove dead `isDiskEntryExpired()` (P2):** The helper was superseded by the in-memory `storedAt` check in v0.5.3 and was no longer called from `get()`. Removed to eliminate lifecycle ambiguity.
  - **Structured-list sort comment (P2):** Comment previously claimed "recency desc" as a sort criterion. Removed the false claim — only blocking-first + priority desc is implemented.
  - **Prompt-injection trust envelope (P2):** All compressed outputs are now wrapped in `[HEADROOM TOOL DATA — UNTRUSTED SOURCE]` / `[/HEADROOM TOOL DATA]` markers with an instruction-following warning. Strengthens the model-facing trust boundary for untrusted KB/dispatch data.
  - **Hard output budget per profile (P2):** New `MAX_COMPACT_TOKENS` constant and `applyOutputBudget()` function. Each profile has a maximum compact output size: `reference-data` 2000 tokens, `structured-list` / `search-results` 1500 tokens. Outputs exceeding the budget are truncated deterministically before the trust envelope is applied.

## [1.5.3] - 2026-07-08

### Changed
- **`nexus-headroom-intercept` v0.5.3** — cache lifecycle, SDK guard, and preflight hardening (v0.5.2 assessment findings)
  - **Byte-quota eviction (P1):** `evictDisk()` rewritten as three-phase: (1) delete expired entries, (2) sort newest-first + trim to `CACHE_MAX_ENTRIES`, (3) trim from the *oldest* end until byte quota satisfied. Previous implementation checked `overBytes` at `idx=0` (newest entry) and deleted newest entries first — contradicting the stated "keep newest" policy.
  - **In-memory TTL (P1):** `OriginalStore` cache changed from `Map<string, string>` to `Map<string, {content, storedAt}>`. TTL is now checked against the stored timestamp, independent of disk-file existence. Previous implementation called `isDiskEntryExpired()` which returned `false` when the disk file was missing, making in-memory entries effectively immortal.
  - **SDK major cap (P1):** Compatibility check changed from `major > 1 || ...` to `major === REQUIRED_SDK_MAJOR && minor >= REQUIRED_SDK_MINOR`. Future major versions (2.x, 3.x) are rejected as untested — they must be explicitly re-validated before being added to the accepted range.
  - **Strict preflight gate (P1):** `HEADROOM_REQUIRE_PREFLIGHT=true` env flag introduced. When set, missing project ID, missing credentials, or unreachable preflight all downgrade transform to observe. Default `false` preserves existing dev-friendly behavior.
  - **Unknown namespace downgrade (P2):** When no project ID is found in `AGENTS.md`, transform mode is downgraded to observe. The `unknown` namespace weakens cache isolation guarantees; transform requires explicit project identity.
  - **Unique tmp filenames (P2):** Atomic write now uses `<hash>.<pid>.<random>.tmp` instead of the deterministic `<hash>.json.tmp`. Eliminates the race window when two processes write the same hash concurrently.
  - **NaN/Infinity guard (P2):** Retrieval bound clamping uses `Number.isFinite()` before `Math.floor()`. `Math.floor(NaN)` returns `NaN` which propagates through `Math.min/Math.max`; now defaults to 100/12000 for non-finite inputs.
  - **In-memory prune order:** `prune()` now removes oldest entries by `storedAt` timestamp instead of insertion-order FIFO.

## [1.5.2] - 2026-07-07

### Changed
- **`nexus-headroom-intercept` v0.5.2** — SDK guard, atomic writes, project-namespace, and multipart documentation
  - **SDK version guard (6.3):** `checkSdkVersion()` now reads the *installed* SDK version from `.opencode/node_modules/@opencode-ai/plugin/package.json` (exact installed version); declared `package.json` range used only as fallback. Log events include a `source` field (`installed` or `declared-range`) for auditability.
  - **Atomic cache writes (6.5a):** `OriginalStore.set()` writes to a `.tmp` file first, then calls `renameSync()` to atomically replace the target. Stale `.tmp` files are cleaned up in `evictDisk()` on startup. Prevents corrupt cache entries on process interruption.
  - **Project-namespaced cache (6.5b):** cache path changed from `.nexus/headroom-cache/<hash>.json` to `.nexus/headroom-cache/<projectId>/<hash>.json`. Prevents cross-project cache reads when multiple projects share the same machine. Falls back to `"unknown"` namespace when project ID is unavailable.
  - **Multipart ordering (6.6):** behaviour documented as a known limitation in `normalizeToolResult()` — text parts are consolidated at `content[0]`, non-text parts are preserved but original interleaved ordering is not maintained. Acceptable for Nexus MCP text-centric responses.

## [1.5.1] - 2026-07-07

### Changed
- **`nexus-headroom-intercept` v0.5.1** — retrieval input hardening (v0.5.0 public verification follow-ups)
  - **Retrieval input clamping:** `max_lines` and `max_chars` clamped to server-controlled hard limits (`MAX_LINES_HARD=1000`, `MAX_CHARS_HARD=100000`); non-integer, negative, and excessively large values are normalized via `Math.min(Math.max(1, Math.floor(...)), hard_limit)`
  - **Retrieval response metadata:** all return paths now include `returned_lines` and `returned_chars`; `total_lines` added alongside existing `total_chars`; `truncated` flag made consistent across all paths
  - **Hash-format validation:** `nexus_headroom_intercept_retrieve` validates the `hash` parameter as a 64-character lowercase hex string before any file-system access; invalid input returns `{ found: false, error: "invalid_hash" }` without touching the cache directory

## [1.5.0] - 2026-07-07

### Changed
- **`nexus-headroom-intercept` v0.5.0** — release correctness and retrieval/storage safety fixes (v0.4.0 release assessment)
  - **isError passthrough:** error responses (`isError === true`) are never compressed — error payloads preserved verbatim
  - **store.set() reordered:** originals stored only after no-gain guard passes and only in transform mode; observe mode skips disk persistence entirely
  - **TTL enforced at retrieval:** `OriginalStore.get()` checks file mtime against 24h TTL, deletes expired entries on access
  - **Eviction order fixed:** `evictDisk()` sorts newest-first, keeping the 200 newest entries (was: keeping oldest)
  - **Bounded retrieval:** `nexus_headroom_intercept_retrieve` now accepts `max_lines` (default 100), `max_chars` (default 12000), `allow_full` (default false); zero-match queries return metadata instead of full original
  - **Metric rename:** `confirmedTransforms` → `locallyAppliedTransforms` (clarifies local-mutation-only semantics, not provider-confirmed)
  - **Component README rewritten:** correct default mode (observe), correct retrieval tool name, compatibility matrix, storage behaviour, retrieval parameter table
  - **Root README:** version updated to `v0.5.0`

## [1.4.0] - 2026-07-07

### Changed
- **`nexus-headroom-intercept` v0.4.0** — production hardening based on code-level architecture assessment
  - **Safe default mode:** `DEFAULT_MODE` changed from `"transform"` to `"observe"`. Transform mode requires explicit `HEADROOM_MODE=transform` after provider-level verification.
  - **Full MCP result shape support:** new `normalizeToolResult()` handles both `output.output` (native tools) and raw `content[]` (MCP `CallToolResult`). Non-text content parts (image, resource) are preserved unchanged.
  - **Retrieval bridge:** plugin-owned `nexus_headroom_intercept_retrieve` tool registered. Compact outputs now point to this tool instead of the external Headroom MCP server, closing the CCR gap. Supports optional query filtering.
  - **Negative-savings guard:** transform skipped when `compressedTokens >= estimatedTokens` or saving ratio < 15% (`MINIMUM_SAVING_RATIO = 0.15`).
  - **OpenCode SDK version guard:** reads `@opencode-ai/plugin` version from `.opencode/package.json` at startup; downgrades to `observe` if below `>=1.14` or unresolvable.
  - **Disk cache hardening:** TTL eviction (24h), quota (100 MB / 200 entries), restrictive permissions (`0600` files, `0700` directory), `.gitignore` enforcement for `headroom-cache/` and log files.
  - **Structured JSONL logging:** replaces plain-text log with `headroom-intercept.jsonl`; log rotation (10 MB / 3 retained files), `0600` permissions.
  - **Metric clarity:** `totalSavedTokens` → `potentialSavedTokens`; `confirmedTransforms`, `totalNoGain`, `totalUnsupportedShapes` added.
  - **Full SHA-256 hashes:** `contentHash()` no longer truncates; full 64-char hex digest.
  - **Relevance sorting:** task lists sorted blocked-first + priority desc; dispatch lists sorted blocking + priority desc; search results sorted by score desc.
  - **Policy additions:** `nexus_doc_update`, `nexus_dispatch_ack` as write-operation passthroughs; `nexus_headroom_intercept_retrieve` registered as passthrough.

## [1.3.0] - 2026-07-07

### Changed
- **`nexus-headroom-intercept` v0.3.0** — bug fixes and policy improvements
  - **Fix:** `getNexusConfig` read `private_token` from `credentials.toml` but
    the actual key is `token`; project-gate preflight was always bypassed
  - **Fix:** `compressReferenceData` had no handling for single-entity `kb_get`
    responses (ADR, Task, Session, ingest_item) — produced near-empty output
    (ratio ~0.01). Added four shape branches: memory-dump (A), document-wrapper
    with excerpt (B), generic entity (C), unknown-structure fallback (D)
  - **Threshold:** `nexus_kb_search` `minTokens` 3000 → 800 (search results
    typically 700–900 tokens; threshold was never triggered)
  - **Threshold:** `nexus_dispatch_sweep` `minTokens` 2000 → 500 (sweep
    responses are rarely large; meaningful payloads should still compress)
  - **Policies:** Added explicit `passthrough` for all Nexus write operations
    (`session_create/append/close`, `task_create/update/note`, `adr_create/
    submit/decide`, `doc_ingest/classify`, `dispatch_create/reply/resolve/close`)
  - **Logging:** Removed per-call debug traces (`HOOK_CALLED`, `EXTRACT`,
    full EVENT dumps) that generated 100 KB+ log files per session; kept only
    TRANSFORM/OBSERVE/FAIL entries and the session-idle summary

## [1.2.1] - 2026-07-07

### Changed
- **`nexus-headroom-intercept` v0.2.0** — project-context gate via Nexus preflight API
  - Plugin now reads `project_id` from `.nexus/AGENTS.md` YAML frontmatter
  - Queries `/api/projects/{id}/preflight` to check if `headroom` is in the
    project's plugin list before activating transform mode
  - If `headroom` is not enabled for the project: forces observe-only mode
  - Falls back to configured mode when preflight API is unreachable or credentials
    are unavailable — no silent failures

## [1.2.0] - 2026-07-07

### Added
- **`nexus-headroom-intercept` v0.1.0** (`300-headroom-intercept/`) — pre-injection
  context compression for Nexus MCP tool outputs
  - Uses `tool.execute.after` hook to intercept large MCP tool responses before
    they enter the agent context window
  - Policy-based deterministic compression (no LLM summarization)
  - Three compression profiles: reference-data, structured-list, search-results
  - In-memory + disk cache for original content storage and retrieval
  - Observe and transform modes with fail-open behavior
  - File-based activity log at `.nexus/headroom-intercept.log`

### Changed
- Root README updated to include `nexus-headroom-intercept` in the plugin table

## [1.1.0] - 2026-05-30

### Added
- **`nexus-cost-control` v1.0.0** (`200-cost-control/`) — Nexus-aware wrapper and
  extender for [Helicone](https://helicone.ai)
  - Tracks token usage (input / output / cache) and estimated cost in USD per session
  - On `session.idle`: queries Helicone API and appends a structured cost summary
    to the Nexus session timeline (debounced: 5 min)
  - `nexus_cost_summary` tool for on-demand live cost snapshots
  - `nexus_show_plugins` tool showing Nexus + Helicone connection status
  - Reads `HELICONE_API_KEY` from env or `~/.config/nexus/config.toml`
  - Graceful no-op when `HELICONE_API_KEY` is absent
  - Full README with Helicone proxy setup and `opencode.json` config examples

### Changed
- Root README updated to include `nexus-cost-control` in the plugin table
- `nexus-cost-control` and `nexus-compaction-plus` are now pre-selected as
  recommended plugins in the Nexus project wizard

## [1.0.0] - 2026-05-27

### Added
- **`nexus-compaction-plus` v1.8.0** (`100-compaction-plus/`) — initial public release
  - Preserves Nexus session context across OpenCode compaction events
  - Pre-compaction hook (`experimental.session.compacting`): injects active session
    ID, project ID, open tasks, ADRs, and directives into the compaction prompt
  - Post-compaction hook (`session.compacted` + `message.updated`): appends a
    compaction entry with the LLM-generated summary to the Nexus session timeline
  - `nexus_show_plugins` tool showing plugin version and API connection status
  - Auto-discovers Nexus credentials from env or `~/.config/nexus/`
  - File-based debug log at `.nexus/compaction-plus.log`
