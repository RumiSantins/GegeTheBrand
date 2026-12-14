param(
    [switch]$BackendOnly,
    [switch]$FrontendOnly
)

$ErrorActionPreference = "Continue"

$ProjectId = "gegethebrand-cloud"
$Account = "rumisanz.04.se@gmail.com"
$Region = "southamerica-west1"
$ServiceName = "gegethebrand-api"
$DbBucket = "gegethebrand-cloud-db-prod"
$UploadsBucket = "gegethebrand-cloud-uploads-prod"
$RuntimeSa = "gegethebrand-run@$ProjectId.iam.gserviceaccount.com"
$DeploySa = "gegethebrand-deploy@$ProjectId.iam.gserviceaccount.com"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$env:CLOUDSDK_METRICS_ENVIRONMENT = if ($env:CLOUDSDK_METRICS_ENVIRONMENT) { "$env:CLOUDSDK_METRICS_ENVIRONMENT datacloud.antigravity" } else { "datacloud.antigravity" }

Push-Location $RepoRoot
try {
    if (-not $FrontendOnly) {
        Write-Host "==> Desplegando backend ($ServiceName) en Cloud Run ($Region)..." -ForegroundColor Cyan
        & gcloud run deploy $ServiceName `
            "--source=./backend" `
            "--region=$Region" `
            "--project=$ProjectId" `
            "--account=$Account" `
            "--service-account=$RuntimeSa" `
            "--allow-unauthenticated" `
            "--execution-environment=gen2" `
            "--min-instances=0" `
            "--max-instances=1" `
            "--cpu-throttling" `
            "--memory=512Mi" `
            "--cpu=1" `
            "--timeout=60" `
            "--add-volume=name=uploads,type=cloud-storage,bucket=$UploadsBucket" `
            "--add-volume-mount=volume=uploads,mount-path=/app/static/uploads" `
            "--set-env-vars=DATABASE_PATH=/app/data/database.db,GCS_DB_BUCKET=$DbBucket,GCS_SEED_OBJECT=seed/database.db,ALGORITHM=HS256,ACCESS_TOKEN_EXPIRE_MINUTES=1440" `
            "--set-secrets=SECRET_KEY=gegethebrand-secret-key:latest,ADMIN_USERNAME=gegethebrand-admin-username:latest,ADMIN_PASSWORD_HASH=gegethebrand-admin-password-hash:latest" `
            "--quiet"
        if ($LASTEXITCODE -ne 0) {
            throw "Fallo al desplegar el backend en Cloud Run."
        }
    }

    if (-not $BackendOnly) {
        Write-Host "==> Compilando frontend (npm run build)..." -ForegroundColor Cyan
        & npm run build
        if ($LASTEXITCODE -ne 0) {
            throw "Fallo en npm run build."
        }

        $KeyPath = Join-Path $env:TEMP ("gege-fb-deploy-" + [guid]::NewGuid().ToString("N") + ".json")
        $XdgDir = Join-Path $env:TEMP ("gege-xdg-empty-" + [guid]::NewGuid().ToString("N"))
        $PrevGoogleCreds = $env:GOOGLE_APPLICATION_CREDENTIALS
        $PrevXdgConfig = $env:XDG_CONFIG_HOME
        $KeyId = $null

        try {
            New-Item -ItemType Directory -Path $XdgDir -Force | Out-Null
            & gcloud iam service-accounts keys create $KeyPath `
                "--iam-account=$DeploySa" `
                "--project=$ProjectId" `
                "--account=$Account" `
                "--quiet" | Out-Null
            if ($LASTEXITCODE -ne 0 -or -not (Test-Path $KeyPath)) {
                throw "No se pudo crear la clave temporal para desplegar Firebase Hosting."
            }

            $KeyJson = Get-Content -Raw $KeyPath | ConvertFrom-Json
            $KeyId = $KeyJson.private_key_id

            $env:GOOGLE_APPLICATION_CREDENTIALS = $KeyPath
            $env:XDG_CONFIG_HOME = $XdgDir

            Write-Host "==> Desplegando frontend en Firebase Hosting ($ProjectId)..." -ForegroundColor Cyan
            & npx --yes firebase-tools deploy --only hosting --project $ProjectId --non-interactive
            if ($LASTEXITCODE -ne 0) {
                throw "Fallo al desplegar Firebase Hosting."
            }
        }
        finally {
            if ($null -eq $PrevGoogleCreds) { Remove-Item Env:GOOGLE_APPLICATION_CREDENTIALS -ErrorAction SilentlyContinue } else { $env:GOOGLE_APPLICATION_CREDENTIALS = $PrevGoogleCreds }
            if ($null -eq $PrevXdgConfig) { Remove-Item Env:XDG_CONFIG_HOME -ErrorAction SilentlyContinue } else { $env:XDG_CONFIG_HOME = $PrevXdgConfig }
            if (Test-Path $KeyPath) { Remove-Item $KeyPath -Force -ErrorAction SilentlyContinue }
            if (Test-Path $XdgDir) { Remove-Item $XdgDir -Recurse -Force -ErrorAction SilentlyContinue }
            if (Test-Path (Join-Path $RepoRoot "firebase-debug.log")) { Remove-Item (Join-Path $RepoRoot "firebase-debug.log") -Force -ErrorAction SilentlyContinue }
            if ($KeyId) {
                & gcloud iam service-accounts keys delete $KeyId `
                    "--iam-account=$DeploySa" `
                    "--project=$ProjectId" `
                    "--account=$Account" `
                    "--quiet" | Out-Null
            }
        }
    }

    Write-Host "==> Ejecutando smoke check en https://gegethebrand.com ..." -ForegroundColor Cyan
    $HomeRes = Invoke-WebRequest -Uri "https://gegethebrand.com/" -UseBasicParsing -TimeoutSec 20
    $HealthRes = Invoke-WebRequest -Uri "https://gegethebrand.com/api/health" -UseBasicParsing -TimeoutSec 20
    Write-Host ("Home: HTTP " + $HomeRes.StatusCode + " | API Health: HTTP " + $HealthRes.StatusCode + " " + $HealthRes.Content) -ForegroundColor Green
}
finally {
    Pop-Location
}
