[CmdletBinding()]
param(
    [string]$ToolsRoot = (Join-Path $env:USERPROFILE 'violetdesk-tools')
)

$ErrorActionPreference = 'Stop'

$Versions = [ordered]@{
    Rust        = '1.75.0-x86_64-pc-windows-msvc'
    Flutter     = '3.24.5'
    Ndk         = '28.2.13676358'
    VcpkgCommit = '9e593bb18ea69cc5095e012465dcd675a822ed0d'
    Llvm        = '15.0.6'
}

$RepoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$TempRoot = Join-Path ([System.IO.Path]::GetTempPath()) 'violetdesk-bootstrap'

function Write-Step {
    param([string]$Message)
    Write-Host "==> $Message"
}

function Add-UserPath {
    param([Parameter(Mandatory)] [string]$Entry)

    $entries = @([Environment]::GetEnvironmentVariable('Path', 'User') -split ';' | Where-Object { $_ })
    if ($entries -notcontains $Entry) {
        [Environment]::SetEnvironmentVariable('Path', (($entries + $Entry) -join ';'), 'User')
    }
    if (@($env:Path -split ';') -notcontains $Entry) {
        $env:Path = "$Entry;$env:Path"
    }
}

function Get-File {
    param(
        [Parameter(Mandatory)] [string]$Uri,
        [Parameter(Mandatory)] [string]$Output
    )

    New-Item -ItemType Directory -Force -Path (Split-Path $Output) | Out-Null
    & curl.exe -L --fail --retry 3 --output $Output $Uri
    if ($LASTEXITCODE -ne 0) {
        throw "Download failed: $Uri"
    }
}

foreach ($name in 'JAVA_HOME', 'VCPKG_ROOT', 'ANDROID_HOME', 'ANDROID_SDK_ROOT') {
    $value = [Environment]::GetEnvironmentVariable($name, 'User')
    if ($value) { [Environment]::SetEnvironmentVariable($name, $value, 'Process') }
}
if ([Environment]::GetEnvironmentVariable('LIBCLANG_PATH', 'User')) {
    [Environment]::SetEnvironmentVariable('LIBCLANG_PATH', [Environment]::GetEnvironmentVariable('LIBCLANG_PATH', 'User'), 'Process')
}
foreach ($entry in @([Environment]::GetEnvironmentVariable('Path', 'User') -split ';' | Where-Object { $_ })) {
    Add-UserPath $entry
}
New-Item -ItemType Directory -Force -Path $ToolsRoot, $TempRoot | Out-Null

Write-Step 'Rust toolchain'
$cargoBin = Join-Path $env:USERPROFILE '.cargo\bin'
$rustc = Join-Path $cargoBin 'rustc.exe'
if (-not (Test-Path $rustc)) {
    $installer = Join-Path $TempRoot 'rustup-init.exe'
    Get-File 'https://static.rust-lang.org/rustup/dist/x86_64-pc-windows-msvc/rustup-init.exe' $installer
    & $installer -y --default-toolchain $Versions.Rust --profile minimal
    if ($LASTEXITCODE -ne 0) { throw 'rustup installation failed' }
} else {
    Write-Host "    Keeping existing $rustc"
}
Add-UserPath $cargoBin
$rustup = Join-Path $cargoBin 'rustup.exe'
if (Test-Path $rustup) {
    & $rustup toolchain install $Versions.Rust --profile minimal
    if ($LASTEXITCODE -ne 0) { throw 'Rust toolchain installation failed' }
    & $rustup target add aarch64-linux-android --toolchain $Versions.Rust
    if ($LASTEXITCODE -ne 0) { throw 'Rust Android target installation failed' }
    & $rustup component add rustfmt --toolchain $Versions.Rust
    if ($LASTEXITCODE -ne 0) { throw 'Rustfmt installation failed' }
}
$cargo = Join-Path $cargoBin 'cargo.exe'
if (-not (Test-Path (Join-Path $cargoBin 'cargo-expand.exe'))) {
    & $cargo install cargo-expand --version 1.0.95 --locked
    if ($LASTEXITCODE -ne 0) { throw 'cargo-expand installation failed' }
}
if (-not (Test-Path (Join-Path $cargoBin 'flutter_rust_bridge_codegen.exe'))) {
    & $cargo install flutter_rust_bridge_codegen --version 1.80.1 --features uuid --locked
    if ($LASTEXITCODE -ne 0) { throw 'flutter_rust_bridge_codegen installation failed' }
}

