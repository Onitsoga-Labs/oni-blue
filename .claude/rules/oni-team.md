# Oni team: sub-agents on the Oni Blue board

- To work the `oni-blue` board with sub-agents, load the `oni-team` skill first. It maps each persona to its sub-agent in `.claude/agents/`, and each card to a model and effort.
- Model cap is Opus. Spawn sub-agents only with `haiku`, `sonnet` or `opus`. Never `fable`, never `inherit`, never above Opus.
- Effort cap is high. Use `xhigh` or `max` only when the owner asks in chat.
- Only one build or VM boot runs on this machine at a time.
- Briefs: workspace, then board, then persona. The narrower one wins on how to work. The owner wins over all.
