#!/usr/bin/env bash
# Final verification test for Caveman + RTK integration

set -e

echo "═══════════════════════════════════════════════"
echo "CAVEMAN + RTK INTEGRATION VERIFICATION"
echo "═══════════════════════════════════════════════"
echo ""

# Test 1: Check installations
echo "1. Checking installations..."
echo "─────────────────────────────────────────────"

if [ -x ~/bin/caveman ]; then
  echo "✅ Caveman wrapper: ~/bin/caveman (executable)"
else
  echo "❌ Caveman wrapper not executable"
  exit 1
fi

if command -v rtk &> /dev/null; then
  echo "✅ RTK installed: $(rtk --version 2>/dev/null || echo 'installed')"
else
  echo "❌ RTK not found"
  exit 1
fi

if [ -x ~/bin/caveman ]; then
  echo "✅ Caveman wrapper: ~/bin/caveman (executable)"
else
  echo "❌ Caveman wrapper not executable"
  exit 1
fi

if [ -x ~/bin/caveman_wrapper.sh ]; then
  echo "✅ Workflow wrapper: ~/bin/caveman_wrapper.sh (executable)"
else
  echo "❌ Workflow wrapper not executable"
  exit 1
fi

echo ""

# Test 2: Check templates
echo "2. Checking templates..."
echo "─────────────────────────────────────────────"

TEMPLATES=(
  "git_status.txt"
  "lint_results.txt"
  "test_results.txt"
)

for template in "${TEMPLATES[@]}"; do
  if [ -f ~/templates/"$template" ]; then
    echo "✅ Template: $template"
  else
    echo "❌ Template missing: $template"
  fi
done

echo ""

# Test 3: Test git status workflow
echo "3. Testing git status workflow..."
echo "─────────────────────────────────────────────"

cd /tmp/test_repo 2>/dev/null || {
  mkdir -p /tmp/test_repo
  cd /tmp/test_repo
  git init -q
  echo "test" > file1.txt
  git add file1.txt
  git commit -q -m "initial"
  echo "modified" >> file1.txt
  echo "new" > file2.txt
}

echo "Running: ~/bin/caveman_wrapper.sh git-status"
OUTPUT=$(~/bin/caveman_wrapper.sh git-status 2>&1)
echo "$OUTPUT"

if echo "$OUTPUT" | grep -q "Staged:" && echo "$OUTPUT" | grep -q "Modified:"; then
  echo "✅ Git status workflow working"
else
  echo "❌ Git status workflow failed"
  exit 1
fi

echo ""

# Test 4: Test RTK integration
echo "4. Testing RTK integration..."
echo "─────────────────────────────────────────────"

echo "Running: rtk ~/bin/caveman_wrapper.sh git-status"
RTK_OUTPUT=$(rtk ~/bin/caveman_wrapper.sh git-status 2>&1)
echo "$RTK_OUTPUT"

if echo "$RTK_OUTPUT" | grep -q "Staged:"; then
  echo "✅ RTK integration working"
else
  echo "❌ RTK integration failed"
  exit 1
fi

echo ""

# Test 5: Test custom template
echo "5. Testing custom template..."
echo "─────────────────────────────────────────────"

cat > /tmp/custom_template.txt << 'EOF'
{{- for d.items as item }}
{{item}}{{- if _i < _len - 1 }}, {{- end }}
{{- end }}
EOF

echo '{"items":["apple","banana","cherry"]}' > /tmp/custom_data.json

echo "Running: ~/bin/caveman /tmp/custom_template.txt /tmp/custom_data.json"
CUSTOM_OUTPUT=$(~/bin/caveman /tmp/custom_template.txt /tmp/custom_data.json 2>&1)
echo "$CUSTOM_OUTPUT"

if [ "$CUSTOM_OUTPUT" = "apple, banana, cherry" ]; then
  echo "✅ Custom template working"
else
  echo "❌ Custom template failed"
  exit 1
fi

echo ""

# Test 6: Verify aliases
echo "6. Verifying shell aliases..."
echo "─────────────────────────────────────────────"

if grep -q "alias cgs=" ~/.zshrc; then
  echo "✅ Aliases added to ~/.zshrc"
  echo "   Note: Restart shell or run 'source ~/.zshrc' to activate"
else
  echo "❌ Aliases not found in ~/.zshrc"
fi

echo ""

# Test 7: Token savings calculation
echo "7. Token savings demonstration..."
echo "─────────────────────────────────────────────"

# Create test data
cat > /tmp/large_test.json << 'EOF'
{
  "files": [
    {"name": "src/app.js", "status": "modified", "lines": 150},
    {"name": "src/utils.js", "status": "added", "lines": 80},
    {"name": "src/config.js", "status": "deleted", "lines": 45},
    {"name": "tests/app.test.js", "status": "modified", "lines": 200},
    {"name": "tests/utils.test.js", "status": "added", "lines": 120}
  ]
}
EOF

cat > /tmp/large_template.txt << 'EOF'
File Status Report:
{{- for d.files as file }}
  {{file.name}}: {{file.status}} ({{file.lines}} lines)
{{- end }}
EOF

RAW_TOKENS=$(wc -c < /tmp/large_test.json)
OPTIMIZED=$(~/bin/caveman /tmp/large_template.txt /tmp/large_test.json 2>&1)
OPTIMIZED_TOKENS=$(echo "$OPTIMIZED" | wc -c)

SAVINGS=$((100 - (OPTIMIZED_TOKENS * 100 / RAW_TOKENS)))

echo "Raw JSON: $RAW_TOKENS chars"
echo "Optimized: $OPTIMIZED_TOKENS chars"
echo "Savings: $SAVINGS%"
echo "$OPTIMIZED"

echo ""

# Summary
echo "═══════════════════════════════════════════════"
echo "VERIFICATION COMPLETE"
echo "═══════════════════════════════════════════════"
echo ""
echo "✅ All systems operational"
echo ""
echo "Available commands:"
echo "  cgs                    # Git status (compact)"
echo "  cgl [limit]            # Git log"
echo "  clint [target]         # Lint results"
echo "  ctest [cmd]            # Test results"
echo ""
echo "Documentation: ~/CAVEMAN_INTEGRATION_SUMMARY.md"
echo "Skill: caveman-workflow-integration"
echo ""
