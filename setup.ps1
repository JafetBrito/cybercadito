# setup.ps1
$ErrorActionPreference = "Continue"

$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $RootDir

Write-Host "==> Checking Podman installation..."
if (-not (Get-Command podman -ErrorAction SilentlyContinue)) {
    Write-Host "Podman is not installed. Aborting." -ForegroundColor Red
    exit 1
}

Write-Host "==> Checking podman machine status..."
$machineList = podman machine list --format "{{.Name}}\t{{.Running}}" 2>$null
if (-not $machineList) {
    Write-Host "No podman machine found. Initializing..."
    podman machine init
    podman machine start
} else {
    $running = podman machine list --format "{{.Running}}" | Select-Object -First 1
    if ($running -ne "true") {
        Write-Host "Starting podman machine..."
        podman machine start
    }
}

Write-Host "==> Checking podman compose support..."
podman compose version 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Host "podman compose is not available. Aborting." -ForegroundColor Red
    exit 1
}

if (-not (Test-Path ".env")) {
    Write-Host "==> Creating .env from .env.example..."
    Copy-Item ".env.example" ".env"
    Write-Host "!! Edit .env with your secrets before continuing." -ForegroundColor Yellow
}

if (-not (Test-Path "backend/package.json")) {
    Write-Host "==> Scaffolding MedusaJS backend..."
    if (Test-Path "_scaffold_backend") { Remove-Item -Recurse -Force "_scaffold_backend" }
    npx create-medusa-app@latest _scaffold_backend --skip-db --no-browser
    Get-ChildItem -Path "_scaffold_backend" -Force | ForEach-Object {
        Copy-Item -Path $_.FullName -Destination "backend" -Recurse -Force
    }
    Remove-Item -Recurse -Force "_scaffold_backend"
}

if (-not (Test-Path "storefront/package.json")) {
    Write-Host "==> Scaffolding Next.js storefront..."
    if (Test-Path "_scaffold_storefront") { Remove-Item -Recurse -Force "_scaffold_storefront" }
    npx create-next-app@latest _scaffold_storefront --typescript --tailwind --eslint --app --src-dir --import-alias "@/*" --use-npm --yes
    Get-ChildItem -Path "_scaffold_storefront" -Force | ForEach-Object {
        Copy-Item -Path $_.FullName -Destination "storefront" -Recurse -Force
    }
    Remove-Item -Recurse -Force "_scaffold_storefront"
}

Write-Host "==> Building images with podman compose..."
podman compose build

Write-Host "==> Starting containers..."
podman compose up -d

Write-Host "==> Waiting for Postgres to become healthy..."
$pgUser = (Get-Content ".env" | Where-Object { $_ -match "^POSTGRES_USER=" }) -replace "POSTGRES_USER=", ""
do {
    Start-Sleep -Seconds 2
    podman exec medusa-postgres pg_isready -U $pgUser | Out-Null
    $ready = $?
} until ($ready)

Write-Host "==> Running Medusa database migrations..."
podman exec medusa-backend npx medusa db:migrate

Write-Host "==> Setup complete." -ForegroundColor Green
Write-Host "Backend:    http://localhost:9000"
Write-Host "Storefront: http://localhost:8000"
