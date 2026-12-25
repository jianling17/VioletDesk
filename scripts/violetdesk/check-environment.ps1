[CmdletBinding()]
param(
    [switch]$SkipDependencies
)

$ErrorActionPreference = 'Stop'

$Expected = [ordered]@{
    UpstreamTag     = '1.5.5'
    UpstreamCommit  = 'c8fcee54fa301850cbe22190e0c2dc38ba4f67bf'
    Rust            = '1.75.0'
    Flutter         = '3.24.5'
    JavaMajor       = 17
    CargoNdk        = '3.1.2'
    NdkRevision     = '28.2.13676358'
    VcpkgCommit     = '9e593bb18ea69cc5095e012465dcd675a822ed0d'
    AndroidTarget   = 'aarch64-linux-android'
    AndroidAbi      = 'arm64-v8a'
    WindowsTriplet  = 'x64-windows-static'
}

$script:Checks = @()

function Add-Check {
    param(
        [Parameter(Mandatory)] [string]$Name,
        [Parameter(Mandatory)] [bool]$Passed,
        [string]$Detail = ''
    )

    $script:Checks += [pscustomobject]@{ Name = $Name; Passed = $Passed; Detail = $Detail }
    $tag = if ($Passed) { 'PASS' } else { 'FAIL' }
    Write-Host ("[{0}] {1}: {2}" -f $tag, $Name, $Detail)
}

function Invoke-Capture {
    param([Parameter(Mandatory)] [scriptblock]$Command)

    try {
        $output = & $Command 2>&1
        return (($output | ForEach-Object { [string]$_ }) -join "`n").Trim()
    }
    catch {
        return ''
    }
}

function Refresh-UserEnvironment {
    foreach ($name in 'JAVA_HOME', 'VCPKG_ROOT', 'ANDROID_HOME', 'ANDROID_SDK_ROOT') {
        $value = [Environment]::GetEnvironmentVariable($name, 'User')
        if ($value) {
            [Environment]::SetEnvironmentVariable($name, $value, 'Process')
        }
    }

    $current = @($env:Path -split ';' | Where-Object { $_ })
    $userEntries = @([Environment]::GetEnvironmentVariable('Path', 'User') -split ';' | Where-Object { $_ })
    foreach ($entry in $userEntries) {
        if ($current -notcontains $entry) {
            $current += $entry
        }
    }
    $env:Path = $current -join ';'
}
if ([Environment]::GetEnvironmentVariable('LIBCLANG_PATH', 'User')) {
    [Environment]::SetEnvironmentVariable('LIBCLANG_PATH', [Environment]::GetEnvironmentVariable('LIBCLANG_PATH', 'User'), 'Process')
}

Refresh-UserEnvironment
$RepoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))

$git = Get-Command git -ErrorAction SilentlyContinue
Add-Check 'Git' ([bool]$git) $(if ($git) { (Invoke-Capture { & git --version }) } else { 'not found' })
if ($git) {
    $head = Invoke-Capture { & git -C $RepoRoot rev-parse HEAD }
    $isDescendant = & git -C $RepoRoot merge-base --is-ancestor $Expected.UpstreamCommit HEAD 2>$null
    $descendantOk = $LASTEXITCODE -eq 0
    Add-Check 'Repository baseline' $descendantOk "HEAD=$head; contains RustDesk $($Expected.UpstreamTag) ($($Expected.UpstreamCommit))"

    $sync = Invoke-Capture { & git -C $RepoRoot rev-parse upstream-sync }
    Add-Check 'upstream-sync branch' ($sync -eq $Expected.UpstreamCommit) "upstream-sync=$sync"

    $upstream = Invoke-Capture { & git -C $RepoRoot remote get-url upstream }
    Add-Check 'upstream remote' ($upstream -match 'rustdesk/rustdesk(?:\.git)?$') $upstream
}

