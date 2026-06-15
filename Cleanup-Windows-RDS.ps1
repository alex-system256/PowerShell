#Requires -RunAsAdministrator
Write-Host "======================================" -ForegroundColor Cyan
Write-Host " СИСТЕМНЕ ОЧИЩЕННЯ WINDOWS (RDS v3.0) " -ForegroundColor Cyan
Write-Host "======================================" -ForegroundColor Cyan

# ------------------------------------------------------------
# Функція очищення вмісту папки (з підтримкою спецсимволів)
# ------------------------------------------------------------
function Clear-Folder {
param (
    [string]$Path
)
if (Test-Path -LiteralPath $Path) {
    try {
        # Використовуємо -LiteralPath для обробки квадратних дужок та спецсимволів
        Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue |
            ForEach-Object {
                Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
            }
    }
    catch {
        Write-Warning "Не вдалося повністю очистити: $Path"
    }
}
}

# ------------------------------------------------------------
# Вільне місце ДО очищення
# ------------------------------------------------------------
$DriveBefore = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
$FreeBefore = $DriveBefore.FreeSpace

# ------------------------------------------------------------
# Профілі користувачів (Адміністратор тепер у виключеннях)
# ------------------------------------------------------------
$Profiles = Get-ChildItem "C:\Users" -Directory | Where-Object {
$_.Name -notin @(
    "Public",
    "Default",
    "Default User",
    "All Users",
    "defaultuser0",
    "WDAGUtilityAccount",
    "Administrator" # Виключено, щоб не зачепити сесію адміна сервера
)
}
foreach ($Profile in $Profiles) {

Write-Host ""
Write-Host "Обробка користувача: $($Profile.Name)" -ForegroundColor Yellow

# --------------------------------------------------------
# User Temp
# --------------------------------------------------------
Clear-Folder (Join-Path $Profile.FullName "AppData\Local\Temp")

# --------------------------------------------------------
# Google Chrome
# --------------------------------------------------------
$ChromeBase = Join-Path $Profile.FullName "AppData\Local\Google\Chrome\User Data"

if (Test-Path -LiteralPath $ChromeBase) {

    Get-ChildItem -LiteralPath $ChromeBase -Directory -ErrorAction SilentlyContinue |
    Where-Object {
        $_.Name -eq "Default" -or
        $_.Name -eq "System Profile" -or
        $_.Name -like "Profile *"
    } |
    ForEach-Object {
        Clear-Folder (Join-Path $_.FullName "Cache")
        Clear-Folder (Join-Path $_.FullName "Code Cache")
        Clear-Folder (Join-Path $_.FullName "GPUCache")
        Clear-Folder (Join-Path $_.FullName "Service Worker\CacheStorage")
    }
}

# --------------------------------------------------------
# Microsoft Edge
# --------------------------------------------------------
$EdgeBase = Join-Path $Profile.FullName "AppData\Local\Microsoft\Edge\User Data"

if (Test-Path -LiteralPath $EdgeBase) {

    Get-ChildItem -LiteralPath $EdgeBase -Directory -ErrorAction SilentlyContinue |
    Where-Object {
        $_.Name -eq "Default" -or
        $_.Name -eq "System Profile" -or
        $_.Name -like "Profile *"
    } |
    ForEach-Object {
        Clear-Folder (Join-Path $_.FullName "Cache")
        Clear-Folder (Join-Path $_.FullName "Code Cache")
        Clear-Folder (Join-Path $_.FullName "GPUCache")
        Clear-Folder (Join-Path $_.FullName "Service Worker\CacheStorage")
    }
}

# --------------------------------------------------------
# Brave
# --------------------------------------------------------
$BraveBase = Join-Path $Profile.FullName "AppData\Local\BraveSoftware\Brave-Browser\User Data"

if (Test-Path -LiteralPath $BraveBase) {

    Get-ChildItem -LiteralPath $BraveBase -Directory -ErrorAction SilentlyContinue |
    Where-Object {
        $_.Name -eq "Default" -or
        $_.Name -eq "System Profile" -or
        $_.Name -like "Profile *"
    } |
    ForEach-Object {
        Clear-Folder (Join-Path $_.FullName "Cache")
        Clear-Folder (Join-Path $_.FullName "Code Cache")
        Clear-Folder (Join-Path $_.FullName "GPUCache")
        Clear-Folder (Join-Path $_.FullName "Service Worker\CacheStorage")
    }
}

# --------------------------------------------------------
# Firefox
# --------------------------------------------------------
$FirefoxProfiles = Join-Path $Profile.FullName "AppData\Local\Mozilla\Firefox\Profiles"

if (Test-Path -LiteralPath $FirefoxProfiles) {

    Get-ChildItem -LiteralPath $FirefoxProfiles -Directory -ErrorAction SilentlyContinue |
    ForEach-Object {
        Clear-Folder (Join-Path $_.FullName "cache2")
        Clear-Folder (Join-Path $_.FullName "startupCache")
        Clear-Folder (Join-Path $_.FullName "thumbnails")
    }
}
}

