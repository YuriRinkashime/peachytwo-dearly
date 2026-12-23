[CmdletBinding()]
param([switch]$Help)

$ErrorActionPreference = 'Stop'
if ($Help) {
    Write-Host @'
Usage: .\.agents\skills\release-semver\scripts\create_keystore.ps1 [-Help]

Run once in a private PowerShell window with JDK 17 installed.
Creates android/app/upload-keystore.jks and android/key.properties.
Prints four GitHub Actions secrets, including a generated password shared
by the store and key. Save both files securely for all future releases.
Do not commit them, share the console output, or log the session.
Existing signing files are never overwritten.
'@
    return
}

$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..\..\..')).Path
$store = Join-Path $root 'android\app\upload-keystore.jks'
$properties = Join-Path $root 'android\key.properties'
foreach ($path in @($store, $properties)) {
    if (Test-Path -LiteralPath $path) {
        throw "Signing file already exists at $path. Keep the original for future updates."
    }
}

$keytool = if ($env:JAVA_HOME) { Join-Path $env:JAVA_HOME 'bin\keytool.exe' }
if (-not $keytool -or -not (Test-Path -LiteralPath $keytool -PathType Leaf)) {
    $keytool = (Get-Command keytool.exe -CommandType Application -ErrorAction Stop).Source
}

$aliasName = 'dearly'
$bytes = New-Object byte[] 32
$random = [Security.Cryptography.RandomNumberGenerator]::Create()
try {
    $random.GetBytes($bytes)
    $password = [Convert]::ToBase64String($bytes)
} finally {
    $random.Dispose()
}

# Keep the password off the keytool command line and out of shell history.
$previous = $env:DEARLY_KEYTOOL_PASSWORD
try {
    $env:DEARLY_KEYTOOL_PASSWORD = $password
    & $keytool -genkeypair -noprompt -storetype JKS -keystore $store `
        -alias $aliasName -keyalg RSA -keysize 3072 -validity 10000 `
        -dname 'CN=Peachytwo Dearly' -storepass:env DEARLY_KEYTOOL_PASSWORD `
        -keypass:env DEARLY_KEYTOOL_PASSWORD
    if ($LASTEXITCODE -ne 0) { throw "keytool failed with exit code $LASTEXITCODE." }
} finally {
    $env:DEARLY_KEYTOOL_PASSWORD = $previous
}

$encoded = [Convert]::ToBase64String([IO.File]::ReadAllBytes($store))
@(
    'storeFile=upload-keystore.jks'
    "storePassword=$password"
    "keyAlias=$aliasName"
    "keyPassword=$password"
) | Out-File -LiteralPath $properties -Encoding ascii -NoClobber

Write-Host 'Back up both files securely. Paste these values into GitHub Actions repository secrets.'
Write-Host "ANDROID_KEYSTORE_BASE64=$encoded"
Write-Host "ANDROID_KEYSTORE_PASSWORD=$password"
Write-Host "ANDROID_KEY_ALIAS=$aliasName"
Write-Host "ANDROID_KEY_PASSWORD=$password"
