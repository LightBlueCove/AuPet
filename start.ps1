# ==========================================================
#  萌宠智伴 (AuPet) 一键启动脚本
#  用法：双击「启动项目.bat」（推荐，会自动请求管理员权限）
#        或 powershell -ExecutionPolicy Bypass -File start.ps1
#  参数：-Elevated  提权后由脚本自身传入，勿手动使用
#        -NoPause   结束时不停顿等待回车（供自动化调用）
# ==========================================================
param(
    [switch]$Elevated,
    [switch]$NoPause
)

$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

$root = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$backendDir     = Join-Path $root 'backend'
$frontendDir    = Join-Path $root '2026081247-萌宠智伴-前端代码\frontend'
$logDir         = Join-Path $root 'logs'
$backendLog     = Join-Path $logDir 'backend.log'
$frontendLog    = Join-Path $logDir 'frontend.log'
$configLocal    = Join-Path $backendDir 'config_local.py'
$configExample  = Join-Path $backendDir 'config_local.example.py'
$backendPort    = 8000
$frontendPort   = 3000

function Write-Head { param([string]$t) Write-Host $t -ForegroundColor Cyan }
function Write-Step { param([string]$t) Write-Host $t -ForegroundColor Green }
function Write-Good { param([string]$t) Write-Host $t -ForegroundColor Green }
function Write-Warn { param([string]$t) Write-Host $t -ForegroundColor Yellow }
function Write-Bad  { param([string]$t) Write-Host $t -ForegroundColor Red }

function Pause-Script {
    if (-not $NoPause) { Read-Host "  按回车键关闭窗口" | Out-Null }
}

function Wait-Port {
    param([int]$Port, [int]$TimeoutSec = 60)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        if (Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue) { return $true }
        Start-Sleep -Milliseconds 600
    }
    return $false
}

function Clear-Port {
    param([int]$Port)
    for ($i = 0; $i -lt 3; $i++) {
        $conns = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
        if (-not $conns) { return }
        foreach ($c in $conns) {
            $procId = $c.OwningProcess
            $p = Get-Process -Id $procId -ErrorAction SilentlyContinue
            if ($p) {
                Write-Warn "      端口 $Port 被 $($p.ProcessName) (PID $procId) 占用，正在结束..."
                & taskkill /PID $procId /T /F 2>&1 | Out-Null
            }
        }
        Start-Sleep -Milliseconds 800
    }
}

function Stop-ResidualProcess {
    param([string]$Name, [string]$Keyword)
    Get-CimInstance Win32_Process -Filter "Name='$Name'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -and $_.CommandLine -like "*$Keyword*" } |
        ForEach-Object {
            Write-Warn "      结束残留进程 $($_.Name) (PID $($_.ProcessId))"
            & taskkill /PID $_.ProcessId /T /F 2>&1 | Out-Null
        }
}

Write-Head "============================================"
Write-Head "       萌宠智伴 (AuPet) 启动器"
Write-Head "============================================"
Write-Host ""

# ---------- [0/5] 管理员权限 ----------
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    if ($Elevated) {
        Write-Warn "[0/5] 未获得管理员权限，MySQL 服务可能无法启动。"
    } else {
        Write-Warn "[0/5] 启动 MySQL 服务需要管理员权限，正在请求提权..."
        try {
            $argLine = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Elevated"
            Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argLine -ErrorAction Stop
            Write-Host "      已在新的管理员窗口中继续执行，本窗口关闭。" -ForegroundColor DarkGray
        } catch {
            Write-Bad "      [错误] 提权被取消或失败：$($_.Exception.Message)"
            Write-Warn "      请右键「启动项目.bat」→ 以管理员身份运行。"
            Pause-Script
        }
        exit
    }
} else {
    Write-Good "[0/5] 已获得管理员权限。"
}