# ------------------------------------------------------------
# Windows Temp
# ------------------------------------------------------------
Write-Host "`nОчищення Windows Temp..." -ForegroundColor Yellow
Clear-Folder "C:\Windows\Temp"

# ------------------------------------------------------------
# Windows Update Cache (З перевіркою існування каталогу)
# ------------------------------------------------------------
Write-Host "Очищення Windows Update Cache..." -ForegroundColor Yellow
try {
    Stop-Service wuauserv -Force -ErrorAction SilentlyContinue
    Stop-Service bits -Force -ErrorAction SilentlyContinue

    Start-Sleep -Seconds 3

    $UpdatePath = "C:\Windows\SoftwareDistribution\Download"
    if (Test-Path -LiteralPath $UpdatePath) {
        Clear-Folder $UpdatePath
    }

    Start-Service bits -ErrorAction SilentlyContinue
    Start-Service wuauserv -ErrorAction SilentlyContinue
}
catch {
    Write-Warning "Помилка при очищенні кешу оновлень"
}

# ------------------------------------------------------------
# Delivery Optimization Cache
# ------------------------------------------------------------
Write-Host "Очищення Delivery Optimization Cache..." -ForegroundColor Yellow
try {
    Stop-Service dosvc -Force -ErrorAction SilentlyContinue

    Start-Sleep -Seconds 3

    $DoPath = "C:\ProgramData\Microsoft\Windows\DeliveryOptimization"
    if (Test-Path -LiteralPath $DoPath) {
        Clear-Folder $DoPath
    }

    Start-Service dosvc -ErrorAction SilentlyContinue
}
catch {
    Write-Warning "Помилка при очищенні Delivery Optimization Cache"
    Start-Service dosvc -ErrorAction SilentlyContinue
}

# ------------------------------------------------------------
# Кошик
# ------------------------------------------------------------
Write-Host "Очищення Кошика..." -ForegroundColor Yellow
try {
    Clear-RecycleBin -Force -Confirm:$false -ErrorAction SilentlyContinue
}
catch {}

# ------------------------------------------------------------
# Підрахунок результату
# ------------------------------------------------------------
$DriveAfter = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
$FreeAfter = $DriveAfter.FreeSpace
$RecoveredGB = [math]::Round((($FreeAfter - $FreeBefore) / 1GB), 2)
$FreeBeforeGB = [math]::Round(($FreeBefore / 1GB), 2)
$FreeAfterGB = [math]::Round(($FreeAfter / 1GB), 2)

Write-Host ""
Write-Host "======================================" -ForegroundColor Green
Write-Host "Очищення завершено" -ForegroundColor Green
Write-Host "Було вільно : $FreeBeforeGB GB" -ForegroundColor Green
Write-Host "Стало вільно: $FreeAfterGB GB" -ForegroundColor Green
Write-Host "Звільнено : $RecoveredGB GB" -ForegroundColor Green
Write-Host "======================================" -ForegroundColor Green