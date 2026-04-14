#!/usr/bin/env bash
# Demo script: Compare token usage between raw commands and Caveman+RTK optimized versions

set -e

echo "═══════════════════════════════════════════════"
echo "TOKEN EFFICIENCY DEMO: RTK + Caveman"
echo "═══════════════════════════════════════════════"
echo ""

cd /tmp/test_repo 2>/dev/null || {
  mkdir -p /tmp/test_repo
  cd /tmp/test_repo
  git init -q
  echo "line1" > file1.txt
  echo "line2" > file2.txt
  git add .
  git commit -q -m "initial"
  echo "modified" >> file1.txt
  echo "new" > file3.txt
}

echo "1. Git Status Comparison"
echo "─────────────────────────────────────────────"
echo ""

echo "Raw git status (verbose):"
RAW_OUTPUT=$(git status 2>&1)
RAW_TOKENS=$(echo "$RAW_OUTPUT" | wc -c)
echo "$RAW_OUTPUT" | head -10
echo "... (truncated)"
echo "Tokens: ~$RAW_TOKENS chars"
echo ""

echo "Optimized with RTK + Caveman:"
OPTIMIZED_OUTPUT=$(~/bin/caveman_wrapper.sh git-status 2>&1)
OPTIMIZED_TOKENS=$(echo "$OPTIMIZED_OUTPUT" | wc -c)
echo "$OPTIMIZED_OUTPUT"
echo "Tokens: ~$OPTIMIZED_TOKENS chars"
echo ""

SAVINGS=$((100 - (OPTIMIZED_TOKENS * 100 / RAW_TOKENS)))
echo "Savings: $SAVINGS%"
echo ""

echo "2. Real-world Example: Market Scan Output"
echo "─────────────────────────────────────────────"
echo ""

# Simulate market scan data
cat > /tmp/market_data.json << 'EOF'
{
  "date": "2026-04-13",
  "stocks": [
    {"code": "BBCA", "source": "Google", "strategy": "Breakout", "target": "10200", "stop_loss": "9500"},
    {"code": "TLKM", "source": "Technical", "strategy": "Support", "target": "4250", "stop_loss": "3900"},
    {"code": "ASII", "source": "Broker", "strategy": "Value", "target": "6800", "stop_loss": "6200"}
  ],
  "high_conviction": ["BBCA", "TLKM"]
}
EOF

cat > /tmp/market_template.txt << 'EOF'
Daily Stockpick Radar - {{d.date}}
Kode | Sumber | Strategi | Target | Stop Loss
-----|--------|----------|--------|----------
{{- for d.stocks as stock }}
  {{stock.code}} | {{stock.source}} | {{stock.strategy}} | {{stock.target}} | {{stock.stop_loss}}
{{- end }}

{{- if d.high_conviction }}
High Conviction: {{- for d.high_conviction as code }}{{code}}{{- if _i < _len - 1 }}, {{- end }}{{- end }}
{{- end }}
EOF

echo "Raw JSON data (simulating API response):"
RAW_MARKET=$(cat /tmp/market_data.json)
RAW_MARKET_TOKENS=$(echo "$RAW_MARKET" | wc -c)
echo "$RAW_MARKET" | head -15
echo "Tokens: ~$RAW_MARKET_TOKENS chars"
echo ""

echo "Optimized with Caveman:"
OPTIMIZED_MARKET=$(~/bin/caveman /tmp/market_template.txt /tmp/market_data.json 2>&1)
OPTIMIZED_MARKET_TOKENS=$(echo "$OPTIMIZED_MARKET" | wc -c)
echo "$OPTIMIZED_MARKET"
echo "Tokens: ~$OPTIMIZED_MARKET_TOKENS chars"
echo ""

SAVINGS_MARKET=$((100 - (OPTIMIZED_MARKET_TOKENS * 100 / RAW_MARKET_TOKENS)))
echo "Savings: $SAVINGS_MARKET%"
echo ""

echo "═══════════════════════════════════════════════"
echo "SUMMARY"
echo "═══════════════════════════════════════════════"
echo ""
echo "Git Status:     $SAVINGS% savings"
echo "Market Data:    $SAVINGS_MARKET% savings"
echo ""
echo "Key Benefits:"
echo "  ✓ RTK filters noise from CLI output (70-99%)"
echo "  ✓ Caveman templates structure data compactly (80-95%)"
echo "  ✓ Combined: 90-99% token reduction on repetitive outputs"
echo ""
echo "Available Workflows:"
echo "  cgs             - Git status (compact)"
echo "  cgl [limit]     - Git log (compact)"
echo "  clint [target]  - ESLint results"
echo "  ctest [cmd]     - Test results"
echo ""
