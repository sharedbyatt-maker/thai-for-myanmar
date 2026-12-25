param(
    [Parameter(Mandatory = $true)]
    [string]$KeystorePath,
    [Parameter(Mandatory = $true)]
    [string]$PasswordFile,
    [string]$KeyAlias = "changthai-upload",
    [string]$OutputAab = "Chang-Thai-release-signed.aab",
    [string]$JavaHome = "C:\Program Files\Android\Android Studio\jbr"
)

$ErrorActionPreference = "Stop"

if (Test-Path $JavaHome) {
    $env:JAVA_HOME = $JavaHome
    $env:PATH = "$JavaHome\bin;$env:PATH"
}
if (-not $env:ANDROID_HOME -and (Test-Path "$env:LOCALAPPDATA\Android\Sdk")) {
    $env:ANDROID_HOME = "$env:LOCALAPPDATA\Android\Sdk"
    $env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
    $env:PATH = "$env:ANDROID_HOME\platform-tools;$env:PATH"
}

$repo = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$stage = Join-Path ([System.IO.Path]::GetTempPath()) ("chang-thai-aab-" + [Guid]::NewGuid().ToString("N").Substring(0, 8))
New-Item -ItemType Directory -Force -Path $stage | Out-Null

try {
    Set-Location $repo
    $tar = "$stage.tar"
    git archive --format=tar -o $tar HEAD
    tar -xf $tar -C $stage
    Remove-Item -Force $tar

    Set-Location $stage
    flutter create . --platforms=android --org=com.sharedbyatt --project-name=thai_for_myanmar
    python tool/configure_android.py

    Write-Host "=== Compacting Thai MP3 audio (24 kHz mono 64 kbps) ==="
    python tool/compact_audio.py --apply

    $jks = (Resolve-Path $KeystorePath).Path.Replace("\", "/")
    $pass = (Get-Content -Raw $PasswordFile).Trim()
    $keyProps = @"
storePassword=$pass
keyPassword=$pass
keyAlias=$KeyAlias
storeFile=$jks
"@
    [System.IO.File]::WriteAllText("$stage\android\key.properties", $keyProps, (New-Object System.Text.UTF8Encoding($false)))

    $gradlePath = "$stage\android\app\build.gradle.kts"
    $gradle = Get-Content -Raw -Encoding UTF8 $gradlePath
    $signingBlock = @"
import java.util.Properties
import java.io.FileInputStream

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

"@
    $gradle = $signingBlock + $gradle
    $gradle = $gradle -replace 'buildTypes\s*\{', @'
signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storeFile = file(keystoreProperties.getProperty("storeFile"))
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }

    buildTypes {
'@
    $gradle = $gradle -replace 'signingConfig = signingConfigs\.getByName\("debug"\)', 'signingConfig = signingConfigs.getByName("release")'
    [System.IO.File]::WriteAllText($gradlePath, $gradle, (New-Object System.Text.UTF8Encoding($false)))

    $gp = "$stage\android\gradle.properties"
    $gpText = Get-Content -Raw $gp
    $gpText = $gpText -replace 'org\.gradle\.jvmargs=.*', 'org.gradle.jvmargs=-Xmx2G -XX:MaxMetaspaceSize=512m'
    if ($gpText -notmatch 'org\.gradle\.daemon=') { $gpText += "`norg.gradle.daemon=false`n" }
    if ($gpText -notmatch 'org\.gradle\.workers\.max=') { $gpText += "org.gradle.workers.max=2`n" }
    [System.IO.File]::WriteAllText($gp, $gpText, (New-Object System.Text.UTF8Encoding($false)))

    flutter pub get
    $debugSymbols = Join-Path $stage "build\debug-info"
    flutter build appbundle --release `
        --obfuscate `
        --split-debug-info=$debugSymbols `
        --dart-define=ENABLE_ADS=true `
        --dart-define=ADMOB_PRODUCTION=true

    $aab = "$stage\build\app\outputs\bundle\release\app-release.aab"
    Copy-Item -Force $aab $OutputAab
    $info = Get-Item $OutputAab
    Write-Host "=== SIZE-OPTIMIZED SIGNED AAB READY ==="
    Write-Host "File: $($info.FullName) | Size: $([math]::Round($info.Length / 1MB, 2)) MB"
    keytool -printcert -jarfile $info.FullName | Select-String "Owner:|SHA256:|Valid from:"
} finally {
    Set-Location $repo
    if (Test-Path $stage) { Remove-Item -Recurse -Force $stage -ErrorAction SilentlyContinue }
}
