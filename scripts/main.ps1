# win-script — поиск и удаление .exe российских приложений (Yandex, VK, Amigo, Kaspersky и др.)

$ErrorActionPreference = 'Stop'
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ConfigPath = Join-Path $ScriptDir 'data\russian-software.ps1'
$LogPath = Join-Path $env:TEMP 'win-script-remove.log'

function Write-Log {
    param([string]$Message)
    $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Message"
    Add-Content -Path $LogPath -Value $line -Encoding UTF8
}

function Test-MatchPatterns {
    param(
        [string]$Value,
        [string[]]$Patterns
    )
    if (-not $Value) { return $false }
    foreach ($p in $Patterns) {
        if ($Value -like $p) { return $true }
    }
    return $false
}

function Test-PublisherMatch {
    param([string]$Publisher, [string[]]$Publishers)
    if (-not $Publisher) { return $false }
    foreach ($pub in $Publishers) {
        if ($Publisher -like "*$pub*") { return $true }
    }
    return $false
}

function Test-RussianAppPath {
    param([string]$Path, $Config)
    if (-not $Path) { return $false }
    foreach ($seg in $Config.PathSegments) {
        if ($Path -like "*$seg*") { return $true }
    }
    return $false
}

function Get-RegistryAppInfo {
    param($Config)

    $keys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )

    $byLocation = @{}
    foreach ($key in $keys) {
        $items = Get-ItemProperty $key -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName }

        foreach ($item in $items) {
            $match = Test-PublisherMatch $item.Publisher $Config.Publishers
            if (-not $match) {
                $match = Test-MatchPatterns $item.DisplayName $Config.DisplayNames
            }
            if (-not $match) { continue }
            if (-not $item.InstallLocation) { continue }

            $loc = $item.InstallLocation.TrimEnd('\')
            if (-not $byLocation.ContainsKey($loc)) {
                $byLocation[$loc] = [PSCustomObject]@{
                    AppName          = $item.DisplayName
                    Publisher        = $item.Publisher
                    InstallLocation  = $loc
                    UninstallString  = $item.UninstallString
                    QuietUninstall   = $item.QuietUninstallString
                }
            }
        }
    }

    return $byLocation
}

function Get-VendorSearchDirs {
    param($Config)

    $roots = @(
        ${env:ProgramFiles}
        ${env:ProgramFiles(x86)}
        $env:LOCALAPPDATA
        $env:APPDATA
    ) | Where-Object { $_ -and (Test-Path $_) }

    $dirs = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)

    foreach ($root in $roots) {
        foreach ($folder in $Config.VendorFolders) {
            $direct = Join-Path $root $folder
            if (Test-Path $direct) { [void]$dirs.Add($direct) }

            try {
                Get-ChildItem -Path $root -Directory -Filter $folder -Depth 2 -ErrorAction SilentlyContinue |
                    ForEach-Object { [void]$dirs.Add($_.FullName) }
            }
            catch { }
        }
    }

    return $dirs
}

function Get-RussianExecutables {
    param($Config)

    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $results = [System.Collections.Generic.List[object]]::new()
    $registryApps = Get-RegistryAppInfo $Config

    $searchDirs = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($dir in (Get-VendorSearchDirs $Config)) { [void]$searchDirs.Add($dir) }
    foreach ($loc in $registryApps.Keys) {
        if (Test-Path $loc) { [void]$searchDirs.Add($loc) }
    }

    foreach ($dir in $searchDirs) {
        try {
            $exes = Get-ChildItem -Path $dir -Filter '*.exe' -Recurse -File -ErrorAction SilentlyContinue -Depth 6
        }
        catch {
            continue
        }

        foreach ($exe in $exes) {
            if (-not (Test-RussianAppPath $exe.FullName $Config)) { continue }
            if (-not $seen.Add($exe.FullName)) { continue }

            $appInfo = $null
            foreach ($loc in $registryApps.Keys) {
                if ($exe.FullName -like "$loc*") {
                    $appInfo = $registryApps[$loc]
                    break
                }
            }

            $results.Add([PSCustomObject]@{
                Type            = 'Executable'
                Name            = $exe.Name
                AppName         = if ($appInfo) { $appInfo.AppName } else { '' }
                Publisher       = if ($appInfo) { $appInfo.Publisher } else { '' }
                Path            = $exe.FullName
                UninstallString = if ($appInfo) { $appInfo.UninstallString } else { $null }
                QuietUninstall  = if ($appInfo) { $appInfo.QuietUninstall } else { $null }
                Source          = if ($appInfo) { 'Registry+File' } else { 'FileScan' }
            })
        }
    }

    return $results | Sort-Object AppName, Path
}

