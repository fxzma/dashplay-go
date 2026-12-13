@echo off
chcp 65001 >nul 2>&1
setlocal DisableDelayedExpansion
set "DP_BAT_PATH=%~f0"
set "DP_ARG1=%~1"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$e=[Text.UTF8Encoding]::new($false); try{[Console]::InputEncoding=$e;[Console]::OutputEncoding=$e}catch{}; $OutputEncoding=$e; $s=[IO.File]::ReadAllText($env:DP_BAT_PATH,$e); $m='#__DASHPLAY_'+'PS_START__'; $i=$s.IndexOf($m); if($i -lt 0){exit 1}; & ([ScriptBlock]::Create($s.Substring($i)))"
exit /b %ERRORLEVEL%
#__DASHPLAY_PS_START__
$ErrorActionPreference = 'Stop'
try { $Host.UI.RawUI.WindowTitle = 'DashPlay Go - 中兴 F50 Windows 一键安装与卸载工具' } catch {}

function Wait-Exit([int]$code = 0) {
    Write-Host ''
    try {
        if ([Console]::IsInputRedirected) {
            [Console]::Write('请按回车键继续...')
            $null = [Console]::In.ReadLine()
        } else {
            [Console]::Write('按任意键关闭窗口...')
            $null = [Console]::ReadKey($true)
            Write-Host ''
        }
    } catch {}
    exit $code
}

function Read-Prompt([string]$prompt) {
    [Console]::Write($prompt)
    $ln = [Console]::In.ReadLine()
    if ($null -eq $ln) { exit 1 }
    return $ln
}

function Read-Password([string]$prompt) {
    [Console]::Write($prompt)
    if ([Console]::IsInputRedirected) {
        $ln = [Console]::In.ReadLine()
        if ($null -eq $ln) { exit 1 }
        [Console]::WriteLine()
        return $ln
    }
    $sb = New-Object System.Text.StringBuilder
    while ($true) {
        $k = [Console]::ReadKey($true)
        if ($k.Key -eq [ConsoleKey]::Enter) {
            [Console]::WriteLine()
            break
        } elseif ($k.Key -eq [ConsoleKey]::Backspace) {
            if ($sb.Length -gt 0) {
                $sb.Length--
                [Console]::Write([char]8 + ' ' + [char]8)
            }
        } elseif ($k.KeyChar -ne [char]0) {
            [void]$sb.Append($k.KeyChar)
            [Console]::Write('*')
        }
    }
    return $sb.ToString()
}

function Test-SshBanner([string]$targetHost) {
    $c = New-Object System.Net.Sockets.TcpClient
    try {
        $ar = $c.BeginConnect($targetHost, 22, $null, $null)
        if (-not ($ar.AsyncWaitHandle.WaitOne(2500, $false) -and $c.Connected)) { return $false }
        $s = $c.GetStream()
        $s.ReadTimeout = 2500
        $buf = New-Object byte[] 4
        $read = 0
        while ($read -lt 4) {
            $n = $s.Read($buf, $read, 4 - $read)
            if ($n -le 0) { return $false }
            $read += $n
        }
        return ([Text.Encoding]::ASCII.GetString($buf) -eq 'SSH-')
    } catch {
        return $false
    } finally {
        $c.Close()
    }
}

function Get-FileSha256Hex([string]$filePath) {
    $sha = [Security.Cryptography.SHA256]::Create()
    $fs = [IO.File]::OpenRead($filePath)
    try {
        $hash = $sha.ComputeHash($fs)
        return ([BitConverter]::ToString($hash) -replace '-', '').ToLowerInvariant()
    } finally {
        $fs.Dispose()
        $sha.Dispose()
    }
}

Write-Host '================================================================='
Write-Host '  DashPlay Go - 中兴 F50 (OpenWrt ARM64) Windows 一键安装/卸载工具'
Write-Host '================================================================='
Write-Host ''

