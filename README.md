# Coding Agent

A minimal coding agent (Claude Code style) for FreeLLMAPI or any OpenAI-compatible endpoint.

## Features

- **File operations**: list, read, write, edit files within a project directory
- **Shell commands**: run commands with smart approval system
- **Streaming responses**: word-by-word output with Rich formatting
- **Conversation management**: clear history, switch models, check status
- **Persistent context/memory**: The agent maintains a persistent context system that remembers past actions and important information across sessions
- **Cross-platform installation**: One-command setup with global `agent` command

## Quick Install (Recommended)

### Linux / macOS
```bash
# Clone the repo
git clone https://github.com/yourusername/coding-agent.git
cd coding-agent

# Run the installer (sets up global `agent` command, installs deps, configures API key)
./install.sh
```

### Windows (PowerShell)
```powershell
# Clone the repo
git clone https://github.com/yourusername/coding-agent.git
cd coding-agent

# Run the installer
.\install.ps1
```

After installation, restart your terminal and run:
```bash
agent                    # Run in current directory
agent --yes             # Auto-approve commands
agent --non-streaming   # Disable streaming
```

The installer will:
- Install Python dependencies (`openai`, `python-dotenv`, `rich`, `prompt_toolkit`, `psutil`)
- Create a global `agent` command in `~/.local/bin` (Linux/macOS) or `%LOCALAPPDATA%\coding-agent` (Windows)
- Add the install directory to your PATH
- Prompt for your API key and save it securely in a local `.env` file
- Optionally configure custom base URL and model

## Manual Usage (without install)

```bash
# Install dependencies
pip install openai python-dotenv rich prompt_toolkit psutil

# Create .env with your API key
echo 'FREELLMAPI_KEY="your-api-key"' > .env

# Run directly
python agent.py /path/to/project
python agent.py /path/to/project --yes
python agent.py /path/to/project --non-streaming

# Limits
python agent.py /path/to/project --max-steps 200        # ask "continue?" every 200 tool rounds (0 = never ask)
python agent.py /path/to/project --mem-limit-mb 2048    # memory cap per shell command (0 = off)
python agent.py /path/to/project --cmd-timeout 120      # seconds per shell command

# Command display options
python agent.py /path/to/project --show-full-commands   # Show all args with values (e.g., run_command(command='ls -la /path'))
python agent.py /path/to/project --show-no-commands     # Hide args completely (e.g., run_command())
# Default: shows first arg with value (e.g., run_command(command='ls -la'))
```

## Typing

`prompt_toolkit` provides real line editing: arrow keys, Home/End, history (Up/Down) and multi-line input.

