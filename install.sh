#!/usr/bin/env bash
# Install script for the coding agent - creates global `agent` command
# Works on Linux, macOS (bash/zsh)

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
AGENT_SCRIPT="$SCRIPT_DIR/agent.py"

# Installation directory (must be defined early for wrapper creation)
INSTALL_DIR="$HOME/.local/share/coding-agent"

echo -e "${BLUE}╔══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║         Coding Agent - Installation Script                   ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Check if agent.py exists
if [[ ! -f "$AGENT_SCRIPT" ]]; then
    echo -e "${RED}Error: agent.py not found in $SCRIPT_DIR${NC}"
    exit 1
fi

# Check Python and dependencies
echo -e "${YELLOW}Checking Python...${NC}"
if ! command -v python3 &> /dev/null; then
    echo -e "${RED}Error: python3 not found. Please install Python 3.8+${NC}"
    exit 1
fi

PYTHON_VERSION=$(python3 --version | cut -d' ' -f2)
echo -e "${GREEN}✓ Python $PYTHON_VERSION found${NC}"

# Install python dependencies
echo -e "${YELLOW}Installing Python dependencies...${NC}"
# Try pip3 with --break-system-packages (for PEP 668 managed Python), then try pipx, then virtualenv
USE_VENV=false
if pip3 install --quiet --break-system-packages openai python-dotenv rich prompt_toolkit psutil 2>/dev/null; then
    echo -e "${GREEN}✓ Dependencies installed (with --break-system-packages)${NC}"
elif command -v pipx &> /dev/null && pipx install --quiet openai python-dotenv rich prompt_toolkit psutil 2>/dev/null; then
    echo -e "${GREEN}✓ Dependencies installed via pipx${NC}"
else
    echo -e "${YELLOW}⚠ Could not install globally. Creating virtual environment...${NC}"
    VENV_DIR="$INSTALL_DIR/venv"
    python3 -m venv "$VENV_DIR"
    "$VENV_DIR/bin/pip" install --quiet openai python-dotenv rich prompt_toolkit psutil
    echo -e "${GREEN}✓ Dependencies installed in virtual environment${NC}"
    USE_VENV=true
fi

# Determine python command to use in wrapper
if [[ "$USE_VENV" == true ]]; then
    PYTHON_CMD="$INSTALL_DIR/venv/bin/python"
else
    PYTHON_CMD="python3"
fi

# Create the wrapper script
WRAPPER_PATH="$HOME/.local/bin/agent"
mkdir -p "$HOME/.local/bin"

# Write wrapper with expanded variables - use a temp file approach
cat > "$WRAPPER_PATH" << 'WRAPPER_EOF'
#!/usr/bin/env bash
# Wrapper script for the coding agent
# Runs the agent in the current working directory

AGENT_PY="__INSTALL_DIR__/agent.py"
PYTHON_CMD="__PYTHON_CMD__"

if [[ ! -f "$AGENT_PY" ]]; then
    echo "Error: Could not find agent.py at $AGENT_PY. Please reinstall."
    exit 1
fi

# Run agent in current directory with all arguments passed through
exec "$PYTHON_CMD" "$AGENT_PY" "$(pwd)" "$@"
WRAPPER_EOF

# Now replace placeholders - use different delimiter since path has /
# macOS sed requires -i '' for in-place
sed -i '' "s#__INSTALL_DIR__#$INSTALL_DIR#g" "$WRAPPER_PATH"
sed -i '' "s#__PYTHON_CMD__#$PYTHON_CMD#g" "$WRAPPER_PATH"

chmod +x "$WRAPPER_PATH"
echo -e "${GREEN}✓ Wrapper script created at $WRAPPER_PATH${NC}"

# Copy agent.py to a permanent location
mkdir -p "$INSTALL_DIR"
cp "$AGENT_SCRIPT" "$INSTALL_DIR/agent.py"
echo -e "${GREEN}✓ Agent script copied to $INSTALL_DIR${NC}"

# Check if ~/.local/bin is in PATH
if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    echo -e "${YELLOW}⚠ $HOME/.local/bin is not in your PATH${NC}"
    echo ""
    echo "Add this line to your shell config (~/.bashrc, ~/.zshrc, or ~/.profile):"
    echo -e "${BLUE}    export PATH=\"\$HOME/.local/bin:\$PATH\"${NC}"
    echo ""
    read -p "Add it now? [y/N] " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        SHELL_RC=""
        if [[ -n "$ZSH_VERSION" ]]; then
            SHELL_RC="$HOME/.zshrc"
        elif [[ -n "$BASH_VERSION" ]]; then
            SHELL_RC="$HOME/.bashrc"
        else
            SHELL_RC="$HOME/.profile"
        fi
        echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$SHELL_RC"
        echo -e "${GREEN}✓ Added to $SHELL_RC${NC}"
        echo -e "${YELLOW}Run 'source $SHELL_RC' or restart your terminal${NC}"
    fi
fi

# Setup .env with API key
echo ""
echo -e "${YELLOW}Setting up API key...${NC}"
ENV_FILE="$INSTALL_DIR/.env"

if [[ -f "$ENV_FILE" ]]; then
    echo -e "${GREEN}✓ .env already exists at $ENV_FILE${NC}"
    read -p "Overwrite? [y/N] " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "Keeping existing .env"
    else
        setup_env=true
    fi
else
    setup_env=true
fi

if [[ "$setup_env" == true ]]; then
    echo ""
    echo "Get your API key from: https://freellmapi.example.com (or your provider)"
    read -p "Enter your FREELLMAPI_KEY: " -s API_KEY
    echo
    if [[ -n "$API_KEY" ]]; then
        echo "FREELLMAPI_KEY=$API_KEY" > "$ENV_FILE"
        echo -e "${GREEN}✓ API key saved to $ENV_FILE${NC}"
    else
        echo -e "${YELLOW}No key entered. You can add it later by editing $ENV_FILE${NC}"
    fi
fi

# Optional: Set base URL and model
read -p "Set custom FREELLMAPI_BASE_URL? [y/N] " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    read -p "Enter base URL (default: http://127.0.0.1:31415/v1): " BASE_URL
    if [[ -n "$BASE_URL" ]]; then
        echo "FREELLMAPI_BASE_URL=$BASE_URL" >> "$ENV_FILE"
        echo -e "${GREEN}✓ Base URL saved${NC}"
    fi
fi

read -p "Set custom FREELLMAPI_MODEL? [y/N] " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    read -p "Enter model (default: auto): " MODEL
    if [[ -n "$MODEL" ]]; then
        echo "FREELLMAPI_MODEL=$MODEL" >> "$ENV_FILE"
        echo -e "${GREEN}✓ Model saved${NC}"
    fi
fi

echo ""
echo -e "${GREEN}╔══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║  Installation complete!                                       ║${NC}"
echo -e "${GREEN}╚══════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo "Usage:"
echo -e "  ${BLUE}agent${NC}                    # Run in current directory"
echo -e "  ${BLUE}agent --yes${NC}             # Auto-approve commands"
echo -e "  ${BLUE}agent --non-streaming${NC}   # Disable streaming"
echo ""
echo "Config file: $ENV_FILE"
echo ""
echo -e "${YELLOW}Note: Restart your terminal or run 'source ~/.bashrc' (or ~/.zshrc)${NC}"