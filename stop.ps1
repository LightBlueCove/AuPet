# ==========================================================
#  萌宠智伴 (AuPet) 停止脚本
#  用法：双击「停止项目.bat」（推荐，会自动请求管理员权限）
#        或 powershell -ExecutionPolicy Bypass -File stop.ps1
#  参数：-Elevated  提权后由脚本自身传入，勿手动使用
#        -NoPause   结束时不停顿等待回车（供自动化调用）
# ==========================================================
param(
    [switch]$Elevated,
    [switch]$NoPause
)

$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$root = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$backendPort  = 8000
$frontendPort = 3000

function Write-Head { param([string]$t) Write-Host $t -ForegroundColor Cyan }
function Write-Step { param([string]$t) Write-Host $t -ForegroundColor Green }
function Write-Good { param([string]$t) Write-Host $t -ForegroundColor Green }
function Write-Warn { param([string]$t) Write-Host $t -ForegroundColor Yellow }
function Write-Bad  { param([string]$t) Write-Host $t -ForegroundColor Red }

function Pause-Script {
    if (-not $NoPause) { Read-Host "  按回车键关闭窗口" | Out-Null }
}

function Stop-ResidualProcess {
    param([string]$Name, [string]$Keyword)
    $killed = 0
    Get-CimInstance Win32_Process -Filter "Name='$Name'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -and $_.CommandLine -like "*$Keyword*" } |
        ForEach-Object {
            Write-Host "      结束 $($_.Name) (PID $($_.ProcessId))" -ForegroundColor DarkGray
            & taskkill /PID $_.ProcessId /T /F 2>&1 | Out-Null
            $killed++
        }
    return $killed
}

function Stop-PortOwner {
    param([int]$Port)
    $conns = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
    if (-not $conns) { return $false }
    foreach ($c in $conns) {
        $procId = $c.OwningProcess
        $p = Get-Process -Id $procId -ErrorAction SilentlyContinue
        if ($p) {
            Write-Host "      结束端口 $Port 占用者 $($p.ProcessName) (PID $procId)" -ForegroundColor DarkGray
            & taskkill /PID $procId /T /F 2>&1 | Out-Null
        }
    }
    return $true
}

Write-Head "============================================"
Write-Head "       萌宠智伴 (AuPet) 停止器"
Write-Head "============================================"
Write-Host ""

# ---------- [0/3] 管理员权限（停止 MySQL 需要） ----------
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    if ($Elevated) {
        Write-Warn "[0/3] 未获得管理员权限，MySQL 服务将无法停止。"
    } else {
        Write-Warn "[0/3] 停止 MySQL 服务需要管理员权限，正在请求提权..."
        try {
            $argLine = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Elevated"
            Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argLine -ErrorAction Stop
            Write-Host "      已在新的管理员窗口中继续执行，本窗口关闭。" -ForegroundColor DarkGray
        } catch {
            Write-Bad "      [错误] 提权被取消或失败：$($_.Exception.Message)"
            Write-Warn "      请右键「停止项目.bat」→ 以管理员身份运行。"
            Pause-Script
        }
        exit
    }
} else {
    Write-Good "[0/3] 已获得管理员权限。"
}

# ---------- [1/3] 前端 ----------
Write-Host ""
Write-Step "[1/3] 停止前端 (Vite :$frontendPort) ..."
$n = Stop-ResidualProcess -Name 'node.exe' -Keyword '萌宠智伴-前端代码'
$hit = Stop-PortOwner -Port $frontendPort
if ($n -gt 0 -or $hit) {
    Write-Good "      前端已停止。"
} else {
    Write-Host "      前端未在运行。" -ForegroundColor DarkGray
}

# ---------- [2/3] 后端 ----------
Write-Host ""
Write-Step "[2/3] 停止后端 (Flask :$backendPort) ..."
$n = Stop-ResidualProcess -Name 'python.exe' -Keyword 'app.py'
$hit = Stop-PortOwner -Port $backendPort
if ($n -gt 0 -or $hit) {
    Write-Good "      后端已停止。"
} else {
    Write-Host "      后端未在运行。" -ForegroundColor DarkGray
}

# ---------- [3/3] MySQL ----------
Write-Host ""
Write-Step "[3/3] 停止 MySQL ..."
$mysqlService = 'QnSQL80'
$svc = Get-Service -Name $mysqlService -ErrorAction SilentlyContinue
if (-not $svc) {
    $svc = Get-Service -ErrorAction SilentlyContinue |
           Where-Object { $_.Name -like '*mysql*' -or $_.DisplayName -like '*MySQL*' } |
           Select-Object -First 1
    if ($svc) { $mysqlService = $svc.Name }
}

$mysqlStopped = $true
if (-not $svc) {
    Write-Bad "      未找到任何 MySQL 服务，已跳过。"
    $mysqlStopped = $false
} elseif ($svc.Status -ne 'Running') {
    Write-Host "      MySQL 未在运行。" -ForegroundColor DarkGray
} else {
    try {
        Stop-Service -Name $mysqlService -ErrorAction Stop
        $deadline = (Get-Date).AddSeconds(30)
        while ((Get-Date) -lt $deadline) {
            $svc.Refresh()
            if ($svc.Status -eq 'Stopped') { break }
            Start-Sleep -Milliseconds 500
        }
        if ($svc.Status -eq 'Stopped') {
            Write-Good "      MySQL ($mysqlService) 已停止。"
        } else {
            Write-Warn "      MySQL ($mysqlService) 仍在停止中，请稍后确认。"
            $mysqlStopped = $false
        }
    } catch {
        Write-Bad "      停止 MySQL 失败：$($_.Exception.Message)"
        Write-Warn "      请以管理员身份运行，或手动：services.msc → $mysqlService → 停止"
        $mysqlStopped = $false
    }
}

# ---------- 收尾确认 ----------
Write-Host ""
$left = @()
foreach ($port in @($frontendPort, $backendPort)) {
    if (Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue) {
        $left += $port
    }
}
if ($left.Count -eq 0) {
    Write-Good "  端口 $frontendPort / $backendPort 已释放。"
} else {
    Write-Warn "  端口 $($left -join ', ') 仍被占用，可重复执行本脚本或检查进程。"
}

Write-Host ""
Write-Head "============================================"
if ($mysqlStopped) {
    Write-Head "  所有服务已停止。"
} else {
    Write-Warn "  前后端已停止，但 MySQL 仍在运行。"
}
Write-Head "============================================"
Pause-Script
