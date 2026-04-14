# Zenith Finance to Google Sheets Sync Flow

## Overview
This document describes the synchronization process between Zenith Finance (Obsidian-based) and Google Sheets.

## Data Flow
```
Obsidian Finance Vault
       ↓ (Read Ledger.md & Transactions.md)
Zenith Finance Parser
       ↓ (Extract structured data)
Google Sheets API Client
       ↓ (Authenticate → Update Spreadsheet)
Google Spreadsheet
       ↓
Dashboard & History Sheets
```

## Detailed Steps

### 1. Initialization
- Load Google OAuth token from `~/.hermes/google_token.json`
- Validate token is not expired and has required scopes
- Load spreadsheet ID from `~/.hermes/zenith_spreadsheet_id.txt`

### 2. Spreadsheet Management
If no spreadsheet ID exists:
1. Create new spreadsheet via Drive API:
   ```
   POST https://www.googleapis.com/drive/v3/files
   {
     "name": "Zenith Finance Dashboard",
     "mimeType": "application/vnd.google-apps.spreadsheet"
   }
   ```
2. Save the returned spreadsheet ID to `~/.hermes/zenith_spreadsheet_id.txt`

### 3. Sheet Configuration
Ensure proper sheet structure:
- Sheet 1 (index 0): "Dashboard" - for summary metrics
- Sheet 2 (index 1): "History" - for transaction log

If sheets don't match expected structure:
- Rename first sheet to "History" if needed
- Add "Dashboard" sheet at index 0 if missing

### 4. Data Extraction
#### From Ledger.md:
Parse account balances using regex:
- `^- \*\*(.+?)\*\*: Rp([\d,.]+)` for regular accounts
- `^- \*\*(.+?)\*\*: ([\d.]+) gram \(Rp([\d,.]+)\)` for gold

#### From Transactions.md:
Parse transaction lines:
- `^\\[(\\d{4}-\\d{2}-\\d{2} \\d{2}:\\d{2})\\] \\| (.+) \\| Rp([\\d,.]+) \\| ([^|]+) \\| ([^|]+) \\| ([^|]+) \\| Rp([\\d,.]+)$`
- Filter to only new transactions since last sync (by timestamp)

### 5. Dashboard Updates
Update the Dashboard sheet with:
- **B3**: Total Income label
- **C3**: Total Income value = `SUM(History!D:D, "Income", History!C:C)`
- **B4**: Total Expenses label
- **C4**: Total Expenses value = `SUM(History!D:D, "Expense", History!C:C)`
- **B5**: Net Savings label
- **C5**: Net Savings value = `C3-C4`
- **B6**: Last Updated Now label
- **C6**: Last Updated Now value = `NOW()`
- **B7**: Last Updated label
- **C7**: Last Updated value (static timestamp from last sync)
- **A8:A13**: Account labels (BCA, Blu, Gopay, Dompet, RDN, Emas)
- **C8:C13**: Current balances from Ledger.md

### 6. History Append
Append new transactions to History sheet:
- Columns: A=Timestamp, B=Description, C=Amount, D=Income/Expense, E=Category, F=Source, G=Balance
- Use `spreadsheets.values.append` with `INSERT_ROWS` option
- Range: `History!A:G`

### 7. Error Handling & Recovery
- **Auth Error**: Trigger re-auth flow via google-workspace setup
- **Missing Spreadsheet**: Create new one and update ID file
- **API Quota Exceeded**: Implement exponential backoff
- **Invalid Data**: Skip malformed entries and log warnings
- **Network Issues**: Retry with circuit breaker pattern

## Verification
After sync completes:
1. Dashboard sheet shows current balances and summary
2. History sheet contains all transactions in chronological order
3. Last updated timestamp is recent
4. No error logs in output

## Performance
- Typical sync time: 2-5 seconds
- API calls: ~4-6 per sync (metadata read + 2 updates + append)
- Rate limiting: Well within Google Sheets API limits (500 requests/100s project, 100 requests/100s user)