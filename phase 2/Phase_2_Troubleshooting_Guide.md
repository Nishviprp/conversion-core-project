# Phase 2: Python Orchestration - Troubleshooting & Solutions Guide

## Overview
Phase 2 involves building a Python orchestration layer that automates the data pipeline. This guide documents all errors encountered during implementation and the strategies used to resolve them.

---

## Error 1: ImportError - Relative Imports Failure

### **Error Message**
```
ImportError: attempted relative import with no known parent package
```

### **Root Cause**
The `run_conversion.py` script uses relative imports (e.g., `from .artifacts import upload_run_dir`) which only work when the module is part of a package. When executed directly as `python run_conversion.py`, Python treats it as a top-level script with no parent package context, causing relative imports to fail.

### **Resolution Strategy**

**Approach: Conditional Import Fallback**

Instead of relying solely on relative imports, implement a try/except pattern that attempts relative imports first, then falls back to absolute sibling imports:

```python
# At the top of run_conversion.py
try:
    from .artifacts import upload_run_dir
    from .config import *
    from .db import get_connection
    from .reports import write_step_results_csv
except ImportError:
    # Fallback for direct script execution
    from artifacts import upload_run_dir
    from config import *
    from db import get_connection
    from reports import write_step_results_csv
```

**Why This Works:**
- ✅ Supports both execution modes: `python python/run_conversion.py` and `python -m python.run_conversion`
- ✅ No changes needed to `artifacts.py`, `db.py`, or `reports.py`
- ✅ Maintains package structure for future cloud deployment

---

## Error 2: DB_PASSWORD Environment Variable Empty

### **Error Message**
```
ValueError: DB_PASSWORD is empty. Check python/.env is present and loaded.
```

### **Root Cause - Part A: Wrong .env Path**
The `db.py` script was calling `load_dotenv()` without specifying a path, or specifying `python/.env` which doesn't exist. The actual `.env` file is in the **project root** (`D:\MINE\conversion-core-project\.env`), not the `python/` subdirectory.

### **Root Cause - Part B: UTF-8 BOM Corruption**
The `.env` file was saved by a Windows text editor (e.g., Notepad) with:
- **UTF-8 BOM (Byte Order Mark)** prepended: `\xef\xbb\xbf` characters
- **CRLF line endings** instead of LF

This caused `python-dotenv` to read the variable name as `"\ufeffMSSQL_SA_PASSWORD"` (with BOM), which doesn't match the code looking for `"MSSQL_SA_PASSWORD"`, returning `None`.

### **Resolution Strategy - Part A: Explicit Path Loading**

Modify `config.py` to explicitly load `.env` from the project root:

```python
from pathlib import Path
from dotenv import load_dotenv

# Resolve project root (go up from python/ to project root)
PROJECT_ROOT = Path(__file__).resolve().parent.parent
ENV_FILE = PROJECT_ROOT / '.env'

# Load with explicit path and override existing values
load_dotenv(dotenv_path=ENV_FILE, override=True)

# Retrieve password
DB_PASSWORD = os.getenv('MSSQL_SA_PASSWORD', '')
if not DB_PASSWORD:
    raise ValueError(f"DB_PASSWORD is empty. Check {ENV_FILE}")
```

**Why This Works:**
- ✅ `Path(__file__).resolve().parent.parent` navigates from `python/config.py` up to project root
- ✅ Explicit `dotenv_path` parameter ensures correct file is loaded
- ✅ Works regardless of working directory when running the script

### **Resolution Strategy - Part B: Regenerate .env Without BOM**

1. **Delete the corrupted .env file**
2. **Recreate it using PowerShell without BOM:**

```powershell
# Create .env with pure UTF-8 (no BOM) using PowerShell
$content = "MSSQL_SA_PASSWORD=YourStrongPassword123!"
[System.IO.File]::WriteAllText("D:\MINE\conversion-core-project\.env", $content, [System.Text.Encoding]::UTF8)
```

3. **Verify no BOM:**
```powershell
# Read first few bytes - should NOT start with EF BB BF
Get-Content .env -Encoding Byte -TotalCount 3
```