function Invoke-UninstallCommand {
    param([string]$Command)

    if (-not $Command) { return $false }

    Write-Log "Uninstall: $Command"

    if ($Command -match '^\s*MsiExec\.exe\s+(?<args>.+)$' -or $Command -match '^\s*msiexec\.exe\s+(?<args>.+)$') {
        $args = $matches['args'].Trim()
        Start-Process -FilePath 'msiexec.exe' -ArgumentList $args -Wait -Verb RunAs -ErrorAction Stop
        return $true
    }

    if ($Command -match '^\s*"(?<path>[^"]+)"\s*(?<args>.*)$') {
        $exe = $matches['path']
        $args = $matches['args'].Trim()
        if ($args) {
            Start-Process -FilePath $exe -ArgumentList $args -Wait -Verb RunAs -ErrorAction Stop
        }
        else {
            Start-Process -FilePath $exe -Wait -Verb RunAs -ErrorAction Stop
        }
        return $true
    }

    if ($Command -match '^\s*(?<path>\S+)\s*(?<args>.*)$') {
        $exe = $matches['path']
        $args = $matches['args'].Trim()
        if ($args) {
            Start-Process -FilePath $exe -ArgumentList $args -Wait -Verb RunAs -ErrorAction Stop
        }
        else {
            Start-Process -FilePath $exe -Wait -Verb RunAs -ErrorAction Stop
        }
        return $true
    }

    return $false
}

function Remove-ExecutableItem {
    param($Item)

    if ($Item.UninstallString -or $Item.QuietUninstall) {
        $useUninstaller = Read-Host "  Для $($Item.AppName) есть деинсталлятор. Запустить его? (y=деинсталлятор / n=удалить только .exe)"
        if ($useUninstaller -match '^[yYдД]') {
            $cmd = if ($Item.QuietUninstall) { $Item.QuietUninstall } else { $Item.UninstallString }
            try {
                Invoke-UninstallCommand $cmd | Out-Null
                Write-Host "  Деинсталляция запущена: $($Item.AppName)" -ForegroundColor Green
                return $true
            }
            catch {
                Write-Host "  Ошибка деинсталляции: $($_.Exception.Message)" -ForegroundColor Red
                Write-Log "Uninstall error: $($_.Exception.Message)"
                return $false
            }
        }
    }

    $confirm = Read-Host "  Удалить файл? [$($Item.Path)] (y/n)"
    if ($confirm -notmatch '^[yYдД]') { return $false }

    try {
        Remove-Item -Path $Item.Path -Force -ErrorAction Stop
        Write-Host "  Файл удалён: $($Item.Path)" -ForegroundColor Green
        Write-Log "Exe removed: $($Item.Path)"
        return $true
    }
    catch {
        Write-Host "  Ошибка удаления (нужны права админа?): $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

# --- main ---

if (-not (Test-Path $ConfigPath)) {
    Write-Host "Конфиг не найден: $ConfigPath" -ForegroundColor Red
    exit 1
}

$Config = . $ConfigPath

Write-Host ''
Write-Host 'win-script: поиск .exe российских приложений (Yandex, VK, Amigo, Kaspersky)...' -ForegroundColor Cyan
Write-Host "Лог: $LogPath"
Write-Host ''

Write-Log '--- Scan started ---'

$all = @(Get-RussianExecutables $Config)

if ($all.Count -eq 0) {
    Write-Host 'Ничего не найдено.' -ForegroundColor Green
    Write-Log 'Nothing found'
    exit 0
}

Write-Host "Найдено .exe: $($all.Count)" -ForegroundColor Yellow
Write-Host ''

for ($i = 0; $i -lt $all.Count; $i++) {
    $item = $all[$i]
    $app = if ($item.AppName) { " — $($item.AppName)" } else { '' }
    $pub = if ($item.Publisher) { " ($($item.Publisher))" } else { '' }

    Write-Host (" [{0,2}] {1}{2}{3}" -f ($i + 1), $item.Name, $app, $pub)
    Write-Host ("      {0}" -f $item.Path) -ForegroundColor DarkGray
    if ($item.UninstallString) {
        Write-Host '      [есть деинсталлятор программы]' -ForegroundColor DarkGreen
    }
}

Write-Host ''
Write-Host 'Введите номера для удаления через запятую (например: 1,3,5)' -ForegroundColor Cyan
Write-Host '  all — всё найденное, q — выход'
Write-Host ''

$input = Read-Host 'Выбор'
if ($input -match '^[qQйЙ]$') {
    Write-Host 'Отменено.'
    exit 0
}

$indices = @()
if ($input -match '^all$') {
    $indices = 0..($all.Count - 1)
}
else {
    foreach ($part in ($input -split '[,\s]+')) {
        $n = 0
        if ([int]::TryParse($part.Trim(), [ref]$n) -and $n -ge 1 -and $n -le $all.Count) {
            $indices += $n - 1
        }
    }
    $indices = $indices | Select-Object -Unique
}

if ($indices.Count -eq 0) {
    Write-Host 'Ничего не выбрано.' -ForegroundColor Yellow
    exit 0
}

Write-Host ''
$confirm = Read-Host "Удалить выбранное ($($indices.Count) шт.)? (y/n)"
if ($confirm -notmatch '^[yYдД]') {
    Write-Host 'Отменено.'
    exit 0
}

Write-Host ''
foreach ($idx in $indices) {
    $item = $all[$idx]
    Write-Host "[$($idx + 1)] $($item.Path)..." -ForegroundColor Cyan
    Remove-ExecutableItem $item | Out-Null
}

Write-Host ''
Write-Host 'Готово.' -ForegroundColor Cyan
Write-Log '--- Scan finished ---'
