# Elfa AI Skills

Agent skills for the [Elfa `/v1` API](https://api.elfa.ai/llms.txt). Query deduplicated market
events, raw source items, storylines, arcs, calendar entries, and entities across crypto, equities,
commodities, and FX, or subscribe to real-time streams and signed webhooks.

Works with **Claude Code**, **OpenCode**, **Cursor**, **GitHub Copilot**, **Codex**, and any tool
that supports the [Agent Skills](https://agentskills.io) standard.

## Installation

### Quick (any agent)

```bash
npx skills add elfa-ai/skills
```

Installs the skill via the [Skills CLI](https://github.com/vercel-labs/skills); works with Claude
Code, Cursor, Windsurf, Codex, and [40+ other agents](https://github.com/vercel-labs/skills#supported-agents).
Add `--global` to install for all projects. Run `npx skills update` to refresh.

### Manual (spec-compliant `.agents/skills/`)

```bash
git clone https://github.com/elfa-ai/skills elfa-skills
cd elfa-skills

# Project-level (current directory only)
mkdir -p .agents/skills && cp -r skills/. .agents/skills/

# OR user-level (all projects)
mkdir -p ~/.agents/skills && cp -r skills/. ~/.agents/skills/
```

### Manual (agent-specific paths)

| Agent | Project-level | User-level |
| --- | --- | --- |
| Spec-compliant | `.agents/skills/` | `~/.agents/skills/` |
| Claude Code | `.claude/skills/` | `~/.claude/skills/` |
| OpenCode | `.opencode/skills/` | `~/.config/opencode/skills/` |

```bash
# Example: install all skills into Claude Code globally
mkdir -p ~/.claude/skills && cp -r skills/. ~/.claude/skills/
```

<details>
<summary>Cursor (uses rule format)</summary>

Cursor doesn't read `SKILL.md` directly; wrap each skill in an always-on rule:

```bash
for SKILL in skills/*/; do
  NAME=$(basename "$SKILL")
  mkdir -p .cursor/rules
  {
    echo '---'
    echo "description: \"$NAME\""
    echo 'alwaysApply: true'
    echo '---'
    cat "$SKILL/SKILL.md"
  } > ".cursor/rules/$NAME.mdc"
done
```

</details>

<details>
<summary>GitHub Copilot</summary>

```bash
for SKILL in skills/*/SKILL.md; do
  cat "$SKILL" >> .github/copilot-instructions.md
  echo >> .github/copilot-instructions.md
done
```

</details>

<details>
<summary>Codex (AGENTS.md)</summary>

```bash
for SKILL in skills/*/SKILL.md; do
  cat "$SKILL" >> AGENTS.md
  echo >> AGENTS.md
done
```

</details>

<details>
<summary>Claude Desktop (attach file)</summary>

1. Start a conversation in Claude Desktop
2. Attach `skills/elfa-ai/SKILL.md` as a file
3. Ask Claude to use the skill

For a bundled `.skill` package with the OpenAPI spec and helper script included, run
`./skills/elfa-ai/scripts/build-skill.sh` and attach the generated `dist/elfa-ai.skill` instead.

</details>

## Skills

| Skill | Description |
| --- | --- |
| [elfa-ai](skills/elfa-ai) | Elfa `/v1` API: deduplicated market events, incremental feed & SSE stream, raw source items, storylines, arcs, calendar, entity resolution, trending assets, signed webhooks, and account credit usage |

## Spec validation

Every skill in this repo follows the [Agent Skills](https://agentskills.io/specification.md)
directory format: `SKILL.md` at the skill root, optional `scripts/`, `references/`, and `assets/`
resources, and spec-compatible frontmatter.

Validate a skill before publishing changes:

```bash
uvx --from skills-ref agentskills validate ./skills/elfa-ai
```

## Get an API key

Register at **<https://go.elfa.ai/claude-skills>** (or **<https://dev.elfa.ai>**). Check your
current plan and credit balances at any time via `GET /v1/account/usage`, or read
**<https://api.elfa.ai/llms.txt>** for the concise `/v1` API guide.

Set the key as an environment variable:

```bash
export ELFA_API_KEY=your_key_here
```

## Example prompts

```
Check my Elfa account usage and remaining credits
```

```
What happened to ETH in the last 24 hours? Resolve the asset first and show the cited sources
```

```
Show me the top trending crypto assets over the last 24 hours
```

```
Search raw SEC filings and news items mentioning "spot etf" this week
```

```
List open storylines and the scheduled macro calendar entries coming up this week (including undated ones)
```

```
Create a webhook to https://example.com/hook for ETF events with at least 3 independent origins, then test it
```

```
Show me a curl command to stream /v1/events/stream with Last-Event-ID reconnect support
```

## Links

- [Elfa API Guide (`llms.txt`)](https://api.elfa.ai/llms.txt)
- [OpenAPI Spec (`/v1/openapi.json`)](https://api.elfa.ai/v1/openapi.json)
- [Elfa Documentation](https://docs.elfa.ai)
- [Developer Portal](https://dev.elfa.ai)
- [MCP Server (`@elfa-ai/mcp`)](https://github.com/elfa-ai/mcp)

## License

[MIT](LICENSE)