**Why This Works:**
- ✅ PowerShell `[System.Text.Encoding]::UTF8` writes pure UTF-8 without BOM
- ✅ Avoids editor corruption (Notepad, VS Code default settings)
- ✅ `python-dotenv` now reads correct variable name

---

## Error 3: ODBC Driver Not Found (IM002)

### **Error Message**
```
pyodbc.InterfaceError: ('IM002', '[IM002] [Microsoft][ODBC Driver Manager] 
Data source name not found and no default driver specified')
```

### **Root Cause**
The connection string was configured to use "ODBC Driver 18 for SQL Server", but this driver wasn't installed on the system. Windows ODBC Driver Manager can't find the driver and raises IM002.

### **Resolution Strategy: Auto-Detect & Fallback**

Implement driver resolution logic that checks available drivers and falls back intelligently:

```python
def _resolve_driver():
    """
    Auto-detect installed ODBC drivers.
    Try in order: [configured] → Driver 17 → Driver 18 → Native Client → SQL Server
    """
    import pyodbc
    
    installed_drivers = pyodbc.drivers()
    priority_drivers = [
        "ODBC Driver 17 for SQL Server",
        "ODBC Driver 18 for SQL Server",
        "SQL Server Native Client 11.0",
        "SQL Server"
    ]
    
    for driver in priority_drivers:
        if driver in installed_drivers:
            return driver
    
    raise Exception(f"No ODBC driver found. Installed: {installed_drivers}")

def build_conn_str(host, port, user, password, encrypt='no'):
    """Build connection string with selected driver."""
    driver = _resolve_driver()
    return (
        f"Driver={{{driver}}};"
        f"Server={host},{port};"
        f"Database=master;"
        f"UID={user};PWD={password};"
        f"Encrypt={encrypt};TrustServerCertificate=yes;"
    )
```

**Why This Works:**
- ✅ `pyodbc.drivers()` returns list of installed drivers on system
- ✅ Priority order ensures most common (Driver 17) is tried first
- ✅ Falls back gracefully instead of hard-failing
- ✅ Clear error message shows what drivers are actually installed

**Implementation:**
- Update `config.py` default: change `DB_DRIVER` from "ODBC Driver 18" to "ODBC Driver 17"
- Update `db.py` to call `_resolve_driver()` before building connection string
- Log resolved driver for debugging

---

## Error 4: SSL/TLS Certificate Error (08001)

### **Error Message**
```
pyodbc.OperationalError: ('08001', '[08001] [Microsoft][ODBC SQL Server Driver]
SSL Security error (18) (SQLDriverConnect); [08001] [Microsoft][ODBC SQL Server Driver]
[DBNETLIB]ConnectionOpen (SecDoClientHandshake()). (271)')
```

### **Root Cause**
The connection string was configured with `Encrypt=yes;TrustServerCertificate=yes`. 

For **local Docker SQL Server**, this causes issues because:
1. Docker SQL Server uses a **self-signed certificate**
2. Windows certificate store doesn't trust self-signed certs by default
3. Even with `TrustServerCertificate=yes`, the ODBC driver can't perform the TLS handshake

### **Resolution Strategy: Encryption Mode Fallback**

Implement a retry mechanism that attempts encryption modes in order:

```python
def get_connection(autocommit=False):
    """
    Connect to SQL Server with automatic encryption fallback.
    Try modes in order: configured → no → optional
    """
    encryption_modes = ['no', 'optional']  # Start with 'no' for local Docker
    
    for encrypt_mode in encryption_modes:
        try:
            conn_str = build_conn_str(
                host=DB_HOST,
                port=DB_PORT,
                user=DB_USER,
                password=DB_PASSWORD,
                encrypt=encrypt_mode
            )
            conn = pyodbc.connect(conn_str, timeout=10, autocommit=autocommit)
            print(f"✓ Connected with Encrypt={encrypt_mode}")
            return conn
            
        except pyodbc.OperationalError as e:
            # If this is the last mode, raise the error
            if encrypt_mode == encryption_modes[-1]:
                raise
            # Otherwise, try next mode
            continue
```

