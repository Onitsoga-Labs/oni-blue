---
name: oni-team
description: Run the Oni Blue KanbanMCP board with persona sub-agents. Picks the right sub-agent, model and effort for each card, never above Opus, loads the right briefs, and keeps heavy builds to one at a time. Use with kanbanmcp-all-hands or kanbanmcp-work-as-persona, or when asked to "run the team", "work the board with sub-agents", "dispatch the personas" or "spawn agents for the cards".
---

# Oni team

This skill sits on top of `kanbanmcp-all-hands` and `kanbanmcp-work-as-persona`. Those say how to run the board. This one says which agent, model and effort each card gets, and how briefs work here.

## 1. Before the first claim

1. Call `get_context` with boardId `oni-blue` as the person. Read the workspace brief and the board brief.
2. Call `list_boards` and `find_cards` on `oni-blue`. Note which personas exist on the connection.
3. Ask the person once: "Run with sub-agents? How many at once?" Default is 4 at once, total. Never more than 8 without the person saying so.

## 2. Pick the agent

Each persona has a sub-agent type in `.claude/agents/`. Spawn it with the Agent tool and `subagent_type` set to that type.

| Persona | subagent_type | Kind | Default model | Default effort |
|---|---|---|---|---|
| Forge | `oni-forge` | Worker | opus | medium |
| Lumen | `oni-lumen` | Worker | sonnet | medium |
| Pilot | `oni-pilot` | Worker | sonnet | medium |
| Warden | `oni-warden` | Worker | opus | high |
| Medic | `oni-medic` | Worker | opus | medium |
| Radar | `oni-radar` | Worker | sonnet | medium |
| Scout | `oni-scout` | Coordinator | sonnet | low |
| Nova | `oni-nova` | Reviewer | opus | high |
| Scribe | `oni-scribe` | Worker | sonnet | medium |
| Clause | `oni-clause` | Worker | sonnet | medium |
| Sentinel | `oni-sentinel` | Comment only | opus | high |
| Mallory | `oni-mallory` | Comment only | opus | medium |
| Probe | `oni-probe` | Comment only | sonnet | medium |
| Pip | `oni-pip` | Comment only | haiku | low |

If a persona is not on the connection yet, skip its cards and say so in the report. Do not act as another persona to cover it.

Not used on this board: Brick (Forge does image work here) and Ledger (no billing). Do not assign them Oni Blue cards.

Kind is the persona's KanbanMCP level on this connection. Only Nova may mark work done. Scout (Coordinator) and Nova (Orchestrator) may edit, move and assign any card. Comment only personas can read, comment, raise and take reading claims, nothing more. A level is set per persona on the MCP connections page, not per board.

## 3. Set model and effort from the card

Start from the persona default. Then adjust by the card's `effort`, and pass `model` and `effort` on the Agent call.

| Card effort | Model | Effort |
|---|---|---|
| low | one step down from default (opus to sonnet, sonnet to haiku), never below the persona floor | low |
| medium | persona default | medium |
| high | opus | high |
| none set | judge from the card, write the effort on the card, then use this table | |

Floors and fixed cases:
- Nova, Sentinel and Warden never go below sonnet and medium. They guard review, security and the update path.
- Any card labelled `security`, `release` or `ci`, or that touches signing, `:stable` or rollback, runs on opus at high.
- Priority 2 or 3 never drops below the persona default.
- A card that failed before (prior runs in the claim) moves up one step.

## 4. Hard caps

- **Model cap is Opus.** Allowed models: `haiku`, `sonnet`, `opus`. Never `fable`, never `inherit`, never a model above Opus, even if a card asks.
- **Effort cap is high.** Use `xhigh` or `max` only when the person asks in chat for that card.
- One heavy job at a time: `scripts/build.sh`, `scripts/make-disk.sh`, `scripts/run-vm.sh` or a local `podman build`. The master holds the build slot and gives it to one sub-agent. Others wait or work cards that need no build. The owner's machine ran out of memory before.
- Never two Worker sub-agents on the same files. Batch cards that share files into one sub-agent.

## 5. Briefs

Every sub-agent reads these, in this order. The narrower one wins on how to work. The owner's word in chat wins over all.

1. **Workspace brief.** Shared by every board. Rules we never break.
2. **Board brief** (`oni-blue`). Stack, ethos, decisions, guardrails, team. Draft copy in `.claude/kanbanmcp/board-brief.md`.
3. **Persona brief.** From `get_context` with the persona.
   - Oni personas (Forge, Lumen, Pilot, Warden, Medic, Radar): if the board copy is empty, use `.claude/personas/<name>.md`.
   - Shared personas (Scout, Nova, Scribe, Sentinel, Mallory, Probe, Pip): their briefs are written for other products. Lines about KanbanMCP paths, migrations, agent-docs or billing do not apply here. The board brief's "Team on this board" says what each does here.

Keeping briefs in step:
- If a heartbeat returns `contextChanged`, the sub-agent calls `get_context` again.
- If the board brief or a persona brief differs from its file in `.claude/`, the board wins. Tell the person and offer to update the file.
- Change a brief only after the person approves the text. Save with `set_brief` or `update_persona`, acting as the person.

## 6. Spawn prompt

Give each sub-agent this, filled in. Keep it short. The agent file holds the rest.

```
Card: <ONI-n title> (cardId <id>). Batch: <ids or none>.
Persona: <Name>. runtimeHandle: <persona>-card-<n>.
Build slot: <yours | not yours, ask me first>.
Why this card now: <one line>.
Report back: card, result, open item, in 3 lines.
```

## 7. Report

After the run, give the person one table:

| Card | Persona | Model | Effort | Result | Open item |
|---|---|---|---|---|---|

Then list cards skipped because a persona is missing, and any brief that drifted.