Write-Step 'Flutter SDK'
$flutterCandidates = @(
    (Join-Path $env:USERPROFILE 'sdk\flutter\bin\flutter.bat'),
    (Join-Path $ToolsRoot 'flutter\bin\flutter.bat')
)
$flutterBat = $flutterCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $flutterBat) {
    $archive = Join-Path $TempRoot "flutter_windows_$($Versions.Flutter)-stable.zip"
    Get-File "https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_$($Versions.Flutter)-stable.zip" $archive
    Expand-Archive -LiteralPath $archive -DestinationPath $ToolsRoot
    $flutterBat = Join-Path $ToolsRoot 'flutter\bin\flutter.bat'
} else {
    Write-Host "    Keeping existing $flutterBat"
}
Add-UserPath (Split-Path $flutterBat)
$flutterRoot = Split-Path (Split-Path $flutterBat -Parent) -Parent
$patchFiles = @(
    (Join-Path $RepoRoot '.github\patches\flutter_3.24.4_dropdown_menu_enableFilter.diff'),
    (Join-Path $PSScriptRoot 'patches\flutter_visual_studio_18.diff')
)
$rebuildFlutterTool = $false
foreach ($patchFile in $patchFiles) {
    & git -C $flutterRoot apply --reverse --check $patchFile 2>$null
    if ($LASTEXITCODE -ne 0) {
        & git -C $flutterRoot apply --check $patchFile
        if ($LASTEXITCODE -ne 0) { throw "Flutter compatibility patch does not apply: $patchFile" }
        & git -C $flutterRoot apply $patchFile
        if ($LASTEXITCODE -ne 0) { throw "Failed to apply Flutter compatibility patch: $patchFile" }
        $rebuildFlutterTool = $true
    }
}
if ($rebuildFlutterTool) {
    foreach ($cacheFile in 'flutter_tools.snapshot', 'flutter_tools.stamp') {
        $path = Join-Path $flutterRoot "bin\cache\$cacheFile"
        if (Test-Path $path) { Move-Item -LiteralPath $path -Destination (Join-Path $TempRoot "$cacheFile.before-violetdesk") -Force }
    }
    & $flutterBat --version
    if ($LASTEXITCODE -ne 0) { throw 'Flutter tool rebuild failed' }
}

Write-Step 'JDK 17'
$jdkJava = if ($env:JAVA_HOME) { Join-Path $env:JAVA_HOME 'bin\java.exe' } else { '' }
$jdkIs17 = $false
if ($jdkJava -and (Test-Path $jdkJava)) {
    $javaText = ((& $jdkJava -version 2>&1) | ForEach-Object { [string]$_ }) -join "`n"
    $jdkIs17 = $javaText -match 'version "17\.'
}
if (-not $jdkIs17) {
    $jdkRoot = Join-Path $ToolsRoot 'jdk17'
    if (Test-Path $jdkRoot) { throw "$jdkRoot already exists but is not a configured JDK 17" }
    $archive = Join-Path $TempRoot 'microsoft-jdk-17-windows-x64.zip'
    Get-File 'https://aka.ms/download-jdk/microsoft-jdk-17-windows-x64.zip' $archive
    Expand-Archive -LiteralPath $archive -DestinationPath $jdkRoot
    $foundJava = Get-ChildItem -LiteralPath $jdkRoot -Recurse -Filter java.exe | Where-Object { $_.FullName -match '\\bin\\java\.exe$' } | Select-Object -First 1
    if (-not $foundJava) { throw 'JDK 17 extraction did not contain bin\java.exe' }
    $env:JAVA_HOME = $foundJava.Directory.Parent.FullName
    [Environment]::SetEnvironmentVariable('JAVA_HOME', $env:JAVA_HOME, 'User')
    Add-UserPath (Join-Path $env:JAVA_HOME 'bin')
} else {
    Write-Host "    Keeping existing JAVA_HOME=$env:JAVA_HOME"
}

Write-Step 'LLVM/libclang for Flutter-Rust bridge generation'
$libclang = if ($env:LIBCLANG_PATH) { Join-Path $env:LIBCLANG_PATH 'libclang.dll' } else { '' }
if (-not $libclang -or -not (Test-Path $libclang)) {
    $llvmRoot = Join-Path $ToolsRoot "LLVM-$($Versions.Llvm)"
    if (-not (Test-Path (Join-Path $llvmRoot 'bin\libclang.dll'))) {
        $installer = Join-Path $TempRoot "LLVM-$($Versions.Llvm)-win64.exe"
        Get-File "https://github.com/llvm/llvm-project/releases/download/llvmorg-$($Versions.Llvm)/LLVM-$($Versions.Llvm)-win64.exe" $installer
        $process = Start-Process -FilePath $installer -ArgumentList '/S', "/D=$llvmRoot" -Wait -PassThru
        if ($process.ExitCode -ne 0) { throw "LLVM installer failed with exit code $($process.ExitCode)" }
    }
    $foundClang = Get-ChildItem -LiteralPath $llvmRoot -Recurse -Filter libclang.dll | Select-Object -First 1
    if (-not $foundClang) { throw 'LLVM extraction did not contain libclang.dll' }
    $libclang = $foundClang.FullName
    $env:LIBCLANG_PATH = $foundClang.DirectoryName
    [Environment]::SetEnvironmentVariable('LIBCLANG_PATH', $env:LIBCLANG_PATH, 'User')
    Add-UserPath $env:LIBCLANG_PATH
} else {
    Write-Host "    Keeping existing LIBCLANG_PATH=$env:LIBCLANG_PATH"
}

