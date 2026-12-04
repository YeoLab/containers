#!/usr/bin/env bash
#
# claude-singularity.sh — Start the singularity-ce Lima VM with writable
# home-directory mount, then launch Claude Code inside it.
#
# Usage:
#   ./claude-singularity.sh              # interactive Claude session
#   ./claude-singularity.sh -p "task"    # one-shot headless task
#
set -euo pipefail

VM_NAME="singularity-ce"
LIMA_CONFIG="$HOME/.lima/${VM_NAME}/lima.yaml"
CLAUDE_ARGS="${*:-}"

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
log()  { printf "${GREEN}✔${NC}  %s\n" "$*"; }
warn() { printf "${YELLOW}!${NC}  %s\n" "$*"; }
err()  { printf "${RED}✘${NC}  %s\n" "$*"; exit 1; }

# ── Sanity checks ────────────────────────────────────────────────────────────
command -v limactl &>/dev/null || err "limactl not found. Install with: brew install lima"
[ -f "$LIMA_CONFIG" ]          || err "VM '$VM_NAME' not found. Run build_and_test.sh first."

# ── 1. Ensure the home-dir mount is writable ─────────────────────────────────
# Lima's default singularity-ce template mounts ~ as read-only (virtiofs).
# We use Python to parse and rewrite the YAML safely rather than fragile sed.

needs_restart=false

if ! python3 - "$LIMA_CONFIG" <<'PYEOF'
import sys, re
text = open(sys.argv[1]).read()
# Check if home mount is already writable
lines = text.splitlines()
for i, line in enumerate(lines):
    if re.match(r'^\s*-\s*location:\s*["\']?~["\']?', line):
        # Look at the next line
        if i+1 < len(lines) and 'writable: true' in lines[i+1]:
            sys.exit(0)   # already writable
sys.exit(1)
PYEOF
then
    warn "Home mount is read-only — patching Lima config to writable…"
    cp "$LIMA_CONFIG" "${LIMA_CONFIG}.bak"

    # Use Python to safely insert 'writable: true' with correct 2-space indent
    python3 - "$LIMA_CONFIG" <<'PYEOF'
import sys, re

path = sys.argv[1]
lines = open(path).read().splitlines()
out = []
i = 0
while i < len(lines):
    out.append(lines[i])
    # Match a mounts list entry for "~"
    if re.match(r'^(\s*)-\s*location:\s*["\']?~["\']?\s*$', lines[i]):
        indent = re.match(r'^(\s*)', lines[i]).group(1) + '  '
        # If next line is NOT already 'writable:', insert it
        if i+1 >= len(lines) or 'writable:' not in lines[i+1]:
            out.append(f'{indent}writable: true')
        elif 'writable: false' in lines[i+1]:
            out.append(f'{indent}writable: true')
            i += 1   # skip the old writable: false line
    i += 1

open(path, 'w').write('\n'.join(out) + '\n')
PYEOF

    log "Lima config patched (backup saved as lima.yaml.bak)"
    needs_restart=true
else
    log "Mount is already writable"
fi

# ── 2. Start / restart the VM ────────────────────────────────────────────────
STATUS=$(limactl list --format '{{.Name}} {{.Status}}' 2>/dev/null \
         | awk -v vm="$VM_NAME" '$1==vm {print $2}')

if [ "$needs_restart" = true ] && [ "$STATUS" = "Running" ]; then
    warn "Restarting VM to apply writable-mount change…"
    limactl stop "$VM_NAME"
    STATUS="Stopped"
fi

if [ "$STATUS" != "Running" ]; then
    echo "▶  Starting Lima VM '$VM_NAME'…"
    limactl start "$VM_NAME"
fi
log "VM '$VM_NAME' is running"

# ── 3. Quick verify the mount is writable ────────────────────────────────────
PROBE_FILE="/Users/$(whoami)/.lima_write_probe_$$"
if limactl shell "$VM_NAME" -- bash -c "touch '$PROBE_FILE' 2>/dev/null && rm -f '$PROBE_FILE'" 2>/dev/null; then
    log "Home directory mount is writable inside the VM"
else
    warn "Mount still appears read-only. Try: limactl stop $VM_NAME && limactl start $VM_NAME"
fi

# ── 4. Ensure ANTHROPIC_API_KEY ──────────────────────────────────────────────
if [ -z "${ANTHROPIC_API_KEY:-}" ]; then
    echo ""
    warn "ANTHROPIC_API_KEY is not set in your Mac environment."
    read -r -p "   Paste your API key (or press Enter if set inside the VM): " INPUT_KEY
    [ -n "$INPUT_KEY" ] && export ANTHROPIC_API_KEY="$INPUT_KEY"
fi

# ── 5. Launch Claude ─────────────────────────────────────────────────────────
echo ""
log "Launching Claude Code inside '$VM_NAME'…"
echo "────────────────────────────────────────────"

API_KEY_EXPORT=""
[ -n "${ANTHROPIC_API_KEY:-}" ] && API_KEY_EXPORT="export ANTHROPIC_API_KEY='${ANTHROPIC_API_KEY}';"

if [ -n "$CLAUDE_ARGS" ]; then
    limactl shell "$VM_NAME" -- bash -lc "${API_KEY_EXPORT} claude $CLAUDE_ARGS"
else
    limactl shell "$VM_NAME" -- bash -lc "${API_KEY_EXPORT} claude"
fi
