# VDI Ticket Triage Tool
PowerShell simulator using sample data.
- Sets priority from users affected and urgency
- Categorises tickets by title keywords
- Assigns tickets by platform skill and workload, and flags unclear ones for review
- Detects possible major incidents (10+ users, same pool and category, within 30 minutes)
- Flags quick wins

Run: `powershell -ExecutionPolicy Bypass -File ./triage.ps1