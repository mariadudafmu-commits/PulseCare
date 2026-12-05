# Helper script to run PulseCare on Android with optional env.json keys.
$ErrorActionPreference = "Stop"

$envFile = Join-Path $PSScriptRoot "env.json"

$devices = flutter devices --suppress-analytics 2>&1 | Out-String
if ($devices -notmatch "android-") {
  Write-Host "Nenhum dispositivo Android ativo encontrado. Iniciando emulador Medium_Phone_API_37.0..." -ForegroundColor Yellow
  flutter emulators --launch Medium_Phone_API_37.0
  Write-Host "Aguarde o emulador iniciar completamente e rode este script novamente se o Flutter não detectar a tempo." -ForegroundColor Yellow
  Start-Sleep -Seconds 10
}

if (Test-Path $envFile) {
  Write-Host "Iniciando PulseCare (Android) com chaves de env.json..." -ForegroundColor Cyan
  flutter run -d android --dart-define-from-file="$envFile"
} else {
  Write-Host "env.json não encontrado — iniciando em Modo Protótipo Local (7 dias base)." -ForegroundColor Magenta
  Write-Host "Dica: copie env.example.json para env.json e cole suas chaves gratuitas do Supabase e Gemini." -ForegroundColor Gray
  flutter run -d android
}
