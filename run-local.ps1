param(
    [string]$DeepSeekApiKey = $env:DEEPSEEK_API_KEY,
    [string]$DatabaseUrl = $env:DATABASE_URL,
    [string]$SmtpHost = $env:SMTP_HOST,
    [string]$SmtpPort = $env:SMTP_PORT,
    [string]$SmtpUsername = $env:SMTP_USERNAME,
    [string]$SmtpPassword = $env:SMTP_PASSWORD,
    [string]$ProjectOwnerEmail = $env:PROJECT_OWNER_EMAIL,
    [string]$AlertFromEmail = $env:ALERT_FROM_EMAIL
)

$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$backendDir = Join-Path $projectRoot "backend"
$frontendDir = Join-Path $projectRoot "frontend"
$venvPython = Join-Path $backendDir ".venv\Scripts\python.exe"
$backendOutLog = Join-Path $projectRoot "backend-run.out.log"
$backendErrLog = Join-Path $projectRoot "backend-run.err.log"

function Get-PythonCommand {
    foreach ($command in @("py", "python")) {
        $found = Get-Command $command -ErrorAction SilentlyContinue
        if ($found) {
            try {
                & $command --version *> $null
                if ($LASTEXITCODE -eq 0) {
                    return $command
                }
            }
            catch {
                continue
            }
        }
    }

    return $null
}

function Read-SecretPlainText($prompt) {
    $secureValue = Read-Host $prompt -AsSecureString
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureValue)
    try {
        return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    }
    finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    }
}

function Get-ConfigValue($currentValue, $name) {
    if ($currentValue) {
        return $currentValue
    }

    $userValue = [Environment]::GetEnvironmentVariable($name, "User")
    if ($userValue) {
        return $userValue
    }

    return [Environment]::GetEnvironmentVariable($name, "Machine")
}

function Invoke-Checked($description, $scriptBlock) {
    Write-Host $description
    & $scriptBlock
    if ($LASTEXITCODE -ne 0) {
        throw "$description failed with exit code $LASTEXITCODE."
    }
}

$DeepSeekApiKey = Get-ConfigValue $DeepSeekApiKey "DEEPSEEK_API_KEY"
$DatabaseUrl = Get-ConfigValue $DatabaseUrl "DATABASE_URL"
$SmtpHost = Get-ConfigValue $SmtpHost "SMTP_HOST"
$SmtpPort = Get-ConfigValue $SmtpPort "SMTP_PORT"
$SmtpUsername = Get-ConfigValue $SmtpUsername "SMTP_USERNAME"
$SmtpPassword = Get-ConfigValue $SmtpPassword "SMTP_PASSWORD"
$ProjectOwnerEmail = Get-ConfigValue $ProjectOwnerEmail "PROJECT_OWNER_EMAIL"
$AlertFromEmail = Get-ConfigValue $AlertFromEmail "ALERT_FROM_EMAIL"

if (-not $DeepSeekApiKey) {
    $DeepSeekApiKey = Read-SecretPlainText "Enter DEEPSEEK_API_KEY"
}

if (-not $DeepSeekApiKey) {
    throw "DEEPSEEK_API_KEY is required."
}

if (-not $DatabaseUrl) {
    throw "DATABASE_URL is required. Set it to your Supabase session pooler connection string."
}

$pythonCommand = Get-PythonCommand
if (-not $pythonCommand) {
    throw "Python was not found. Install Python 3 from https://www.python.org/downloads/windows/ and tick 'Add python.exe to PATH', then open a new PowerShell window."
}

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw "Flutter was not found. Install Flutter and make sure it is available in PATH."
}

if (-not (Test-Path $venvPython)) {
    Write-Host "Creating Python virtual environment..."
    & $pythonCommand -m venv (Join-Path $backendDir ".venv")
}

Invoke-Checked "Installing backend dependencies..." {
    & $venvPython -m pip install -r (Join-Path $backendDir "requirements.txt")
}

$env:DEEPSEEK_API_KEY = $DeepSeekApiKey
$env:DATABASE_URL = $DatabaseUrl
if ($SmtpHost) {
    $env:SMTP_HOST = $SmtpHost
}
if ($SmtpPort) {
    $env:SMTP_PORT = $SmtpPort
}
if ($SmtpUsername) {
    $env:SMTP_USERNAME = $SmtpUsername
}
if ($SmtpPassword) {
    $env:SMTP_PASSWORD = $SmtpPassword
}
if ($ProjectOwnerEmail) {
    $env:PROJECT_OWNER_EMAIL = $ProjectOwnerEmail
}
if ($AlertFromEmail) {
    $env:ALERT_FROM_EMAIL = $AlertFromEmail
}

Invoke-Checked "Checking backend configuration..." {
    & $venvPython (Join-Path $backendDir "manage.py") check
}

Write-Host "Starting Django backend on http://localhost:8000 ..."
if (Test-Path $backendOutLog) {
    Remove-Item $backendOutLog
}
if (Test-Path $backendErrLog) {
    Remove-Item $backendErrLog
}
$backendProcess = Start-Process -FilePath $venvPython `
    -ArgumentList @("manage.py", "runserver", "8000") `
    -WorkingDirectory $backendDir `
    -RedirectStandardOutput $backendOutLog `
    -RedirectStandardError $backendErrLog `
    -WindowStyle Hidden `
    -PassThru

Start-Sleep -Seconds 2
if ($backendProcess.HasExited) {
    throw "Django backend failed to start. Check backend-run.err.log and backend-run.out.log."
}

try {
    Write-Host "Starting Flutter web in Chrome..."
    Push-Location $frontendDir
    Invoke-Checked "Installing Flutter dependencies..." {
        flutter pub get
    }
    Invoke-Checked "Launching Flutter web in Chrome..." {
        flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000/api
    }
}
finally {
    Pop-Location
    if ($backendProcess -and -not $backendProcess.HasExited) {
        Write-Host "Stopping Django backend..."
        Stop-Process -Id $backendProcess.Id
    }
}
