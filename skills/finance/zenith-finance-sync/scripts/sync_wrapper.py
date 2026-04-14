#!/usr/bin/env python3
"""
Wrapper script for zenith-finance-sync that uses the existing google-workspace skill's API.
Syncs Transactions.md → Google Sheets with deduplication using timestamp+description as unique key.
"""

import os
import json
import re
from datetime import datetime
from pathlib import Path
import subprocess

HERMES_HOME = os.environ.get('HERMES_HOME', '/Users/adityahimawan/.hermes')
PYTHON_BIN = os.path.join(HERMES_HOME, 'hermes-agent', 'venv', 'bin', 'python')
if not os.path.exists(PYTHON_BIN):
    PYTHON_BIN = 'python3'

GWORKSPACE_SKILL_DIR = os.path.join(HERMES_HOME, 'skills', 'productivity', 'google-workspace')
GAPI = os.path.join(GWORKSPACE_SKILL_DIR, 'scripts', 'google_api.py')

SPREADSHEET_ID_PATH = Path(HERMES_HOME) / "zenith_spreadsheet_id.txt"
TRANSACTIONS_PATH = Path("/Users/adityahimawan/Documents/Obsidian/Notes/Finance/Transactions.md")

def run_gapi(*args):
    """Run a google-api.py command and return parsed JSON output."""
    cmd = [PYTHON_BIN, GAPI] + list(args)
    result = subprocess.run(cmd, capture_output=True, text=True)
    if result.returncode != 0:
        raise Exception(f"GAPI command failed: {' '.join(cmd)}\nstderr: {result.stderr}")
    try:
        return json.loads(result.stdout.strip())
    except json.JSONDecodeError:
        return result.stdout.strip()

def parse_transactions_from_md():
    """Parse all transactions from Transactions.md."""
    content = TRANSACTIONS_PATH.read_text().strip()
    lines = [l.strip() for l in content.split('\n') if l.strip()]
    
    transactions = []
    for line in lines:
        match = re.match(
            r'\[(\d{4}-\d{2}-\d{2} \d{2}:\d{2})\]\s*\|\s*(.+?)\s*\|\s*(.+?)\s*\|\s*(.+?)\s*\|\s*(.+?)\s*\|\s*(.+?)\s*\|\s*(.+)',
            line
        )
        if not match:
            continue
        
        timestamp_str, description, amount_str, tx_type, category, source, balance_str = match.groups()
        
        amount_clean = re.sub(r'[Rp,\s]', '', amount_str)
        balance_clean = re.sub(r'[Rp,\s]', '', balance_str)
        
        try:
            amount = float(amount_clean)
        except ValueError:
            print(f"Warning: Could not parse amount: {amount_str}")
            continue
        
        try:
            balance = float(balance_clean)
        except ValueError:
            balance = 0.0
        
        transactions.append({
            'timestamp': timestamp_str,
            'description': description.strip(),
            'amount': amount,
            'type': tx_type.strip(),
            'category': category.strip(),
            'source': source.strip(),
            'balance': balance,
            'unique_key': f"{timestamp_str}|{description.strip()}|{amount}"  # Dedup key (timestamp + desc + amount)
        })
    
    return transactions

def normalize_timestamp(ts):
    """Normalize timestamp to handle Google Sheets stripping leading zeros.
    '2026-04-10 07:22' and '2026-04-10 7:22' should match."""
    ts = str(ts).strip()
    try:
        dt = datetime.strptime(ts, '%Y-%m-%d %H:%M')
        return dt.strftime('%Y-%m-%d %H:%M')  # Always zero-padded
    except ValueError:
        # Try without leading zero in hour
        try:
            dt = datetime.strptime(ts, '%Y-%m-%d %-H:%M')
            return dt.strftime('%Y-%m-%d %H:%M')
        except ValueError:
            return ts  # Return as-is if can't parse

