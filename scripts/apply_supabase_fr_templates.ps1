param(
    [Parameter(Mandatory = $false)]
    [string]$AccessToken = $env:SUPABASE_ACCESS_TOKEN,
    [string]$ProjectRef = "lcurkxkouemddgvwqgvb"
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($AccessToken)) {
    Write-Host "Veuillez définir SUPABASE_ACCESS_TOKEN ou passer -AccessToken <sbp_...>." -ForegroundColor Yellow
    Write-Host "Créez un token scopé (auth_config:write) sur : https://supabase.com/dashboard/account/tokens"
    exit 1
}

$root = Split-Path -Parent $PSScriptRoot
$jsonPath = Join-Path $root "supabase\templates\auth_email_config_fr.json"
$bodyBytes = [System.IO.File]::ReadAllBytes($jsonPath)

$uri = "https://api.supabase.com/v1/projects/$ProjectRef/config/auth"
$headers = @{
    "Authorization" = "Bearer $AccessToken"
    "Content-Type"  = "application/json; charset=utf-8"
}

$response = Invoke-RestMethod -Uri $uri -Method Patch -Headers $headers -Body $bodyBytes
Write-Host "Modèles d'e-mails traduits en français appliqués avec succès sur le projet $ProjectRef !" -ForegroundColor Green
