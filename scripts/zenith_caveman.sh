#!/usr/bin/env bash
# Zenith Finance Caveman Wrapper - Token-efficient finance reporting
# Usage: zenith_caveman.sh <report_type> [options]

set -e

REPORT_TYPE="$1"
shift

CAVEMAN=~/bin/caveman
TEMPLATES_DIR=~/templates/zenith
DATA_DIR=/tmp/zenith_data
FINANCE_DIR=~/Documents/Obsidian/Notes/Finance

mkdir -p "$TEMPLATES_DIR" "$DATA_DIR"

case "$REPORT_TYPE" in
  recent-transactions)
    # Show recent transactions (default: last 10)
    LIMIT="${1:-10}"
    
    tail -n "$LIMIT" "$FINANCE_DIR/Transactions.md" | awk -F' \\| ' '{
      gsub(/^\[|\]/, "", $1)
      timestamp=$1
      desc=$2
      amount=$3
      type=$4
      category=$5
      source=$6
      balance=$7
      
      # Clean up amount
      gsub(/Rp|,/, "", amount)
      gsub(/Rp|,/, "", balance)
      
      printf "{\"timestamp\":\"%s\",\"desc\":\"%s\",\"amount\":%s,\"type\":\"%s\",\"category\":\"%s\",\"source\":\"%s\",\"balance\":%s}\n", \
        timestamp, desc, amount, type, category, source, balance
    }' | jq -s '.' > "$DATA_DIR/recent_transactions.json"
    
    if [ ! -f "$TEMPLATES_DIR/recent_transactions.txt" ]; then
      cat > "$TEMPLATES_DIR/recent_transactions.txt" << 'EOF'
Recent Transactions ({{d.count}}):
{{- for d.transactions as tx }}
{{tx.timestamp}} | {{tx.desc}} | {{tx.type}} {{tx.amount}} | {{tx.source}}
{{- end }}
EOF
    fi
    
    jq '{count: length, transactions: .}' "$DATA_DIR/recent_transactions.json" > "$DATA_DIR/recent_final.json"
    rtk "$CAVEMAN" "$TEMPLATES_DIR/recent_transactions.txt" "$DATA_DIR/recent_final.json"
    ;;
    
  ledger-summary)
    # Show account balances from Ledger.md
    awk '
    /^## Liquid Assets/ { section="liquid"; next }
    /^## Investments/ { section="invest"; next }
    /^$/ { next }
    /^BCA:/ || /^Blu:/ || /^Gopay:/ || /^Dompet:/ || /^RDN:/ || /^Emas:/ {
      split($0, parts, ": ")
      accounts[parts[1]] = parts[2]
    }
    END {
      printf "{"
      printf "\"liquid\":{"
      printf "\"bca\":%s,", accounts["BCA"]
      printf "\"blu\":%s,", accounts["Blu"]
      printf "\"gopay\":%s,", accounts["Gopay"]
      printf "\"dompet\":%s", accounts["Dompet"]
      printf "},"
      printf "\"invest\":{"
      printf "\"rdn\":%s,", accounts["RDN"]
      printf "\"emas\":%s", accounts["Emas"]
      printf "}"
      printf "}"
    }' "$FINANCE_DIR/Ledger.md" > "$DATA_DIR/ledger.json"
    
    if [ ! -f "$TEMPLATES_DIR/ledger_summary.txt" ]; then
      cat > "$TEMPLATES_DIR/ledger_summary.txt" << 'EOF'
Account Balances:
Liquid Assets:
  BCA: {{d.liquid.bca}}
  Blu: {{d.liquid.blu}}
  Gopay: {{d.liquid.gopay}}
  Dompet: {{d.liquid.dompet}}
Investments:
  RDN: {{d.invest.rdn}}
  Emas: {{d.invest.emas}}
EOF
    fi
    
    rtk "$CAVEMAN" "$TEMPLATES_DIR/ledger_summary.txt" "$DATA_DIR/ledger.json"
    ;;
    
  monthly-summary)
    # Show monthly income/expense summary
    MONTH="${1:-$(date +%Y-%m)}"
    
    grep "^\\[$MONTH" "$FINANCE_DIR/Transactions.md" | awk -F' \\| ' '{
      type=$4
      amount=$3
      gsub(/Rp|,/, "", amount)
      
      if (type == "Income") {
        income += amount
      } else {
        expense += amount
      }
    }
    END {
      net = income - expense
      savings_rate = (income > 0) ? (net / income * 100) : 0
      
      printf "{\"month\":\"%s\",\"income\":%.2f,\"expense\":%.2f,\"net\":%.2f,\"savings_rate\":%.1f}\n", \
        "'$MONTH'", income, expense, net, savings_rate
    }' > "$DATA_DIR/monthly_summary.json"
    
    if [ ! -f "$TEMPLATES_DIR/monthly_summary.txt" ]; then
      cat > "$TEMPLATES_DIR/monthly_summary.txt" << 'EOF'
