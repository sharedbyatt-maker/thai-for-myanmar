param(
    [Parameter(Mandatory = $true)]
    [string]$KeystorePath,
    [Parameter(Mandatory = $true)]
    [string]$PasswordFile,
    [string]$KeyAlias = "changthai-upload",
    [string]$OutputAab = "Chang-Thai-release-signed.aab",
    [string]$JavaHome = "C:\Program Files\Android\Android Studio\jbr",
    [string]$StageRoot = "",
    [string]$DebugSymbolsOut = ""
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
$rootDir = if ($StageRoot) { $StageRoot } else { [System.IO.Path]::GetTempPath() }
New-Item -ItemType Directory -Force -Path $rootDir | Out-Null
$stage = Join-Path $rootDir ("chang-thai-aab-" + [Guid]::NewGuid().ToString("N").Substring(0, 8))
$stageTmp = Join-Path $stage "_tmp"
$origTemp = $env:TEMP
$origTmp = $env:TMP
New-Item -ItemType Directory -Force -Path $stageTmp | Out-Null
$env:TEMP = $stageTmp
$env:TMP = $stageTmp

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
    $javaTmp = $stageTmp.Replace("\", "/")
    $gpText = $gpText -replace 'org\.gradle\.jvmargs=.*', "org.gradle.jvmargs=-Xmx2G -XX:MaxMetaspaceSize=512m -Djava.io.tmpdir=$javaTmp"
    if ($gpText -notmatch 'org\.gradle\.daemon=') { $gpText += "`norg.gradle.daemon=false`n" }
    if ($gpText -notmatch 'org\.gradle\.workers\.max=') { $gpText += "org.gradle.workers.max=2`n" }
    if ($gpText -notmatch 'kotlin\.incremental=') { $gpText += "kotlin.incremental=false`n" }
    [System.IO.File]::WriteAllText($gp, $gpText, (New-Object System.Text.UTF8Encoding($false)))

    flutter pub get
    $debugSymbols = Join-Path $stage "build\debug-info"
    $aab = "$stage\build\app\outputs\bundle\release\app-release.aab"
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    flutter build appbundle --release `
        --obfuscate `
        --split-debug-info=$debugSymbols `
        --dart-define=ENABLE_ADS=true `
        --dart-define=ADMOB_PRODUCTION=true
    $buildExit = $LASTEXITCODE
    $ErrorActionPreference = $prevEap

    if (-not (Test-Path $aab)) {
        throw "flutter build appbundle failed with exit code $buildExit (app-release.aab not produced)"
    }
    if ($buildExit -ne 0) {
        Write-Host "=== Verifying stripped native debug symbols inside AAB via Python zipfile (cmdline-tools fallback) ==="
        $pyCheck = @"
import sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
    names = z.namelist()
has_flutter = any('libflutter.so.sym' in n or 'libflutter.so.dbg' in n for n in names)
has_app = any('libapp.so.sym' in n or 'libapp.so.dbg' in n for n in names)
print(f'AAB debug symbols check: libflutter={has_flutter}, libapp={has_app}')
sys.exit(0 if (has_flutter and has_app) else 1)
"@
        $pyCheck | python - $aab
        if ($LASTEXITCODE -ne 0) {
            throw "flutter build appbundle failed with exit code $buildExit and AAB is missing stripped debug symbols"
        }
    }
    Copy-Item -Force $aab $OutputAab
    if ($DebugSymbolsOut -and (Test-Path $debugSymbols)) {
        New-Item -ItemType Directory -Force -Path $DebugSymbolsOut | Out-Null
        Copy-Item -Recurse -Force "$debugSymbols\*" $DebugSymbolsOut
    }
    $info = Get-Item $OutputAab
    Write-Host "=== SIZE-OPTIMIZED SIGNED AAB READY ==="
    Write-Host "File: $($info.FullName) | Size: $([math]::Round($info.Length / 1MB, 2)) MB"
    keytool -printcert -jarfile $info.FullName | Select-String "Owner:|SHA256:|Valid from:"
} finally {
    $env:TEMP = $origTemp
    $env:TMP = $origTmp
    Set-Location $repo
    if (Test-Path $stage) { Remove-Item -Recurse -Force $stage -ErrorAction SilentlyContinue }
}