# 1. 检查系统内置 OpenSSH 客户端（优先使用 System32 原生 ssh.exe，避免 Git Bash 路径差异）
$sshExe = Join-Path $env:SystemRoot 'System32\OpenSSH\ssh.exe'
$nullHosts = 'NUL'
if (-not (Test-Path -LiteralPath $sshExe)) {
    $cmd = Get-Command ssh.exe -ErrorAction SilentlyContinue
    if ($cmd) {
        $sshExe = $cmd.Source
        $nullHosts = '/dev/null'
    } else {
        Write-Host '[错误] 未检测到 Windows 内置 OpenSSH 客户端 (ssh.exe)。'
        Write-Host '请打开「Windows 设置 - 系统 - 可选功能」安装「OpenSSH 客户端」后重试。'
        Wait-Exit 1
    }
}

# 2. 确定安装包路径（支持直接把 .run 拖到本图标上、同目录自动识别、拖入窗口、或免 .run 直接远程卸载）
$batDir = Split-Path -Parent $env:DP_BAT_PATH
$runFile = if ($env:DP_ARG1) { $env:DP_ARG1.Trim().Trim('"').Trim("'") } else { '' }
$noRunMode = $false
$autoRun = ''

if (-not $runFile) {
    $cands = @(Get-ChildItem -LiteralPath $batDir -Filter 'dashplay-go-*-f50-arm64.run' -File -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
    if ($cands.Count -gt 0) {
        $autoRun = $cands[0].FullName
    }
}

while ($true) {
    if (-not $runFile) {
        if ($autoRun) {
            Write-Host '检测到同目录安装包：'
            Write-Host "  $autoRun"
            Write-Host ''
            Write-Host '  - 直接按回车：使用上方安装包（安装 / 升级 / 自检 / 卸载）'
            Write-Host '  - 拖入其他 .run 文件后回车：使用其他安装包'
            Write-Host '  - 输入 u 后回车：免安装包直接远程卸载 F50 上的 DashPlay Go'
            Write-Host ''
            $rawIn = (Read-Prompt '请直接按回车确认，或拖入 .run / 输入 u: ').Trim().Trim('"').Trim("'")
            if (-not $rawIn) {
                $runFile = $autoRun
            } elseif ($rawIn -ieq 'u' -or $rawIn -ieq 'uninstall') {
                $noRunMode = $true
                break
            } else {
                $runFile = $rawIn
            }
        } else {
            Write-Host '未在当前目录检测到 .run 安装包，您可以：'
            Write-Host '  - 将下载好的 dashplay-go-*-f50-arm64.run 拖入此窗口后按回车（用于安装 / 升级 / 自检）'
            Write-Host '  - 直接输入 u 后按回车：远程卸载 F50 上已安装的 DashPlay Go（无需 .run 安装包）'
            Write-Host ''
            $rawIn = (Read-Prompt '安装包路径 (或输入 u 远程卸载): ').Trim().Trim('"').Trim("'")
            if (-not $rawIn) {
                Write-Host '[提示] 未提供安装包路径，请拖入 .run 文件或输入 u 进行远程卸载。'
                Write-Host ''
                continue
            }
            if ($rawIn -ieq 'u' -or $rawIn -ieq 'uninstall') {
                $noRunMode = $true
                break
            }
            $runFile = $rawIn
        }
    }

    if (-not (Test-Path -LiteralPath $runFile -PathType Leaf)) {
        Write-Host "[错误] 找不到文件：$runFile"
        Write-Host ''
        $runFile = ''
        $autoRun = ''
        continue
    }

    $fi = Get-Item -LiteralPath $runFile
    if ($fi.Extension -ine '.run') {
        Write-Host "[错误] 仅支持 .run 安装包，当前文件为：$($fi.Name)"
        Write-Host '请拖入 dashplay-go-版本号-f50-arm64.run 文件，或输入 u 直接远程卸载。'
        Write-Host ''
        $runFile = ''
        $autoRun = ''
        continue
    }
    if ($fi.Length -lt 102400) {
        Write-Host "[错误] 文件体积过小 ($($fi.Length) 字节)，可能未下载完整：$($fi.Name)"
        Write-Host ''
        $runFile = ''
        $autoRun = ''
        continue
    }

    $runFile = $fi.FullName
    $runName = $fi.Name
    $runDir = $fi.DirectoryName
    Write-Host "已选择安装包：$runName ($($fi.Length) 字节)"

    $shaManifest = Join-Path $runDir 'SHA256SUMS.txt'
    if (Test-Path -LiteralPath $shaManifest -PathType Leaf) {
        $lines = Get-Content -LiteralPath $shaManifest -ErrorAction SilentlyContinue
        $pattern = '^\s*([0-9a-fA-F]{64})\s+\*?' + [regex]::Escape($runName) + '\s*$'
        $hit = $lines | Where-Object { $_ -match $pattern } | Select-Object -First 1
        if ($hit) {
            $expected = ([regex]::Match($hit, '([0-9a-fA-F]{64})').Groups[1].Value).ToLowerInvariant()
            $actual = Get-FileSha256Hex $runFile
            if ($actual -eq $expected) {
                Write-Host '[校验] 本地 SHA256SUMS.txt 核对通过。'
            } else {
                Write-Host '[错误] 本地 SHA256SUMS.txt 校验失败！文件可能下载损坏，请重新下载。'
                Wait-Exit 1
            }
        }
    }
    Write-Host ''
    break
}

if ($noRunMode) {
    Write-Host '已切换为【免安装包直接远程卸载模式】（将调用设备内置 /opt/dashplay/uninstall.sh）。'
    Write-Host ''
}

# 3. 输入目标设备 IP（默认 100.96.0.1）并检测 22 端口真实 SSH Banner 连通性
$targetIp = ''
while ($true) {
    $inIp = (Read-Prompt '请输入 F50 设备 IP 地址 [直接回车默认 100.96.0.1，常见如 192.168.77.1]: ').Trim()
    if (-not $inIp) { $inIp = '100.96.0.1' }
    $inIp = $inIp -replace '\s+', ''
    if ($inIp -notmatch '^[A-Za-z0-9._:\[\]-]+$') {
        Write-Host "[错误] IP 地址格式无效：$inIp"
        Write-Host ''
        continue
    }
    Write-Host "正在检测 ${inIp}:22 SSH 连通性..."
    if (Test-SshBanner $inIp) {
        $targetIp = $inIp
        Write-Host "[连通] 已检测到 ${targetIp}:22 SSH 服务在线。"
        Write-Host ''
        break
    }
    Write-Host "[错误] 无法连接到 ${inIp}:22 。"
    Write-Host '请检查：'
    Write-Host '  1. 电脑是否已连接 F50 的 Wi-Fi 或 USB 网卡；'
    Write-Host '  2. 设备 IP 是否正确（如 100.96.0.1 / 192.168.77.1 / 192.168.1.1）；'
    Write-Host '  3. F50 OpenWrt 后台是否已开启 SSH 服务。'
    Write-Host ''
    $retryIp = (Read-Prompt '是否重新输入 IP？[直接回车重试 / 输入 n 退出]: ').Trim()
    if ($retryIp -ieq 'n') { exit 1 }
    Write-Host ''
}

# 4. 输入用户名（默认 root）
$sshUser = ''
while ($true) {
    $inUser = (Read-Prompt '请输入 SSH 用户名 [直接回车默认 root]: ').Trim()
    if (-not $inUser) { $inUser = 'root' }
    $inUser = $inUser -replace '\s+', ''
    if ($inUser -notmatch '^[A-Za-z0-9._-]+$') {
        Write-Host "[错误] 用户名包含非法字符：$inUser"
        Write-Host ''
        continue
    }
    $sshUser = $inUser
    break
}

# 5. 选择操作模式
Write-Host ''
$actionChoice = '1'
$runArgs = ''
$uninstallArgs = ''
$actionLabel = '安装 / 无损升级'
$needPurgeConfirm = $false

if ($noRunMode) {
    Write-Host '请选择远程卸载方式（直接调用设备内置 /opt/dashplay/uninstall.sh，无需上传安装包）：'
    Write-Host '  [1] 干净卸载 DashPlay Go（默认，保留配置、已配对手机与 MFi 认证文件）'
    Write-Host '  [2] 彻底清除 DashPlay Go（--purge，删除全部配置、配对与认证文件）'
    $cIn = (Read-Prompt '请输入序号 [直接回车默认 1]: ').Trim()
    if ($cIn) { $actionChoice = $cIn }
    if ($actionChoice -eq '2') {
        $uninstallArgs = '--purge'
        $actionLabel = '远程彻底清除 (--purge)'
        $needPurgeConfirm = $true
    } elseif ($actionChoice -ne '1') {
        Write-Host '[提示] 无效序号，按默认 [1] 远程干净卸载执行。'
        $actionChoice = '1'
        $actionLabel = '远程干净卸载'
    } else {
        $actionLabel = '远程干净卸载'
    }
} else {
    Write-Host '请选择操作模式：'
    Write-Host '  [1] 安装或无损升级 DashPlay Go（默认，保留已有配置、配对与认证文件）'
    Write-Host '  [2] 仅检查设备与安装包完整性（--check，不修改系统）'
    Write-Host '  [3] 干净卸载 DashPlay Go（--uninstall，保留配置、配对与认证文件）'
    Write-Host '  [4] 彻底清除 DashPlay Go（--uninstall --purge，删除全部配置、配对与认证文件）'
    $cIn = (Read-Prompt '请输入序号 [直接回车默认 1]: ').Trim()
    if ($cIn) { $actionChoice = $cIn }
    if ($actionChoice -eq '2') {
        $runArgs = '--check'
        $actionLabel = '环境与完整性自检'
    } elseif ($actionChoice -eq '3') {
        $runArgs = '--uninstall'
        $actionLabel = '干净卸载'
    } elseif ($actionChoice -eq '4') {
        $runArgs = '--uninstall --purge'
        $actionLabel = '彻底清除 (--purge)'
        $needPurgeConfirm = $true
    } elseif ($actionChoice -ne '1') {
        Write-Host '[提示] 无效序号，按默认 [1] 安装 / 无损升级执行。'
        $actionChoice = '1'
    }
}

if ($needPurgeConfirm) {
    Write-Host ''
    Write-Host '[警告] 彻底清除将永久删除 /etc/config/dashplay、已配对手机记录以及 MFi 认证文件！'
    $confirm = (Read-Prompt '如确认继续，请输入大写 YES 后回车（其他任意输入取消）: ').Trim()
    if ($confirm -cne 'YES') {
        Write-Host '已取消彻底清除操作，未对设备做任何修改。'
        Wait-Exit 0
    }
}
Write-Host ''

# 6. 输入 SSH 密码（必填，隐藏输入不回显，不落盘）并执行单次 SSH
while ($true) {
    $sshPass = ''
    while (-not $sshPass) {
        $sshPass = Read-Password '请输入 SSH 密码 (输入时显示星号，必填): '
        if (-not $sshPass) {
            Write-Host '[提示] 密码不能为空，请输入设备的 SSH 密码。'
        }
    }

    Write-Host ''
    if ($noRunMode) {
        Write-Host "正在连接 ${sshUser}@${targetIp} 执行【${actionLabel}】..."
        Write-Host '（无需上传安装包，直接调用设备端卸载脚本，通常耗时 1–3 秒...）'
    } else {
        Write-Host "正在连接 ${sshUser}@${targetIp} 并上传执行【${actionLabel}】..."
        Write-Host '（单次 SSH 流式传输，通常耗时 2–10 秒，请稍候...）'
    }
    Write-Host '-----------------------------------------------------------------'

    $askpassFile = Join-Path $env:TEMP ("dp-askpass-" + [guid]::NewGuid().ToString('N').Substring(0, 12) + '.cmd')
    $sshRc = 1
    try {
        # 临时 askpass 脚本仅含纯 ASCII，从子进程内存环境变量读取密码，密码绝不写入磁盘
        [IO.File]::WriteAllText(
            $askpassFile,
            "@echo off`r`nsetlocal EnableDelayedExpansion`r`necho(!DP_SSH_PASS!`r`n",
            [Text.Encoding]::ASCII
        )

        if ($noRunMode) {
            $remoteCmd = "if [ -f /opt/dashplay/uninstall.sh ]; then sh /opt/dashplay/uninstall.sh $uninstallArgs; else echo '错误：设备上未找到内置卸载脚本 /opt/dashplay/uninstall.sh。' >&2; echo '  可能原因：设备尚未安装 DashPlay Go，或安装的是 v0.3.5 及更早版本。' >&2; echo '  如需卸载早期版本，请把任意版本的 dashplay-go-*-f50-arm64.run 拖到本工具上后选择 [3] 卸载。' >&2; exit 2; fi"
        } else {
            $remoteCmd = "cat > /tmp/dashplay-win.run && sh /tmp/dashplay-win.run $runArgs; RC=`$?; rm -f /tmp/dashplay-win.run; exit `$RC"
        }

        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $sshExe
        $psi.Arguments = "-T -o StrictHostKeyChecking=no -o UserKnownHostsFile=$nullHosts -o LogLevel=ERROR -o ConnectTimeout=10 -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 `"${sshUser}@${targetIp}`" `"$remoteCmd`""
        $psi.UseShellExecute = $false
        $psi.RedirectStandardInput = $true
        $psi.RedirectStandardOutput = $false
        $psi.RedirectStandardError = $false
        $psi.EnvironmentVariables['SSH_ASKPASS'] = $askpassFile
        $psi.EnvironmentVariables['SSH_ASKPASS_REQUIRE'] = 'force'
        $psi.EnvironmentVariables['DISPLAY'] = '1'
        $psi.EnvironmentVariables['DP_SSH_PASS'] = $sshPass

        $proc = [Diagnostics.Process]::Start($psi)
        try {
            if (-not $noRunMode) {
                $fs = [IO.File]::OpenRead($runFile)
                try {
                    $fs.CopyTo($proc.StandardInput.BaseStream)
                    $proc.StandardInput.BaseStream.Flush()
                } catch [IO.IOException] {
                    # 若密码错误或远端提前关闭连接，忽略管道中断并读取真实退出码
                } finally {
                    $fs.Dispose()
                }
            }
            try { $proc.StandardInput.Close() } catch {}
            $proc.WaitForExit()
            $sshRc = $proc.ExitCode
        } finally {
            $proc.Dispose()
        }
    } finally {
        $sshPass = ''
        if (Test-Path -LiteralPath $askpassFile) {
            Remove-Item -LiteralPath $askpassFile -Force -ErrorAction SilentlyContinue
        }
    }

    Write-Host '-----------------------------------------------------------------'
    if ($sshRc -eq 0) {
        Write-Host ''
        Write-Host "[成功] 【${actionLabel}】已完成！"
        if ((-not $noRunMode) -and ($actionChoice -eq '1')) {
            $webUrl = "http://${targetIp}:18080/"
            Write-Host "  - DashPlay 控制台：$webUrl"
            Write-Host "  - OpenWrt 后台：  http://${targetIp}/cgi-bin/luci/admin/services/dashplay"
            Write-Host ''
            $openWeb = (Read-Prompt "是否立即用浏览器打开控制台 $webUrl ？[直接回车打开 / 输入 n 跳过]: ").Trim()
            if ($openWeb -ine 'n') {
                try { Start-Process $webUrl } catch {}
            }
        }
        Wait-Exit 0
    }

    if ($sshRc -eq 255) {
        Write-Host ''
        Write-Host '[失败] SSH 登录被拒绝（通常是密码错误，或网络中断）。'
        $retryPw = (Read-Prompt '是否重新输入密码重试？[直接回车重试 / 输入 n 退出]: ').Trim()
        if ($retryPw -ine 'n') {
            Write-Host ''
            continue
        }
        exit 255
    }

    Write-Host ''
    Write-Host "[失败] 远端执行返回错误码 $sshRc，请查看上方输出信息。"
    Wait-Exit $sshRc
}
