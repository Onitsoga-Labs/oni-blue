# Never name the private benchmark

Owner rule (2026-11-28; made explicit 2026-12-08 after it reached commit messages):
The owner keeps one desktop as a private benchmark (ask the owner for its name; it is not written down here on purpose). Its name never appears in anything that leaves this
computer:

- files in the repo: code, comments, docs, the website, `web/PRODUCT.md`, `web/DESIGN.md`;
- commit messages (subject and body), branch names and tags;
- pull requests, issues and their comments;
- KanbanMCP cards and comments (the oni-blue board is public);
- release notes and anything a build ships.

When a comparison helps, write "another desktop" or describe what it does. In chat with
the owner, say "the benchmark".

**Hooks enforce it.** The shared `.git/hooks` (every worktree uses them) refuse:

- `pre-commit`: a staged line or file name with it;
- `commit-msg`: a message with it;
- `pre-push`: any pushed commit whose message or changes name it.

They're local only, so they don't cover CI or GitHub's web editor.

**History was rewritten on 2026-12-08.** `main` from `4354eb0` (2026-12-05) on, 88
commits, now `78e2b96` at the top. Branches made before then still carry the old
history. Bring their work back with `git cherry-pick` or `git rebase --onto origin/main`,
never `git merge`. The pre-push hook refuses a merge that brings old commits back.
