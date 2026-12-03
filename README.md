# Let's Buy It — Self-Hosted Production Deployment Package (Windows & Linux)

This repository contains deployment-ready application artifacts and automated management scripts for **Let's Buy It Universal POS & Commerce**.

## Quick Installation on Windows (Recommended)

### Option A: Single-File One-Click Installer (No Git or Repo Needed First)
1. Download or copy only [`setup-pos.bat`](https://raw.githubusercontent.com/QamarSandhu/local_POS/main/setup-pos.bat) onto the new Windows computer.
2. Right-click `setup-pos.bat` and select **Run as Administrator**.
   It automatically installs **Git**, clones `local_POS` into `C:\LetsBuyItPOS`, installs **Node.js** & **PostgreSQL**, configures `.env`, runs migrations/seed, starts the app, and registers Windows boot auto-start.

### Option B: From an Existing Clone
```cmd
git clone https://github.com/QamarSandhu/local_POS.git
cd local_POS
install.bat
```
*(Run as Administrator, or: `powershell -ExecutionPolicy Bypass -File scripts\install.ps1`)*

### What the Installer Automates on Windows:
- Checks environment prerequisites, disk space, and open ports.
- Detects or installs Git for Windows, compatible Node.js LTS, and PostgreSQL 17 (with Automatic service startup).
- Preserves existing `.env` / `config\.env` credentials on re-runs (and saves `config\.env.backup`), or creates dedicated `letsbuyit_business` database and `letsbuyit_app` user.
- Installs backend runtime dependencies, runs all TypeORM database migrations, and runs initial production seeders.
- Creates Desktop shortcut, Startup folder shortcut, and a **Windows Task Scheduler boot task (`LetsBuyIt-POS-AutoStart`)** so the POS auto-starts even after full shutdown and restart.
- Starts POS services immediately at `http://localhost:3000` (Web) and `http://localhost:3001` (API).

## Management Commands on Windows

| Action | How to Run |
| :--- | :--- |
| **Start POS Services** | Double-click `start.bat` or run `scripts\start.bat` |
| **Stop POS Services** | Double-click `stop.bat` or run `scripts\stop.bat` |
| **Check System Status** | Double-click `status.bat` or run `scripts\status.bat` |
| **Update to Latest Version** | Right-click `update.bat` ➔ **Run as Administrator** |
| **Create Local Backup** | Double-click `backup.bat` or run `scripts\backup.bat` |
| **Restore a Backup** | Run `scripts\restore.bat` |

---

## Linux (Ubuntu LTS) Installation

```bash
git clone https://github.com/QamarSandhu/local_POS.git
cd local_POS
sudo bash scripts/install.sh
```
