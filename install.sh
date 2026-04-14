#!/usr/bin/env bash
# ============================================
# Hermes Agent - Installation Script
# ============================================
# Automated setup for Hermes Agent with RTK + Caveman

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HERMES_DIR="$HOME/.hermes"
BIN_DIR="$HOME/bin"
TEMPLATES_DIR="$HOME/templates"

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[✓]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[!]${NC} $1"; }
log_error() { echo -e "${RED}[✗]${NC} $1"; }

# Pre-flight checks
preflight_checks() {
  log_info "Running pre-flight checks..."
  
  local deps=("node" "npm" "git" "jq")
  local missing=0
  
  for dep in "${deps[@]}"; do
    if ! command -v "$dep" &> /dev/null; then
      log_error "$dep is not installed"
      missing=$((missing + 1))
    else
      log_success "$dep found"
    fi
  done
  
  if [ $missing -gt 0 ]; then
    log_error "$missing dependencies missing"
    exit 1
  fi
  
  mkdir -p "$HERMES_DIR/skills"
  log_success "Pre-flight checks passed"
}

# Install configuration
install_config() {
  log_info "Installing configuration..."
  
  mkdir -p "$HOME/.claude"
  cp "$SCRIPT_DIR/config/CLAUDE.md" "$HOME/.claude/CLAUDE.md"
  log_success "CLAUDE.md installed"
  
  cp "$SCRIPT_DIR/config/default-personality.md" "$HERMES_DIR/personality.md"
  log_success "Default personality installed"
}

# Install skills
install_skills() {
  log_info "Installing skills..."
  
  local count=0
  for category in finance productivity development devops github note-taking research; do
    if [ -d "$SCRIPT_DIR/skills/$category" ]; then
      for skill_dir in "$SCRIPT_DIR/skills/$category"/*/; do
        if [ -d "$skill_dir" ]; then
          local skill_name=$(basename "$skill_dir")
          local target_dir="$HERMES_DIR/skills/$category/$skill_name"
          mkdir -p "$target_dir"
          cp -r "$skill_dir"* "$target_dir/"
          count=$((count + 1))
        fi
      done
    fi
  done
  
  log_success "$count skills installed"
}

# Install scripts
install_scripts() {
  log_info "Installing scripts..."
  
  mkdir -p "$BIN_DIR"
  cp "$SCRIPT_DIR/scripts/"*.sh "$BIN_DIR/"
  chmod +x "$BIN_DIR/"*.sh
  
  log_success "Scripts installed to ~/bin/"
}

# Install templates
install_templates() {
  log_info "Installing templates..."
  
  mkdir -p "$TEMPLATES_DIR"
  cp "$SCRIPT_DIR/templates/"*.txt "$TEMPLATES_DIR/"
  
  local count=$(ls -1 "$TEMPLATES_DIR"/*.txt 2>/dev/null | wc -l | tr -d ' ')
  log_success "$count templates installed"
}

# Install aliases
install_aliases() {
  log_info "Installing aliases..."
  
  local zshrc="$HOME/.zshrc"
  
  if grep -q "# Hermes Agent Aliases" "$zshrc" 2>/dev/null; then
    log_warning "Aliases already exist in .zshrc"
    return
  fi
  
  cat >> "$zshrc" << 'EOF'

# Hermes Agent Aliases
alias cgs='~/bin/caveman_wrapper.sh git-status'
alias cgl='~/bin/caveman_wrapper.sh git-log'
alias clint='~/bin/caveman_wrapper.sh lint'
alias ctest='~/bin/caveman_wrapper.sh test-results'
alias gs='rtk git status'
alias gl='rtk git log --oneline -10'
alias gd='rtk git diff'
alias verify-hermes='~/bin/verify_caveman_setup.sh'
# End Hermes Agent Aliases
EOF
  
  log_success "Aliases added to .zshrc"
}

# Install Caveman
install_caveman() {
  log_info "Checking Caveman..."
  
  if command -v caveman &> /dev/null || [ -x "$BIN_DIR/caveman" ]; then
    log_success "Caveman already installed"
    return
  fi
  
  log_info "Installing Caveman..."
  npm install -g caveman || log_warning "Failed to install Caveman globally"
}

# Verify installation
verify_installation() {
  log_info "Verifying installation..."
  
  local errors=0
  
  [ ! -f "$HOME/.claude/CLAUDE.md" ] && log_error "CLAUDE.md not found" && errors=$((errors + 1))
  [ ! -x "$BIN_DIR/caveman_wrapper.sh" ] && log_error "caveman_wrapper.sh not found" && errors=$((errors + 1))
  [ ! -d "$TEMPLATES_DIR" ] && log_error "Templates not found" && errors=$((errors + 1))
  [ ! -d "$HERMES_DIR/skills" ] && log_error "Skills not found" && errors=$((errors + 1))
  
  if [ $errors -eq 0 ]; then
    log_success "Installation verified"
  else
    log_error "$errors errors found"
  fi
  
  return $errors
}

# Main
main() {
  echo ""
  echo "═══════════════════════════════════════════════"
  echo "  🤖 Hermes Agent Installation"
  echo "═══════════════════════════════════════════════"
  echo ""
  
  preflight_checks
  install_config
  install_skills
  install_scripts
  install_templates
  install_aliases
  install_caveman
  
  echo ""
  verify_installation
  
  echo ""
  echo "═══════════════════════════════════════════════"
  echo "  ✅ Installation Complete"
  echo "═══════════════════════════════════════════════"
  echo ""
  echo "Next steps:"
  echo "  1. Restart shell or run: source ~/.zshrc"
  echo "  2. Verify: verify-hermes"
  echo "  3. Test: cgs (compact git status)"
  echo "  4. Customize: Edit ~/.hermes/personality.md"
  echo ""
}

main "$@"