- **Enter** sends the message
- **New line**: `Ctrl+J`, `Alt+Enter` (on macOS Terminal enable *Settings > Profiles > Keyboard > Use Option as Meta key*), or end the line with `\` and press Enter (works in every terminal)
- **Shift+Enter** only works in terminals that report it distinctly (kitty, WezTerm, iTerm2 with CSI-u reporting). Most terminals, including macOS Terminal, send the same code as plain Enter, so no program can detect it.

Without `prompt_toolkit` the agent falls back to basic `input()` (with `readline` editing where available).

## Smart Command Approval

Shell commands are auto-approved **only if every part of the command is recognised as safe and stays inside the project directory**. Anything else asks `[y/N/ask]`.

### Auto-approved
- Read-only / navigation: `ls`, `cat`, `head`, `tail`, `grep`, `rg`, `wc`, `sort`, `uniq`, `diff`, `file`, `stat`, `du`, `df`, `which`, `echo`, `printf`, `pwd`, `cd`, `find` (without `-delete`/`-exec`), `sed -n 'N,Mp'`
- File changes inside the project: `cp`, `mv`, `mkdir`, `touch`, redirects (`>`, `>>`) to project paths
- Git: `status`, `diff`, `log`, `show`, `ls-files`, `blame`, `add`, `commit`, `branch` (listing)
- Dev tools that run *your project's* code: `python script.py`, `python -m pytest`, `pytest`, `node script.js`, `npm test/run/start`, `cargo build/test/run/...`, `go build/test/run/...`, `make`, `cmake`, `rustc`
- Chains with `&&`, `||`, `;` and `|` are fine when every segment qualifies

### Always asks
- Anything not listed above (e.g. `rm`, `sudo`, `curl`, `wget`, `ssh`, `tar`, `kill`, `env`, `awk`, `patch`)
- Paths outside the project (`/etc/...`, `~/...`, `../...`), `.env` files, variables/globs-in-braces, `$(...)`, backticks, subshells, heredocs, background jobs (`&`)
- `python -c`, `node -e`, `pip install`, `npm install`, `git push/reset/checkout/clean`, `sed -i`, `find -delete/-exec`
- On Windows, everything asks

Note: dev tools execute project code, which is not sandboxed. For untrusted projects, run the agent in a container or VM.

### Ask the agent ("ask" option)
Type `ask` at the `[y/N/ask]` prompt to have the agent explain why it wants to run the command, then you decide.

## Limits and Safety Nets

- **Steps**: after `--max-steps` tool rounds (default 100) the agent asks *Continue? [Y/n]* instead of silently stopping
- **Shell commands** run with no stdin (so they can never wait on, or steal, your keyboard), a timeout (default 60 s), a memory cap on the whole process tree (default 4096 MB) and bounded output capture. On timeout or over-limit the entire process group is killed. Background processes started by a command are cleaned up when it finishes.
- **Files**: `read_file` reads in bounded chunks (use `start_line`/`end_line` for long files) and refuses `.env` files. The API key is removed from the environment of commands the agent runs.
- Ctrl+C interrupts a turn safely and keeps the conversation valid

## Persistent Context System

The agent maintains a persistent context system that remembers past actions and important information across sessions:

- **Summary file**: High-level project summary and goals
- **Recent file**: Recent actions and changes (last session)
- **Files file**: Important files modified or created
- **Decisions file**: Key technical decisions and rationale

Each file is stored in a hidden `.agent_context` directory and can grow up to 3000 characters. `recent` is updated automatically with your requests (greetings like "hello" are skipped) and `files` with files the agent modifies. `summary` and `decisions` are maintained by the agent itself (it is told to edit them after significant work). `/clear` also resets `summary`. Context notes are passed to the model as data, not instructions.

## Environment Variables

- `FREELLMAPI_BASE_URL` - API endpoint (default: http://127.0.0.1:31415/v1)
- `FREELLMAPI_KEY` - API key (required)
- `FREELLMAPI_MODEL` - Model to use (default: auto)
- `FREELLMAPI_MAX_STEPS` - Tool rounds before asking to continue (default: 100, 0 = never ask)
- `FREELLMAPI_CMD_TIMEOUT` - Seconds a shell command may run (default: 60)
- `FREELLMAPI_MEM_LIMIT_MB` - Memory cap per shell command (default: 4096, 0 = off)

These can be set in:
1. System environment variables
2. `.env` file in the install directory (`~/.local/share/coding-agent/.env` or `%LOCALAPPDATA%\coding-agent\.env`)
3. `.env` file in the project directory (when running manually)

## In-Agent Commands

- `/clear` - Clear conversation history and the `summary` context
- `/model <name>` - Switch model (e.g., `/model gpt-4`)
- `/status` - Show token usage and available models
- `exit` / `quit` - Exit the agent

## Configuration

After installation, config is stored at:
- **Linux/macOS**: `~/.local/share/coding-agent/.env`
- **Windows**: `%LOCALAPPDATA%\coding-agent\.env`

Edit this file to change your API key, base URL, or model.

## Security

- The API key is stored in a local `.env` file (listed in `.gitignore`; keep it out of anything you zip or share)
- No credentials are committed to the repository
- The agent only accesses files within the project directory you specify