# ---------- [1/5] MySQL ----------
Write-Host ""
Write-Step "[1/5] 检查 MySQL 服务..."
$mysqlService = 'QnSQL80'
$svc = Get-Service -Name $mysqlService -ErrorAction SilentlyContinue
if (-not $svc) {
    $svc = Get-Service -ErrorAction SilentlyContinue |
           Where-Object { $_.Name -like '*mysql*' -or $_.DisplayName -like '*MySQL*' } |
           Select-Object -First 1
    if ($svc) {
        $mysqlService = $svc.Name
        Write-Warn "      未找到 QnSQL80，改用自动检测到的服务：$mysqlService"
    }
}

if (-not $svc) {
    Write-Bad "      [错误] 未找到任何 MySQL 服务，请先安装 MySQL 8.0。"
} elseif ($svc.Status -eq 'Running') {
    Write-Good "      MySQL ($mysqlService) 已在运行。"
} else {
    try {
        Start-Service -Name $mysqlService -ErrorAction Stop
        $deadline = (Get-Date).AddSeconds(30)
        while ((Get-Date) -lt $deadline) {
            $svc.Refresh()
            if ($svc.Status -eq 'Running') { break }
            Start-Sleep -Milliseconds 500
        }
        if ($svc.Status -eq 'Running') {
            Write-Good "      MySQL ($mysqlService) 已启动。"
        } else {
            Write-Bad "      [错误] MySQL 启动超时（已等待 30 秒）。"
        }
    } catch {
        Write-Bad "      [错误] MySQL 启动失败：$($_.Exception.Message)"
        Write-Warn "      请以管理员身份运行，或手动：services.msc → $mysqlService → 启动"
    }
}

# ---------- [2/5] 运行环境与依赖 ----------
Write-Host ""
Write-Step "[2/5] 检查运行环境与依赖..."

if (-not (Test-Path $configLocal)) {
    if (Test-Path $configExample) {
        Copy-Item $configExample $configLocal -Force
        Write-Warn "      未找到 config_local.py，已从 config_local.example.py 生成。"
    }
    Write-Bad  "      [注意] 请编辑 backend\config_local.py，填写 DB_PASSWORD 与 DEEPSEEK_API_KEY，"
    Write-Bad  "             否则登录等接口会返回 500（后端进程本身仍会正常启动）。"
} else {
    Write-Good "      config_local.py 已存在。"
}

$missingTools = @()
foreach ($t in @('node', 'npm', 'python')) {
    if (-not (Get-Command $t -ErrorAction SilentlyContinue)) { $missingTools += $t }
}
if ($missingTools.Count -gt 0) {
    Write-Bad "      [错误] 未找到命令：$($missingTools -join ', ')，请先安装并加入 PATH。"
    Pause-Script
    exit 1
}
Write-Good "      node / npm / python 均可用。"

if (-not (Test-Path (Join-Path $frontendDir 'node_modules'))) {
    Write-Warn "      未检测到 node_modules，正在执行 npm install（首次较慢，请稍候）..."
    Push-Location $frontendDir
    & npm install
    Pop-Location
    if (-not (Test-Path (Join-Path $frontendDir 'node_modules'))) {
        Write-Bad "      [错误] npm install 失败，请手动在 $frontendDir 下执行 npm install。"
        Pause-Script
        exit 1
    }
}
Write-Good "      前端依赖已就绪。"

$pyModules = @('flask', 'flask_cors', 'pymysql', 'requests')
$pyCheck = 'import importlib.util as u,sys;sys.exit(0 if all(u.find_spec(m) for m in sys.argv[1:]) else 1)'
& python -c $pyCheck @pyModules 2>$null
if ($LASTEXITCODE -ne 0) {
    Write-Warn "      后端依赖不完整，正在执行 pip install -r requirements.txt ..."
    Push-Location $backendDir
    & python -m pip install -r requirements.txt
    Pop-Location
    & python -c $pyCheck @pyModules 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Bad "      [错误] 依赖安装后仍缺失，请手动在 backend 目录执行 pip install -r requirements.txt。"
        Pause-Script
        exit 1
    }
}
Write-Good "      后端依赖已就绪。"

