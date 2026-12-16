$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$logsDirectory = Join-Path $repoRoot 'logs'
$logPath = Join-Path $logsDirectory "test_run_$timestamp.log"
$deviceLogPath = Join-Path $logsDirectory "logcat_$timestamp.txt"
$script:Results = @()

New-Item -ItemType Directory -Path $logsDirectory -Force | Out-Null
Push-Location $repoRoot

function Write-Log {
    param([Parameter(Mandatory = $true)][string]$Message)

    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Write-Host $line
    Add-Content -Path $logPath -Value $line -Encoding UTF8
}

function Add-Result {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][ValidateSet('Passed', 'Failed', 'Skipped')][string]$Status,
        [string]$Details = ''
    )

    $script:Results += [pscustomobject]@{
        Name    = $Name
        Status  = $Status
        Details = $Details
    }
    $message = "$Name`: $Status"
    if ($Details) {
        $message += " - $Details"
    }
    Write-Log $message
}

function Invoke-LoggedCommand {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Executable,
        [Parameter(Mandatory = $true)][string[]]$Arguments
    )

    Write-Log "Starting: $Name"
    Write-Log ('Command: {0} {1}' -f $Executable, ($Arguments -join ' '))
    & $Executable @Arguments 2>&1 | ForEach-Object {
        $line = "$_"
        Write-Host $line
        Add-Content -Path $logPath -Value $line -Encoding UTF8
    }
    $commandExitCode = $LASTEXITCODE
    if ($null -eq $commandExitCode) {
        $commandExitCode = 1
    }
    if ($commandExitCode -eq 0) {
        Add-Result -Name $Name -Status Passed
    }
    else {
        Add-Result -Name $Name -Status Failed -Details "exit code $commandExitCode"
    }
    return $commandExitCode
}

function Write-Summary {
    $passed = @($script:Results | Where-Object Status -eq 'Passed').Count
    $failed = @($script:Results | Where-Object Status -eq 'Failed').Count
    $skipped = @($script:Results | Where-Object Status -eq 'Skipped').Count

    Write-Log 'Run summary'
    Write-Log "Passed checks: $passed; failed checks: $failed; skipped checks: $skipped"
    foreach ($result in $script:Results) {
        $details = if ($result.Details) { " - $($result.Details)" } else { '' }
        Write-Log ("{0}: {1}{2}" -f $result.Status, $result.Name, $details)
    }
    Write-Log "Main log: $logPath"
    if (Test-Path $deviceLogPath) {
        Write-Log "Device log: $deviceLogPath"
    }
}

try {
    Write-Log "Quiz Arena automated test run ($timestamp)"

    $adbCommand = Get-Command adb -ErrorAction SilentlyContinue
    if ($null -eq $adbCommand) {
        Add-Result -Name 'ADB availability' -Status Failed -Details 'adb was not found on PATH; install Android SDK platform-tools.'
        Write-Summary
        exit 1
    }

    $flutterCommand = Get-Command flutter -ErrorAction SilentlyContinue
    if ($null -eq $flutterCommand) {
        Add-Result -Name 'Flutter availability' -Status Failed -Details 'flutter was not found on PATH.'
        Write-Summary
        exit 1
    }

    Write-Log 'Checking connected Android devices with adb devices'
    $deviceOutput = & $adbCommand.Source devices 2>&1
    $deviceOutput | ForEach-Object {
        $line = "$_"
        Write-Host $line
        Add-Content -Path $logPath -Value $line -Encoding UTF8
    }
    $devices = @(
        $deviceOutput |
            ForEach-Object { "$_" } |
            Where-Object { $_ -match '^\s*(\S+)\s+device\s*$' } |
            ForEach-Object { [regex]::Match($_, '^\s*(\S+)\s+device\s*$').Groups[1].Value }
    )

    if ($devices.Count -eq 0) {
        Add-Result -Name 'Connected Android device' -Status Failed -Details 'No authorized device or emulator was found. Start one and accept USB debugging if prompted.'
        Write-Summary
        exit 1
    }
    if ($devices.Count -gt 1) {
        Add-Result -Name 'Connected Android device' -Status Failed -Details "Found multiple devices ($($devices -join ', ')); connect exactly one device."
        Write-Summary
        exit 1
    }

    $deviceId = $devices[0]
    Add-Result -Name 'Connected Android device' -Status Passed -Details $deviceId

    $pubGetExitCode = Invoke-LoggedCommand -Name 'Flutter dependencies' -Executable $flutterCommand.Source -Arguments @('pub', 'get')
    $buildExitCode = Invoke-LoggedCommand -Name 'Android debug APK build' -Executable $flutterCommand.Source -Arguments @('build', 'apk', '--debug', '--dart-define=ENV=dev')

    $apkPath = Join-Path $repoRoot 'build\app\outputs\flutter-apk\app-debug.apk'
    if ($buildExitCode -eq 0 -and (Test-Path $apkPath)) {
        $installExitCode = Invoke-LoggedCommand -Name 'Install debug APK' -Executable $adbCommand.Source -Arguments @('-s', $deviceId, 'install', '-r', $apkPath)
    }
    elseif ($buildExitCode -eq 0) {
        Add-Result -Name 'APK artifact' -Status Failed -Details "Build reported success but did not create $apkPath."
        $installExitCode = 1
        Add-Result -Name 'Install debug APK' -Status Skipped -Details 'The expected APK was not created.'
    }
    else {
        $installExitCode = 1
        Add-Result -Name 'Install debug APK' -Status Skipped -Details 'APK build failed.'
    }

    if ($pubGetExitCode -eq 0) {
        Invoke-LoggedCommand -Name 'Unit and widget tests' -Executable $flutterCommand.Source -Arguments @('test', '--reporter', 'expanded') | Out-Null
    }
    else {
        Add-Result -Name 'Unit and widget tests' -Status Skipped -Details 'Dependency resolution failed.'
    }

    $integrationDirectory = Join-Path $repoRoot 'integration_test'
    $integrationTests = @()
    if (Test-Path $integrationDirectory) {
        $integrationTests = @(Get-ChildItem -Path $integrationDirectory -Filter '*_test.dart' -File -ErrorAction SilentlyContinue)
    }
    if ($integrationTests.Count -eq 0) {
        Add-Result -Name 'Integration tests' -Status Skipped -Details 'No integration_test/*_test.dart files are currently present.'
    }
    elseif ($installExitCode -eq 0) {
        Invoke-LoggedCommand -Name 'Integration tests' -Executable $flutterCommand.Source -Arguments @('test', 'integration_test', '-d', $deviceId) | Out-Null
    }
    else {
        Add-Result -Name 'Integration tests' -Status Skipped -Details 'APK installation failed.'
    }

    Write-Log "Saving device logcat to $deviceLogPath"
    & $adbCommand.Source -s $deviceId logcat -d 2>&1 |
        Out-File -FilePath $deviceLogPath -Encoding UTF8
    $logcatExitCode = $LASTEXITCODE
    if ($logcatExitCode -eq 0) {
        Add-Result -Name 'Capture device logcat' -Status Passed
    }
    else {
        Add-Result -Name 'Capture device logcat' -Status Failed -Details "exit code $logcatExitCode"
    }

    Write-Summary
    if (@($script:Results | Where-Object Status -eq 'Failed').Count -gt 0) {
        exit 1
    }
    exit 0
}
finally {
    Pop-Location
}
