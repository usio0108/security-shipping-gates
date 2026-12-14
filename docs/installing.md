# Installing

## Option A — as a Claude Code plugin (recommended)

This repo is both a plugin and its own marketplace source, via `.claude-plugin/plugin.json` and `.claude-plugin/marketplace.json`.

```
/plugin marketplace add usio0108/security-shipping-gates
/plugin install shipping-gates@security-shipping-gates
```

Claude Code auto-discovers the three skills under `skills/<name>/SKILL.md` — no further configuration needed. Restart the session, then run `/skills` to confirm `dep-vetting`, `secure-impl`, and `preflight-audit` appear in the list.

To update later:

```
/plugin marketplace update security-shipping-gates
```

## Option B — manual copy (any SKILL.md-compatible tool)

Works for tools that read `SKILL.md` directly (Claude Code, and others that adopt the same format) without the plugin/marketplace layer.

1. Copy each `skills/<name>/` folder into the tool's skills directory, keeping the folder name unchanged — it becomes the `/skill-name` command name.
   - Claude Code, per-project: `.claude/skills/`
   - Claude Code, global (all projects): `~/.claude/skills/`
   - Other tools: check that tool's current docs — paths differ and change between versions.
2. Keep the `---` frontmatter block at the top of each `SKILL.md`. Without it the skill can still be invoked manually with `/skill-name`, but the agent has no `description` to match against and won't load it proactively.
3. Keep each skill's `references/` or `scripts/` subfolder alongside its `SKILL.md` — the skill files link to them by relative path.

A same-named skill at the global level overrides the project-level one.

If your tool doesn't support `SKILL.md` yet, you can paste a skill's content into that tool's rules file (`AGENTS.md`, `GEMINI.md`, etc.) instead — but it then stays resident in context permanently, so this is only recommended for short-term, single-project use.

## Option C — npx skills (Claude Code, Cursor, Codex, Gemini CLI and others)

[`skills`](https://www.npmjs.com/package/skills) (from [vercel-labs/skills](https://github.com/vercel-labs/skills)) is a package manager for agent skills that supports dozens of AI agents. It clones this repo, finds each `SKILL.md`, and installs into whichever agent directories it detects on your machine — no manual copying.

```
npx skills add usio0108/security-shipping-gates
```

Installs into the current project. Add `-g` to install globally instead, so the skills are available in every project:

```
npx skills add usio0108/security-shipping-gates -g
```

Other flags:
- `--skill <name>` — install only one of the three skills (`dep-vetting`, `secure-impl`, or `preflight-audit`) instead of all three.
- `--agent <name...>` — target specific agents only, e.g. `--agent claude-code cursor codex`.
- `--all -y` (or `--skill '*' --agent '*' -y`) — install everything for every detected agent with no interactive prompts; use this for CI or headless setups.

Where files land: `skills` stages the skill into a canonical folder (`.agents/skills/<name>/` for project scope, `~/.agents/skills/<name>/` for `-g`), then links or copies it into each detected agent's own directory — for Claude Code that's `.claude/skills/<name>/` (project) or `~/.claude/skills/<name>/` (global), matching the paths in Option B above. On Windows, if directory symlinks aren't available it falls back to a plain copy automatically.

To update project-scoped skills, run `npx skills update`; for global skills, run `npx skills update -g`. To remove these skills, run:

```
npx skills remove dep-vetting secure-impl preflight-audit       # current project
npx skills remove -g dep-vetting secure-impl preflight-audit    # global
```

**Don't combine with Option A.** If you install via `/plugin` and also run `npx skills add ... -g` for Claude Code, you'll end up with the same skill registered twice. Pick one installation method per agent.

Requires Node.js (for `npx`). `dep-vetting` and `preflight-audit` bundle shell scripts that need `bash` and `curl` at runtime. On Windows, make sure Git Bash is on `PATH`, or run those scripts' checks manually.

## Platform notes

- **Windows**: File Explorer hides known extensions by default, so a file you create as `SKILL.md` may actually be `SKILL.md.txt`. Enable "File name extensions" in the View tab and check. If creating a `.claude` folder is refused, type `.claude.` — the trailing dot is stripped automatically.
- **macOS**: `.claude` is a hidden folder; reveal it in Finder with `Cmd+Shift+.`.
- **Path**: all platforms use `~/.claude/skills/` for the global directory; Claude Code resolves it itself. On Windows this is `C:\Users\<username>\.claude\skills\`.

## Verifying installation

Restart the session and run `/skills`. If a skill you installed doesn't appear, the common causes are: the file isn't named exactly `SKILL.md`, the folder is nested one level too deep or shallow, or the working directory at startup isn't the project root.

## Optional checks

The package checker needs Node.js for npm or Python 3 for PyPI. The skill inventory scanner requires Python 3. Missing tools mean unverified checks, not a pass. See [audit integration](audit-integration.md) for optional external review.