# ---------- [3/5] 清理残留进程 ----------
Write-Host ""
Write-Step "[3/5] 清理上次残留进程..."
Stop-ResidualProcess -Name 'python.exe' -Keyword 'app.py'
Stop-ResidualProcess -Name 'node.exe'   -Keyword '萌宠智伴-前端代码'
Clear-Port -Port $backendPort
Clear-Port -Port $frontendPort
Write-Good "      端口 $backendPort / $frontendPort 已确认空闲。"

# ---------- [4/5] 启动前后端 ----------
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }

Write-Host ""
Write-Step "[4/5] 启动后端 (Flask :$backendPort) ..."
$env:PYTHONUTF8 = '1'
$env:PYTHONIOENCODING = 'utf-8'
try {
    Start-Process -FilePath 'cmd.exe' -WorkingDirectory $backendDir -WindowStyle Hidden `
        -ArgumentList "/c", "python app.py > `"$backendLog`" 2>&1" -ErrorAction Stop
    Write-Host "      已后台启动，日志 → logs\backend.log" -ForegroundColor DarkGray
} catch {
    Write-Bad "      [错误] 后端启动失败：$($_.Exception.Message)"
}

Write-Host ""
Write-Step "[4/5] 启动前端 (Vite :$frontendPort) ..."
try {
    Start-Process -FilePath 'cmd.exe' -WorkingDirectory $frontendDir -WindowStyle Hidden `
        -ArgumentList "/c", "npm run dev > `"$frontendLog`" 2>&1" -ErrorAction Stop
    Write-Host "      已后台启动，日志 → logs\frontend.log" -ForegroundColor DarkGray
} catch {
    Write-Bad "      [错误] 前端启动失败：$($_.Exception.Message)"
}

# ---------- [5/5] 健康检查 ----------
Write-Host ""
Write-Step "[5/5] 等待服务就绪并做健康检查..."
$backendReady  = Wait-Port -Port $backendPort  -TimeoutSec 60
$frontendReady = Wait-Port -Port $frontendPort -TimeoutSec 120

$apiOk = $false
$proxyOk = $false
if ($backendReady) {
    try {
        $loginBody = '{"username":"admin","password":"admin"}'
        $r = Invoke-RestMethod -Uri "http://localhost:$backendPort/api/auth/login" -Method Post `
                -ContentType 'application/json; charset=utf-8' -Body $loginBody -TimeoutSec 15
        if ($r.token) { $apiOk = $true }
    } catch { $apiOk = $false }
}
if ($frontendReady) {
    try {
        $p = Invoke-RestMethod -Uri "http://localhost:$frontendPort/api/auth/login" -Method Post `
                -ContentType 'application/json; charset=utf-8' -Body $loginBody -TimeoutSec 15
        if ($p.token) { $proxyOk = $true }
    } catch { $proxyOk = $false }
}

Write-Host ""
Write-Head "============================================"
if ($backendReady)  { Write-Good "  后端   : OK      http://localhost:$backendPort" }
else                { Write-Bad  "  后端   : FAILED  请查看 logs\backend.log" }
if ($frontendReady) { Write-Good "  前端   : OK      http://localhost:$frontendPort" }
else                { Write-Bad  "  前端   : FAILED  请查看 logs\frontend.log" }
if ($apiOk)         { Write-Good "  接口   : OK      登录自检通过（数据库连接正常）" }
else                { Write-Warn "  接口   : WARN    登录自检未通过，多为 config_local.py 的数据库配置问题" }
if ($proxyOk)       { Write-Good "  前端代理: OK      /api 转发正常" }
else                { Write-Warn "  前端代理: WARN    未能通过前端端口访问 /api" }

Write-Head "============================================"
Write-Host ""
Write-Host "  浏览器打开 : http://localhost:$frontendPort" -ForegroundColor Cyan
if (-not ($apiOk -and $proxyOk)) {
    Write-Host "  排查提示   : 查看 logs\backend.log 与 backend\config_local.py" -ForegroundColor Yellow
}
Write-Host "  测试账号   : 学生 20250101/123456 | 教师 T001/123456 | 管理员 admin/123456" -ForegroundColor Cyan
Write-Host ""
Write-Host "  停止服务请运行「停止项目.bat」" -ForegroundColor Cyan
Write-Head "============================================"
Pause-Script