$rustc = Join-Path $env:USERPROFILE '.cargo\bin\rustc.exe'
$rustup = Join-Path $env:USERPROFILE '.cargo\bin\rustup.exe'
$cargo = Join-Path $env:USERPROFILE '.cargo\bin\cargo.exe'
$rustVersion = if (Test-Path $rustc) { Invoke-Capture { & $rustc --version } } else { '' }
Add-Check 'Rust compiler' ($rustVersion -match ('^rustc ' + [regex]::Escape($Expected.Rust))) $rustVersion
Add-Check 'Rustup' (Test-Path $rustup) $(if (Test-Path $rustup) { Invoke-Capture { & $rustup --version } } else { 'not found' })
if (Test-Path $rustup) {
    $toolchains = Invoke-Capture { & $rustup toolchain list }
    $toolchainId = "$($Expected.Rust)-x86_64-pc-windows-msvc"
    Add-Check 'Rust MSVC toolchain' ($toolchains -match [regex]::Escape($toolchainId)) $toolchainId
    $targets = Invoke-Capture { & $rustup target list --installed --toolchain $toolchainId }
    Add-Check 'Rust Android target' ($targets -split "`n" -contains $Expected.AndroidTarget) "$($Expected.AndroidTarget); installed=$($targets -replace "`n", ', ')"
    $components = Invoke-Capture { & $rustup component list --installed --toolchain $toolchainId }
    Add-Check 'Rustfmt component' ($components -match '^rustfmt-' -or $components -match '(?m)^rustfmt') ($components -replace "`n", ', ')
}
$cargoNdk = if (Test-Path $cargo) { Invoke-Capture { & $cargo ndk --version } } else { '' }
Add-Check 'cargo-ndk' ($cargoNdk -match [regex]::Escape($Expected.CargoNdk)) $cargoNdk

$flutterCandidates = @(
    (Join-Path $env:USERPROFILE 'sdk\flutter\bin\flutter.bat'),
    (Join-Path $env:USERPROFILE 'violetdesk-tools\flutter\bin\flutter.bat')
)
$flutterExe = $flutterCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $flutterExe) {
    $command = Get-Command flutter -ErrorAction SilentlyContinue
    if ($command) { $flutterExe = $command.Source }
}
$flutterVersion = if ($flutterExe) { Invoke-Capture { & $flutterExe --version } } else { '' }
Add-Check 'Flutter SDK' ($flutterVersion -match ('Flutter ' + [regex]::Escape($Expected.Flutter))) $(if ($flutterExe) { "$flutterExe; $($flutterVersion -split "`n" | Select-Object -First 1)" } else { 'not found' })

$javaExe = if ($env:JAVA_HOME) { Join-Path $env:JAVA_HOME 'bin\java.exe' } else { '' }
$javaVersion = if ($javaExe -and (Test-Path $javaExe)) { Invoke-Capture { & $javaExe -version } } else { '' }
$javaOk = $javaVersion -match ('version "' + $Expected.JavaMajor + '\.')
Add-Check 'JDK 17' $javaOk $(if ($javaExe) { "$javaExe; $($javaVersion -split "`n" | Select-Object -First 1)" } else { 'JAVA_HOME not set' })

$libclangDll = if ($env:LIBCLANG_PATH) { Join-Path $env:LIBCLANG_PATH 'libclang.dll' } else { '' }
Add-Check 'LLVM libclang' ([bool]$libclangDll -and (Test-Path $libclangDll)) $(if ($libclangDll) { $libclangDll } else { 'LIBCLANG_PATH not set' })