Monthly Summary - {{d.month}}:
Income:      {{d.income}}
Expense:     {{d.expense}}
Net:         {{d.net}}
Savings:     {{d.savings_rate}}%
EOF
    fi
    
    rtk "$CAVEMAN" "$TEMPLATES_DIR/monthly_summary.txt" "$DATA_DIR/monthly_summary.json"
    ;;
    
  category-breakdown)
    # Show expense breakdown by category
    MONTH="${1:-$(date +%Y-%m)}"
    
    grep "^\\[$MONTH" "$FINANCE_DIR/Transactions.md" | awk -F' \\| ' '{
      if ($4 == "Expense") {
        category=$5
        amount=$3
        gsub(/Rp|,/, "", amount)
        categories[category] += amount
        total += amount
      }
    }
    END {
      printf "{"
      printf "\"month\":\"%s\",", "'$MONTH'"
      printf "\"total\":%.2f,", total
      printf "\"categories\":["
      first=1
      for (cat in categories) {
        if (!first) printf ","
        printf "{\"name\":\"%s\",\"amount\":%.2f,\"percent\":%.1f}", cat, categories[cat], (categories[cat]/total*100)
        first=0
      }
      printf "]"
      printf "}"
    }' > "$DATA_DIR/category_breakdown.json"
    
    if [ ! -f "$TEMPLATES_DIR/category_breakdown.txt" ]; then
      cat > "$TEMPLATES_DIR/category_breakdown.txt" << 'EOF'
Category Breakdown - {{d.month}}:
Total: {{d.total}}
{{- for d.categories as cat }}
{{cat.name}}: {{cat.amount}} ({{cat.percent}}%)
{{- end }}
EOF
    fi
    
    rtk "$CAVEMAN" "$TEMPLATES_DIR/category_breakdown.txt" "$DATA_DIR/category_breakdown.json"
    ;;
    
  daily-transactions)
    # Show transactions for a specific date
    DATE="${1:-$(date +%Y-%m-%d)}"
    
    grep "^\\[$DATE" "$FINANCE_DIR/Transactions.md" | awk -F' \\| ' '{
      gsub(/^\[|\]/, "", $1)
      timestamp=$1
      desc=$2
      amount=$3
      type=$4
      category=$5
      source=$6
      
      gsub(/Rp|,/, "", amount)
      
      printf "{\"time\":\"%s\",\"desc\":\"%s\",\"amount\":%s,\"type\":\"%s\",\"category\":\"%s\",\"source\":\"%s\"}\n", \
        timestamp, desc, amount, type, category, source
    }' | jq -s '.' > "$DATA_DIR/daily_transactions.json"
    
    if [ ! -f "$TEMPLATES_DIR/daily_transactions.txt" ]; then
      cat > "$TEMPLATES_DIR/daily_transactions.txt" << 'EOF'
Transactions - {{d.date}}:
{{- for d.transactions as tx }}
{{tx.time}} | {{tx.desc}} | {{tx.type}} {{tx.amount}}
{{- end }}
EOF
    fi
    
    jq '{date: "'$DATE'", transactions: .}' "$DATA_DIR/daily_transactions.json" > "$DATA_DIR/daily_final.json"
    rtk "$CAVEMAN" "$TEMPLATES_DIR/daily_transactions.txt" "$DATA_DIR/daily_final.json"
    ;;
    
  net-worth)
    # Calculate current net worth from ledger
    awk '
    /^BCA:/ || /^Blu:/ || /^Gopay:/ || /^Dompet:/ || /^RDN:/ || /^Emas:/ {
      split($0, parts, ": ")
      total += parts[2]
    }
    END {
      printf "{\"net_worth\":%d}\n", total
    }' "$FINANCE_DIR/Ledger.md" > "$DATA_DIR/net_worth.json"
    
    if [ ! -f "$TEMPLATES_DIR/net_worth.txt" ]; then
      cat > "$TEMPLATES_DIR/net_worth.txt" << 'EOF'
Net Worth: {{d.net_worth}}
EOF
    fi
    
    rtk "$CAVEMAN" "$TEMPLATES_DIR/net_worth.txt" "$DATA_DIR/net_worth.json"
    ;;
    
  *)
    echo "Usage: zenith_caveman.sh <report_type> [options]"
    echo ""
    echo "Available reports:"
    echo "  recent-transactions [limit]    - Recent transactions (default: 10)"
    echo "  ledger-summary                 - Account balances"
    echo "  monthly-summary [month]        - Monthly income/expense (YYYY-MM)"
    echo "  category-breakdown [month]     - Expense by category"
    echo "  daily-transactions [date]      - Transactions for date (YYYY-MM-DD)"
    echo "  net-worth                      - Current net worth"
    echo ""
    echo "Examples:"
    echo "  zenith_caveman.sh recent-transactions 20"
    echo "  zenith_caveman.sh monthly-summary 2026-04"
    echo "  zenith_caveman.sh daily-transactions 2026-04-13"
    exit 1
    ;;
esac