**Why This Works:**
- ✅ `Encrypt=no` disables TLS (fine for local Docker behind firewall)
- ✅ `Encrypt=optional` allows connection with or without encryption
- ✅ Falls back automatically without user intervention
- ✅ Separates SSL errors from driver-not-found errors

**Configuration:**
- Set `DB_ENCRYPT=no` as default in `config.py` for local development
- Connection string tries `Encrypt=no` first, falls back to `optional`
- Production environments can override with `DB_ENCRYPT=yes`

---

## Error 5: Container Not Running

### **Error Message**
```
pyodbc.OperationalError: ('08001', '[08001] [Microsoft][ODBC SQL Server Driver]
[DBNETLIB]SQL Server does not exist or access denied.')
```

### **Root Cause**
The Docker SQL Server container (`sqlserver-dev`) had stopped or wasn't running. The script successfully resolved the driver and encryption settings, but couldn't reach the database server at all.

### **Resolution Strategy: Verify Container Status**

Before running the pipeline, always verify the container is running:

```powershell
# Check container status
docker-compose ps

# Expected output:
# NAME              STATUS
# sqlserver-dev     Up X minutes
```

If not running, restart:

```powershell
cd D:\MINE\conversion-core-project

# Start containers
docker-compose up -d

# Wait for SQL Server to boot (30-60 seconds)
Start-Sleep -Seconds 30

# Verify
docker-compose ps
```

**Debugging Connection Issues:**

```powershell
# Test connection directly with sqlcmd (if installed)
sqlcmd -S localhost,1433 -U sa -P YourStrongPassword123!

# Or test with Python
python -c "
import pyodbc
conn = pyodbc.connect('Driver={ODBC Driver 17 for SQL Server};Server=localhost,1433;UID=sa;PWD=YourStrongPassword123!;Encrypt=no')
print('Connected!')
"
```

---

## Summary: Resolution Order

When `python python/run_conversion.py` fails, diagnose in this order:

| Error | Check | Fix |
|-------|-------|-----|
| Import errors | Relative import chain | Implement try/except fallback |
| DB_PASSWORD empty | `.env` file path & BOM corruption | Use `Path().parent.parent`, regenerate `.env` |
| IM002 driver error | ODBC drivers installed | Implement `_resolve_driver()` auto-detection |
| SSL error (08001) | Encryption mode mismatch | Add encryption mode fallback (`no` → `optional`) |
| Connection refused | Container running | `docker-compose ps` and restart if needed |

---

## Success Indicators

Once all fixes are applied, successful execution shows:

```
✓ run_conversion module loaded
✓ Run ID: 2026-08-13_XXXXXX
✓ Writing outputs to: D:\MINE\conversion-core-project\runs\2026-08-13_XXXXXX
✓ Connected
✓ Running 01_CreateDBs.sql ... OK (1123 ms)
✓ Running 02_Source_Permits.sql ... OK (45 ms)
✓ Running 03_Template_Permit_Setup.sql ... OK (30 ms)
✓ Running 04_Template_Permit_Load.sql ... OK (40 ms)
✓ Reports written: step_results.csv, run_summary.json, row_counts.csv, reject_reason_summary.csv

Done. Summary: success
```

**Artifacts generated:**
- `step_results.csv` — Timing & status for each script
- `run_summary.json` — Overall pipeline metrics
- `row_counts.csv` — Rows inserted/rejected per table
- `reject_reason_summary.csv` — Why data was rejected

---

## Key Learnings

1. **Path Resolution**: Always use `Path(__file__).resolve().parent.parent` for project root navigation
2. **Environment Files**: Avoid Windows editors for `.env`; use PowerShell or VS Code with "Save without BOM" setting
3. **Graceful Degradation**: Implement fallbacks for optional features (encryption, driver selection)
4. **Separation of Concerns**: Handle driver errors separately from connection errors
5. **Idempotency**: Each run is isolated, timestamped, and fully logged

---

## Next Steps: Phase 3 - Infrastructure as Code

Phase 2 is now complete and repeatable. Phase 3 will deploy this pipeline to AWS using Terraform:
- Provision VPC, EC2, RDS
- Deploy Python orchestrator to cloud
- Scale the pipeline across environments (dev, staging, prod)
