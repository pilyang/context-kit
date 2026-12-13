# Agents: where skills and instruction files are read from

Checked against each tool's documentation in December 2026. Tools change; when the repository already has a working layout, follow the repository and not this table.

## Project skill directories

| Agent | Reads `.agents/skills` | Reads `.claude/skills` |
|---|---|---|
| Claude Code | No | Yes |
| Codex | Yes | Not documented |
| Gemini CLI | Yes (also `.gemini/skills`) | Not documented |
| GitHub Copilot | Yes (also `.github/skills`) | Yes |
| OpenCode | Yes (also `.opencode/skills`) | Yes |
| Amp | Yes | Yes |

No single directory is read by both Claude Code and Codex.

## Choosing the location

| Situation | Location |
|---|---|
| A skill directory already exists | Keep it |
| Claude Code only | `.claude/skills` |
| Other agents only | `.agents/skills` |
| Claude Code and others | `.agents/skills` holds the real directories; `.claude/skills/<name>` is a symlink to each |

Which agents are in use: what the user says comes first. Otherwise it is read from the repository: `CLAUDE.md` or `.claude/` means Claude Code; `AGENTS.md`, `.agents/`, `.codex/`, `.gemini/` or `.github/copilot-instructions.md` mean others. The agent running this skill counts too. When nothing indicates either, use the directory of the agent running this skill.

Creating the symlinks, one per skill, from the repository's top level:

```bash
mkdir -p .claude/skills
ln -s ../../.agents/skills/architectures .claude/skills/architectures
```

Claude Code discovers skills through such symlinks (verified with 2.1.346). Tell the user two things when symlinks are used:
- On Windows, git checks symlinks out as plain files unless symlink support is enabled. A team with Windows users can keep one location and accept that the other agent does not see the skills.
- Agents that read both directories may list each skill twice.

Some agents guard their own configuration directories. Codex (0.177, `workspace-write` sandbox) refuses writes under `.agents/` and `.git/` unless the user approves them, and a non-interactive run cannot approve. If a write to the skill location is refused, do not put the skills somewhere the agents will not read: tell the user which approval is needed, or prepare the files as a patch for them to apply.

Never move an existing skill directory or rename an existing skill. Instruction files and source comments cite the full path.

## Instruction files

| Agent | File |
|---|---|
| Claude Code | `CLAUDE.md` (root or `.claude/`). Import another file with a line `@AGENTS.md` |
| Codex | `AGENTS.md`, nested ones too. Combined size limit 32 KiB by default |
| Copilot, OpenCode, Amp | `AGENTS.md`; some also fall back to `CLAUDE.md` |
| Gemini CLI | `GEMINI.md`; `AGENTS.md` only when configured |

Where the workflow section goes:

| The repository has | Write the section to | Also |
|---|---|---|
| Only `CLAUDE.md` | `CLAUDE.md` | — |
| Only `AGENTS.md` | `AGENTS.md` | If Claude Code is used, propose a `CLAUDE.md` whose content is the line `@AGENTS.md` |
| Both, and `CLAUDE.md` imports `AGENTS.md` | `AGENTS.md` | — |
| Both, no import | `AGENTS.md` | Propose adding `@AGENTS.md` to `CLAUDE.md`. If the user declines, write the section to both |
| Neither | The file of the agent in use (`CLAUDE.md` for Claude Code, otherwise `AGENTS.md`) | Created with only this section |
| `GEMINI.md` | As above | Tell the user that Gemini CLI needs `AGENTS.md` added to its context file names, or the section copied |

The file the section is written to is the value of the `instruction-file` fill in the generated skills.

## Keeping generated skills portable

- Frontmatter has only `name`, `description` and `metadata`. Other keys are rejected by some clients.
- `name` equals the directory name: lowercase letters, digits and single hyphens.
- `description` is at most 1024 characters (characters, not bytes) and puts the main trigger first. Some agents shorten descriptions when many skills are installed.
- Links between documents are relative paths.
- The rules say "when the user invokes this skill by name" and never a tool's own syntax (`/name`, `$name`).
