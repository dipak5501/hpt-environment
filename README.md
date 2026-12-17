# HPT environment setup

Use this guide on Windows to install the tools needed to clone repositories, use GitHub from the terminal, and work on Node.js projects. Run the steps from top to bottom. `setup.ps1` is safe to run again: it checks what is already installed, prints versions, and does not remove or replace an existing install.

## Tools, in install order

1. **Git** — clone repositories and commit. Verify with `git --version`. Minimum used here: 2.56.1. Winget id: `Git.Git`.
2. **GitHub CLI** — create and inspect repositories after Git is available. Verify with `gh --version`. Minimum used here: 2.108.0. Winget id: `GitHub.cli`.
3. **Node.js LTS** — includes npm. Verify with `node -v`, then `npm -v`. Winget id: `OpenJS.NodeJS.LTS`.

Node is required because these public projects are Node and npm projects:

- `clearinstall` — TypeScript and Vite. No `engines` field.
- `localpulse` — Next.js, React, and TypeScript. No `engines` field.
- `keepcut` — React, Vite, and TypeScript. `package.json` sets `"engines": { "node": ">=20.19" }`.

Install a current Node.js LTS so `node` and `npm` are on `PATH`. The minimum to satisfy keepcut is 20.19.0. The LTS package in winget at the time of this guide is 26.15.0.

Open a new terminal after each installer so the updated `PATH` is picked up before you verify the next tool.

## Check or install with the script

From this folder:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\setup.ps1
```

The script:

- Looks for `git`, `gh`, `node`, and `npm` on `PATH`.
- If a command is missing, looks in the usual install folders (`C:\Program Files\Git\cmd`, `C:\Program Files\GitHub CLI`, `C:\Program Files\nodejs`) and skips the install when the tool is already there.
- Prints the version it found.
- Calls `winget` only for a tool that is actually missing.
- Uses `winget install --disable-interactivity`, so it will not wait on an administrator prompt. If the install needs elevation, the script prints that and continues with the remaining tools.
- Leaves an older install in place and reports that the version is below the minimum.

`environment.json` lists the same tools, minimum versions, winget ids, and the commands to verify.

## Install by hand

If you prefer to install everything yourself:

```powershell
winget install --id Git.Git -e --accept-package-agreements --accept-source-agreements
winget install --id GitHub.cli -e --accept-package-agreements --accept-source-agreements
winget install --id OpenJS.NodeJS.LTS -e --accept-package-agreements --accept-source-agreements
```

Git and Node.js LTS often need an administrator approval. GitHub CLI may install without one. If winget stops and asks for elevation, approve it or re-run that command from an administrator PowerShell, then open a normal terminal and verify:

```powershell
git --version
gh --version
node -v
npm -v
```

## Sign in to GitHub

After `gh --version` works:

```powershell
gh auth status
```

If that reports that you are not logged in:

```powershell
gh auth login
```

Do not store a personal access token in this repository, in `setup.ps1`, or in `environment.json`.

## Portable Node.js

A normal `node -v` on `PATH` is the check that matters. A portable unzip of Node.js v26.15.0 may also exist at:

`%LOCALAPPDATA%\node-v26.15.0-win-x64`

That copy is optional. Use it only when Node.js LTS is not installed yet and you need `node` in the current window:

```powershell
$env:Path = "$env:LOCALAPPDATA\node-v26.15.0-win-x64;" + $env:Path
node -v
npm -v
```

Closing the window drops that path change. It does not replace installing Node.js LTS.
