# Submit an AI tool

Anyone can add an AI tool to the **AI Tools** app on Oni Blue: an agent, a command-line
tool or a desktop app. You add one small file, checks run on it, and the Oni Blue owner
approves it. It then shows under **Community** with your GitHub name.

## What we take

- An AI tool that runs on Linux and has a public project on GitHub.
- A file attached to one of that project's **GitHub releases**:
  - a command: the program itself, or an archive (`.tar.gz`, `.tgz`, `.tar.xz`, `.tar.zst`, `.tar.bz2`) with it inside;
  - an app with a window: an `.AppImage` or a `.deb`.
- It installs into the person's home folder, with no admin password.

Install scripts, commands to run and downloads from other places aren't accepted: the file
has no field for them. Is the tool from a known maker with its own installer?
[Open an issue](https://github.com/Onitsoga-Labs/oni-blue/issues/new) instead.

## Add yours

You can do all of this in the browser.

1. [Start a new file](https://github.com/Onitsoga-Labs/oni-blue/new/main/community/tools?filename=my-tool.json) and name it after your tool, such as `my-tool.json`.
2. Paste this and fill it in:

   ```json
   {
     "id": "my-tool",
     "name": "My Tool",
     "by": "Who makes it",
     "about": "One line on what it does.",
     "needs": "Free. Bring an AI service's API key.",
     "site": "https://example.com",
     "docs": "",
     "license": "MIT",
     "repo": "owner/project",
     "type": "cli",
     "command": "my-tool",
     "version": "1.4.0",
     "tag": "v1.4.0",
     "downloads": {
       "x86_64": {
         "file": "my-tool-1.4.0-linux-x86_64.tar.gz",
         "sha256": "the file's SHA-256: GitHub shows it next to the file on the release page",
         "program": "my-tool-1.4.0/my-tool"
       }
     },
     "submitted_by": "your-github-name"
   }
   ```

3. Choose **Propose changes**, then **Create pull request**.

| Field | What goes in it |
|---|---|
| `id` | Small letters, digits and `-`. The same as the file's name |
| `about`, `needs` | English, one line each. Oni Blue adds the other languages |
| `docs` | A web address, or `""` |
| `license` | Its short name, such as `MIT` or `Apache-2.0`. `""` if it's closed source |
| `type` | `cli` works in a terminal. `app` has its own window |
| `command` | What a person types to start it. It can't be a name another tool or the system uses |
| `downloads` | `x86_64`, `aarch64` (ARM) or both |
| `program` | The program's path inside the archive or `.deb`. Leave it out for an `.AppImage` or a bare program |

## What happens next

1. A comment on your pull request says what the checks found: the file, the project and its
   release, the checksum, and a virus scan. Fix what it lists by editing the file.
2. A second check installs it in a throwaway container and lists the files it made.
3. The owner reads it, and merges it or closes it.
4. It reaches everyone with a following Oni Blue update.

**New versions** need approval too. Once a day a bot looks for a newer release and opens a
pull request with the same checks. Until it's merged, people keep the version they have.
Keep your file names the same from release to release, apart from the version.

## What approval means

People get exactly the file that was approved: a download that changed later doesn't
install. It does **not** mean the program is safe. No check can prove that, and a tool runs
as the person who installs it. The app says so on every community tool.

To take a tool off the list, set `"withdrawn": true` in its file. It can't be installed any
more, and people who have it are told to remove it. Something wrong with a tool here?
[Open an issue](https://github.com/Onitsoga-Labs/oni-blue/issues/new).
