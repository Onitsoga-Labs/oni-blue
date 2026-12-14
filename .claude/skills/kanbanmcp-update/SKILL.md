---
name: kanbanmcp-update
description: Update the installed KanbanMCP rule and skills. Fetches one index, compares each entry with the copy in this project, and replaces only the files that changed. Use when asked to "update the KanbanMCP rule", "update the skills", or when claim_next says the rules changed.
---

# Update the KanbanMCP rule and skills

The index lists every KanbanMCP rule and skill with its address and hash: https://kanbanmcp.com/agent/kanbanmcp_index.md

## Steps

1. Fetch the index. It is the only link you need.
2. Find each listed file in this project. Look where your tool keeps rules and skills (see https://kanbanmcp.com/agent/kanbanmcp_placement.md). A file you do not have is not installed. Skip it, and say so at the end.
3. Compare each installed file with the index. If you saved the hash when you installed the file, compare it with the index hash. If not, fetch the address and compare the texts.
4. If the file equals the indexed text, it is current. Leave it.
5. If it differs, fetch the address. Save the text byte for byte, with its source line. Do not merge or reword it.
6. Ask the person before you replace a file that has local edits. Show the difference first.
7. For each rule or skill that the board also lists (`kanbanmcp` and `kanbanmcp-manual`), call `rules` with the `ruleId` and the new hash. This records where you placed it.
8. Tell the person what you replaced, what was current, and what is not installed. Use one short table.

## Limits

- Replace only files from the index. Do not touch rules and skills that the workspace or board wrote.
- Do not install a file that is not there yet unless the person asks.
- Never write a token, key or password into a file.

## How to write

Write short. Use simple words and short sentences. Use 20 words or fewer in a sentence. Write one idea in each sentence. Use the active voice and the simple present or past tense.
Put the result first, then the reason, then what you need. Use a list for steps. Write 5 sentences or fewer in a comment, unless the card needs more. Keep tool names, file names and card numbers with their titles as they are.