def get_existing_timestamps(spreadsheet_id):
    """Get existing unique keys from History sheet (timestamp + description + amount)."""
    try:
        data = run_gapi("sheets", "get", spreadsheet_id, "History!A2:C")
        if not data or not isinstance(data, list):
            return set()
        
        keys = set()
        for row in data:
            if len(row) >= 3 and row[0] and row[1]:
                ts = normalize_timestamp(row[0])
                desc = str(row[1]).strip()
                # Amount may come as string with commas
                amount_str = str(row[2]).replace(',', '').strip()
                try:
                    amount = float(amount_str)
                except ValueError:
                    amount = 0.0
                keys.add(f"{ts}|{desc}|{amount}")
        return keys
    except Exception as e:
        print(f"Warning: Could not read existing History data: {e}")
        return set()

def main():
    print("🔄 Starting Zenith Finance to Google Sheets sync...")
    
    try:
        # 1. Check authentication
        print("🔐 Checking Google authentication...")
        spreadsheet_id = None
        if os.environ.get("ZENITH_SPREADSHEET_ID"):
            spreadsheet_id = os.environ.get("ZENITH_SPREADSHEET_ID").strip()
        elif SPREADSHEET_ID_PATH.exists():
            spreadsheet_id = SPREADSHEET_ID_PATH.read_text().strip()
        
        if not spreadsheet_id:
            print("❌ No spreadsheet ID found")
            return 1
        
        # Quick auth check
        run_gapi("sheets", "get", spreadsheet_id, "History!A1")
        print("✅ Google authentication valid")
        
        # 2. Parse transactions from Transactions.md
        print("📖 Loading transactions from Obsidian vault...")
        md_transactions = parse_transactions_from_md()
        print(f"📋 Found {len(md_transactions)} transactions in Transactions.md")
        
        # 3. Get existing keys from History sheet
        print("🔍 Checking existing History data...")
        existing_keys = get_existing_timestamps(spreadsheet_id)
        print(f"📊 Found {len(existing_keys)} existing entries in History sheet")
        
        # 4. Filter new transactions (dedup by timestamp + description)
        new_transactions = [t for t in md_transactions if t['unique_key'] not in existing_keys]
        print(f"🆕 Found {len(new_transactions)} new transactions to sync")
        
        if not new_transactions:
            print("✅ No new transactions to sync — already up to date!")
            return 0
        
        # 5. Build rows for append
        rows = []
        for tx in new_transactions:
            rows.append([
                tx['timestamp'],
                tx['description'],
                tx['amount'],
                tx['type'],
                tx['category'],
                tx['source'],
                tx['balance']
            ])
        
        # 6. Append to History sheet
        print(f"📝 Appending {len(rows)} new transactions to History sheet...")
        body = {"values": rows}
        values_json = json.dumps(body["values"])
        result = run_gapi("sheets", "append", spreadsheet_id, "History!A:G", "--values", values_json)
        print(f"✅ Append result: {result}")
        
        # 7. Update Dashboard timestamp only (B7:C7)
        # Dashboard formulas (B3:C6) are managed manually by user — DO NOT overwrite
        from datetime import timezone, timedelta
        wib = timezone(timedelta(hours=7))
        now = datetime.now(wib)
        timestamp = now.strftime("%Y-%m-%d %H:%M")
        
        print("📈 Updating Dashboard timestamp...")
        dashboard_update = [["Last Updated", timestamp]]
        body = {"values": dashboard_update}
        values_json = json.dumps(body["values"])
        result = run_gapi("sheets", "update", spreadsheet_id, "Dashboard!B7:C7", "--values", values_json)
        print(f"✅ Dashboard update result: {result}")
        
        # 8. Done
        print(f"\n✅ Sync complete! Added {len(new_transactions)} new transactions")
        print(f"📊 Spreadsheet: https://docs.google.com/spreadsheets/d/{spreadsheet_id}")
        return 0
        
    except Exception as e:
        print(f"❌ Error during sync: {e}")
        import traceback
        traceback.print_exc()
        return 1

if __name__ == "__main__":
    exit(main())