Write-Step 'vcpkg source at the pinned commit'
$vcpkgRoot = $env:VCPKG_ROOT
$vcpkgReady = $false
if ($vcpkgRoot -and (Test-Path (Join-Path $vcpkgRoot 'vcpkg.exe'))) {
    $marker = Join-Path $vcpkgRoot '.violetdesk-source-commit'
    $vcpkgReady = (Test-Path $marker) -and ((Get-Content -Raw -LiteralPath $marker).Trim() -eq $Versions.VcpkgCommit)
}
if (-not $vcpkgReady) {
    $vcpkgRoot = Join-Path $ToolsRoot ("vcpkg-" + $Versions.VcpkgCommit)
    if (-not (Test-Path (Join-Path $vcpkgRoot 'scripts\vcpkg.cmake'))) {
        $archive = Join-Path $TempRoot "vcpkg-$($Versions.VcpkgCommit).zip"
        Get-File "https://codeload.github.com/microsoft/vcpkg/zip/$($Versions.VcpkgCommit)" $archive
        Expand-Archive -LiteralPath $archive -DestinationPath $ToolsRoot -Force
    }
    if (-not (Test-Path (Join-Path $vcpkgRoot '.git'))) {
        & git init $vcpkgRoot
        if ($LASTEXITCODE -ne 0) { throw 'git init failed for vcpkg' }
    }
    if (-not (& git -C $vcpkgRoot remote get-url origin 2>$null)) {
        & git -C $vcpkgRoot remote add origin https://github.com/microsoft/vcpkg.git
    }
    & git -C $vcpkgRoot fetch origin master
    if ($LASTEXITCODE -ne 0) { throw 'vcpkg history fetch failed' }
    if (-not (Test-Path (Join-Path $vcpkgRoot 'vcpkg.exe'))) {
        & "$vcpkgRoot\bootstrap-vcpkg.bat" -disableMetrics
        if ($LASTEXITCODE -ne 0) { throw 'vcpkg bootstrap failed' }
    }
    Set-Content -LiteralPath (Join-Path $vcpkgRoot '.violetdesk-source-commit') -Value $Versions.VcpkgCommit -Encoding ascii
    $env:VCPKG_ROOT = $vcpkgRoot
    [Environment]::SetEnvironmentVariable('VCPKG_ROOT', $vcpkgRoot, 'User')
    Add-UserPath $vcpkgRoot
} else {
    Write-Host "    Keeping existing VCPKG_ROOT=$vcpkgRoot"
}

Write-Step 'Android NDK r28c'
$sdk = if ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } else { $env:ANDROID_HOME }
$ndkRoot = if ($sdk) { Join-Path $sdk ("ndk\" + $Versions.Ndk) } else { '' }
if (-not $ndkRoot -or -not (Test-Path (Join-Path $ndkRoot 'source.properties'))) {
    if (-not $sdk) { throw 'Install Android Studio and its Android SDK first' }
    $sdkManager = Join-Path $sdk 'cmdline-tools\latest\bin\sdkmanager.bat'
    if (-not (Test-Path $sdkManager)) { throw 'Android SDK command-line tools are missing' }
    if (-not $env:JAVA_HOME) { throw 'JAVA_HOME is required to run sdkmanager' }
    & $sdkManager ("ndk;" + $Versions.Ndk)
    if ($LASTEXITCODE -ne 0) { throw 'Android NDK installation failed' }
} else {
    Write-Host "    Keeping existing $ndkRoot"
}

Write-Step 'Python 3.12 build virtual environment'
$venvPython = Join-Path $RepoRoot '.venv\Scripts\python.exe'
if (-not (Test-Path $venvPython)) {
    $uv = Get-Command uv -ErrorAction SilentlyContinue
    if (-not $uv) { throw 'uv is required to locate or install Python 3.12' }
    $python = ((& $uv.Source python find 3.12) | Select-Object -Last 1).Trim()
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $python)) {
        & $uv.Source python install 3.12
        $python = ((& $uv.Source python find 3.12) | Select-Object -Last 1).Trim()
    }
    & $python -m venv (Join-Path $RepoRoot '.venv')
    if ($LASTEXITCODE -ne 0) { throw 'Python virtual environment creation failed' }
} else {
    Write-Host "    Keeping existing $venvPython"
}

Write-Step 'Environment bootstrap complete'
Write-Host 'Open a new terminal, then run scripts\violetdesk\check-environment.ps1.'
Write-Host 'Heavy project dependencies and builds are documented in docs\violetdesk\ENVIRONMENT.md.'