$vcpkgExe = if ($env:VCPKG_ROOT) { Join-Path $env:VCPKG_ROOT 'vcpkg.exe' } else { '' }
$vcpkgVersion = if ($vcpkgExe -and (Test-Path $vcpkgExe)) { Invoke-Capture { & $vcpkgExe version } } else { '' }
$vcpkgSourceOk = $false
if ($env:VCPKG_ROOT) {
    $vcpkgSourceOk = $env:VCPKG_ROOT.Contains($Expected.VcpkgCommit) -or (Test-Path (Join-Path $env:VCPKG_ROOT '.git'))
}
Add-Check 'vcpkg' ([bool]$vcpkgVersion -and [bool]$vcpkgSourceOk) $(if ($vcpkgExe) { "$env:VCPKG_ROOT; $($vcpkgVersion -split "`n" | Select-Object -First 1)" } else { 'VCPKG_ROOT not set' })

$sdk = if ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } else { $env:ANDROID_HOME }
$adb = if ($sdk) { Join-Path $sdk 'platform-tools\adb.exe' } else { '' }
$sdkManager = if ($sdk) { Join-Path $sdk 'cmdline-tools\latest\bin\sdkmanager.bat' } else { '' }
$adbVersion = if ($adb -and (Test-Path $adb)) { Invoke-Capture { & $adb version } } else { '' }
Add-Check 'Android SDK tools' ([bool]$sdk -and (Test-Path $adb) -and (Test-Path $sdkManager)) $(if ($sdk) { "$sdk; $($adbVersion -split "`n" | Select-Object -First 1)" } else { 'ANDROID_SDK_ROOT not set' })

$ndkRoot = if ($sdk) { Join-Path $sdk ('ndk\' + $Expected.NdkRevision) } else { '' }
$ndkProperties = if ($ndkRoot) { Join-Path $ndkRoot 'source.properties' } else { '' }
$ndkRevision = if ($ndkProperties -and (Test-Path $ndkProperties)) { (Select-String -LiteralPath $ndkProperties -Pattern '^Pkg\.Revision\s*=\s*(.+)$').Matches.Groups[1].Value.Trim() } else { '' }
Add-Check 'Android NDK r28c' ($ndkRevision -eq $Expected.NdkRevision) "$ndkRoot; revision=$ndkRevision"

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vsPath = if (Test-Path $vswhere) { Invoke-Capture { & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath } } else { '' }
Add-Check 'MSVC C++ build tools' ([bool]$vsPath -and (Test-Path $vsPath)) $vsPath

$cmake = Get-Command cmake -ErrorAction SilentlyContinue
$cmakeVersion = if ($cmake) { Invoke-Capture { & cmake --version } } else { '' }
Add-Check 'CMake' ([bool]$cmake) $(if ($cmake) { $cmakeVersion -split "`n" | Select-Object -First 1 } else { 'not found on PATH' })

$venvPython = Join-Path $RepoRoot '.venv\Scripts\python.exe'
$pythonVersion = if (Test-Path $venvPython) { Invoke-Capture { & $venvPython --version } } else { '' }
Add-Check 'Python 3.12 virtual environment' ($pythonVersion -match '^Python 3\.12\.') "$venvPython; $pythonVersion"

$bridgeFiles = @(
    'src\bridge_generated.rs',
    'src\bridge_generated.io.rs',
    'flutter\lib\generated_bridge.dart',
    'flutter\lib\generated_bridge.freezed.dart'
)
$missingBridge = @($bridgeFiles | Where-Object { -not (Test-Path (Join-Path $RepoRoot $_)) })
Add-Check 'Generated Flutter-Rust bridge' ($missingBridge.Count -eq 0) $(if ($missingBridge.Count -eq 0) { 'all four baseline files present' } else { 'missing: ' + ($missingBridge -join ', ') })

if (-not $SkipDependencies) {
    $windowsStatus = Join-Path $env:VCPKG_ROOT ('installed\' + $Expected.WindowsTriplet + '\vcpkg\status')
    $androidStatus = Join-Path $env:VCPKG_ROOT ('installed\arm64-android\vcpkg\status')
    Add-Check 'vcpkg Windows dependencies' (Test-Path $windowsStatus) $windowsStatus
    Add-Check 'vcpkg Android dependencies' (Test-Path $androidStatus) $androidStatus
}

$failed = @($script:Checks | Where-Object { -not $_.Passed })
Write-Host ''
Write-Host ("Environment checks: {0} passed, {1} failed, {2} total." -f ($script:Checks.Count - $failed.Count), $failed.Count, $script:Checks.Count)
if ($failed.Count -gt 0) {
    exit 1
}
