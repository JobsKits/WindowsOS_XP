# Jobs 文件分卷交互；默认使用跨平台原始卷，旧 JobsSplit-1/gzip 通过 -LegacyManifest 保留。
# Created by Jobs on 2026年10月28日，星期三.

# 统一选择器的返回、取消与错误，不把空结果当成默认执行。
function Select-JobsVolumeOption {
    param([string[]]$Rows, [string]$Prompt, [switch]$CanBack, [switch]$Multi)
    $fzf = Require-JobsCommand 'fzf'
    $hint = '回车选择；Esc 取消'
    $arguments = @('--height=80%', '--layout=reverse', '--border', '--delimiter=\t', '--with-nth=2..', ('--prompt=' + $Prompt))
    if ($Multi) {
        $hint = 'Enter 勾选/取消；Space 确认；Ctrl+A 全选；Ctrl+D 清空；Esc 取消'
        $arguments += @('--multi', '--bind=enter:toggle,ctrl-a:select-all,ctrl-d:deselect-all,space:transform:if %FZF_SELECT_COUNT% GTR 0 (echo accept) else (echo abort)')
    } else {
        $arguments += '--no-multi'
    }
    if ($CanBack) { $hint += '；← 返回上一层'; $arguments += '--expect=left' }
    $arguments += @("--header=$hint", "--footer=$hint")
    if (Test-JobsPromptColor) { $arguments += '--color=prompt:1:bold' }
    else { $arguments += '--no-color' }
    # PowerShell 5.1 原生命令管道默认 ASCII，局部切到 UTF-8 后恢复调用方编码。
    $previousOutputEncoding = $OutputEncoding
    $previousConsoleEncoding = [Console]::OutputEncoding
    $previousOptions = $env:FZF_DEFAULT_OPTS
    $previousOptionsFile = $env:FZF_DEFAULT_OPTS_FILE
    $previousShell = $env:SHELL
    try {
        $env:FZF_DEFAULT_OPTS = ''
        $env:FZF_DEFAULT_OPTS_FILE = ''
        $env:SHELL = $env:ComSpec
        $OutputEncoding = New-Object Text.UTF8Encoding($false)
        [Console]::OutputEncoding = $OutputEncoding
        $result = @($Rows | & $fzf @arguments)
        $code = $LASTEXITCODE
    } finally {
        $OutputEncoding = $previousOutputEncoding
        [Console]::OutputEncoding = $previousConsoleEncoding
        $env:FZF_DEFAULT_OPTS = $previousOptions
        $env:FZF_DEFAULT_OPTS_FILE = $previousOptionsFile
        $env:SHELL = $previousShell
    }
    if ($CanBack -and $code -in @(0, 1) -and $result.Count -gt 0 -and $result[0] -ceq 'left') {
        return @{ Action = 'back'; Rows = @() }
    }
    if ($code -in @(1, 130)) { return @{ Action = 'cancel'; Rows = @() } }
    if ($code -ne 0) { throw ('fzf 选择失败：' + $code) }
    if ($CanBack) { $result = @($result | Select-Object -Skip 1) }
    if ($result.Count -eq 0) { return @{ Action = 'cancel'; Rows = @() } }
    foreach ($row in $result) {
        if ($row -cnotin $Rows) { throw 'fzf 返回了未知的选择项。' }
    }
    if ((-not $Multi -and $result.Count -ne 1) -or @($result | Select-Object -Unique).Count -ne $result.Count) {
        throw 'fzf 返回了无效的选择数量。'
    }
    return @{ Action = 'selected'; Rows = $result }
}

# 通过实际解析探测使用的选项，帮助文本不保证列出所有按键动作。
function Assert-JobsVolumeSelector {
    $fzf = Require-JobsCommand 'fzf'
    $previousOptions = $env:FZF_DEFAULT_OPTS
    $previousOptionsFile = $env:FZF_DEFAULT_OPTS_FILE
    try {
        $env:FZF_DEFAULT_OPTS = ''
        $env:FZF_DEFAULT_OPTS_FILE = ''
        & $fzf --version | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'fzf 不可用，请修复后重试。' }
        $result = 'jobs-fzf-check' | & $fzf --filter=jobs-fzf-check --multi --footer=check '--bind=space:transform:echo abort'
        if ($LASTEXITCODE -ne 0 -or $result -cne 'jobs-fzf-check') {
            throw 'fzf 不支持 footer / transform，请手动更新后重试。'
        }
    } finally {
        $env:FZF_DEFAULT_OPTS = $previousOptions
        $env:FZF_DEFAULT_OPTS_FILE = $previousOptionsFile
    }
}

# 十进制 MiB 转整数字节，拒绝零值及溢出。
function ConvertTo-JobsVolumeBytes {
    param([decimal]$MiB)
    $bytes = [decimal]::Floor($MiB * [decimal]1048576)
    if ($bytes -lt 1 -or $bytes -gt [long]::MaxValue) { throw '上限必须至少一个字节，且不能溢出。' }
    return [long]$bytes
}

# 标准上限使用 fzf；自定义输入可返回真实上层。
function Read-JobsVolumeLimit {
    while ($true) {
        $selected = Select-JobsVolumeOption -Rows @("50`t50 MiB", "100`t100 MiB", "1900`t1900 MiB", "custom`t自定义 MiB") -Prompt '分卷上限 > '
        if ($selected.Action -eq 'cancel') { return $null }
        $key = ($selected.Rows[0] -split "`t", 2)[0]
        if ($key -ne 'custom') { return ConvertTo-JobsVolumeBytes ([decimal]$key) }
        while ($true) {
            $answer = Read-JobsText '输入正数 MiB，可带小数；直接回车返回上限选择'
            if ($answer -eq '') { break }
            $number = [decimal]0
            if ($answer -notmatch '^[0-9]+(?:\.[0-9]+)?$' -or -not [decimal]::TryParse($answer, [Globalization.NumberStyles]::AllowDecimalPoint, [Globalization.CultureInfo]::InvariantCulture, [ref]$number)) {
                Write-JobsLog '请输入正数，例如 50、100 或 0.5。'; continue
            }
            try { $bytes = ConvertTo-JobsVolumeBytes $number } catch { Write-JobsLog $_.Exception.Message; continue }
            if ((Read-JobsText "分卷上限：$number MiB（$bytes 字节）；回车确认，其它输入重新选择") -eq '') {
                return $bytes
            }
        }
    }
}

# 路径优先按原文解析，兼容拖入的引号，拒绝控制字符与链接祖先。
function Resolve-JobsVolumeInput {
    param([string]$Path)
    $candidate = $Path
    if (-not (Test-Path -LiteralPath $candidate)) { $candidate = $candidate.Trim().Trim('"') }
    if ($candidate -match '[\x00-\x1f\x7f]') { throw '路径包含控制字符。' }
    $item = Get-Item -LiteralPath $candidate -Force -ErrorAction Stop
    if ($item.PSProvider.Name -ne 'FileSystem') { throw '目标必须位于文件系统。' }
    $candidate = $item.FullName
    $current = $candidate
    while ($current) {
        $item = Get-Item -LiteralPath $current -Force -ErrorAction Stop
        if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw '目标或上层目录是链接，停止。' }
        $current = [IO.Path]::GetDirectoryName($current)
    }
    return Get-Item -LiteralPath $candidate -Force
}

# 不递归扫描，形成完整选择后才逐项拆分。
function Invoke-JobsRawSplitWorkflow {
    param($Target, [Nullable[decimal]]$LimitMiB)
    while ($true) {
        $limit = $null
        if ($null -ne $LimitMiB) { $limit = ConvertTo-JobsVolumeBytes $LimitMiB } else { $limit = Read-JobsVolumeLimit }
        if ($null -eq $limit) { Write-JobsLog '已取消，没有生成分卷。'; return }
        $canAdjust = $null -eq $LimitMiB
        $files = if ($Target.PSIsContainer) {
            Get-ChildItem -LiteralPath $Target.FullName -File -Force | Where-Object {
                ($_.Attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Hidden)) -eq 0 -and
                $_.Name -notmatch '^[.]|[\x00-\x1f\x7f]|@[0-9]+of[0-9]+$' -and $_.Length -gt $limit
            } | Sort-Object Name
        } elseif ($Target.Length -gt $limit) {
            $Target
        }
        $files = @($files | Where-Object { $null -ne $_ })
        if ($files.Count -eq 0) {
            Write-JobsLog "没有超过 $limit 字节的普通文件。"
            if ($canAdjust) {
                $retry = Select-JobsVolumeOption -Rows @("retry`t重新选择分卷上限", "cancel`t结束") -Prompt '无待拆分文件 > ' -CanBack
                if ($retry.Action -eq 'back' -or ($retry.Action -eq 'selected' -and $retry.Rows[0] -like "retry`t*")) { continue }
            }
            return
        }
        if ($Target.PSIsContainer) {
            $rows = @(for ($index = 0; $index -lt $files.Count; $index++) {
                "$index`t$($files[$index].Name)（$($files[$index].Length) 字节）"
            })
            $selection = Select-JobsVolumeOption -Rows $rows -Prompt '待拆文件 > ' -CanBack:$canAdjust -Multi
            if ($selection.Action -eq 'back') { continue }
            if ($selection.Action -eq 'cancel') { Write-JobsLog '已取消，没有生成分卷。'; return }
            $files = @(foreach ($row in $selection.Rows) { $files[[int]($row -split "`t", 2)[0]] })
        }
        $failed = 0
        foreach ($file in $files) {
            try {
                Show-JobsSource '文件拆分' $file.FullName ($file.FullName + '.chunks')
                $destination = Invoke-JobsFileSplit -Path $file.FullName -LimitBytes $limit
                Write-JobsLog ('已验证并发布：' + $destination)
            } catch [System.Management.Automation.PipelineStoppedException] {
                throw
            } catch {
                $failed++
                Write-JobsLog "拆分失败：$($file.FullName)；$($_.Exception.Message)"
            }
        }
        Write-JobsLog "拆分结束：成功 $($files.Count - $failed) 项，失败 $failed 项。日志：$script:JobsLog"
        if ($failed) { throw '有文件拆分失败。' }
        return
    }
}

# 扫描当前层与一级子目录，按完整原文件名分组，不把不同组拼接。
function Get-JobsRawVolumeGroups {
    param([string]$Directory)
    $directories = @((Get-Item -LiteralPath $Directory -Force)) + @(Get-ChildItem -LiteralPath $Directory -Directory -Force | Where-Object { $_.Name -notmatch '^\.' -and $_.Name -notin @('node_modules', 'Pods', 'PodsManual', 'build', 'DerivedData') -and $_.Name -notlike 'ManualBy*Pods@Pods' -and ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0 })
    foreach ($dir in $directories) {
        $groups = @{}
        foreach ($file in Get-ChildItem -LiteralPath $dir.FullName -File -Force) {
            if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            try { $part = Get-JobsVolumePart $file.Name } catch { continue }
            # Windows 文件系统名称匹配不区分大小写；运行前内核仍核对完整原名。
            if (-not $groups.ContainsKey($part.Name)) { $groups[$part.Name] = @() }
            $groups[$part.Name] += $file.FullName
        }
        foreach ($name in @($groups.Keys | Sort-Object)) {
            Write-Output ([pscustomobject]@{ Name = $name; Directory = $dir.FullName; Paths = [string[]]$groups[$name] })
        }
    }
}

# 在目录重询后勾选分卷组；下载入口要求在本次目录发布。
function Invoke-JobsRawMergeWorkflow {
    param([string]$Path, [string]$DefaultRoot, [switch]$InPlace)
    while ($true) {
        $explicit = -not [string]::IsNullOrEmpty($Path)
        if (-not $explicit) {
            $Path = Read-JobsText "拖入分卷目录或父目录；回车扫描 $DefaultRoot"
            $explicit = $Path -ne ''
            if (-not $explicit) { $Path = $DefaultRoot }
        }
        try {
            $target = Resolve-JobsVolumeInput $Path
            if (-not $target.PSIsContainer) { throw '合并需要目录。' }
        } catch {
            Write-JobsLog "无法扫描目录：$Path；$($_.Exception.Message)"
            $Path = ''
            continue
        }
        Write-JobsLog "扫描目录：$($target.FullName)"
        $groups = @(Get-JobsRawVolumeGroups $target.FullName)
        if ($groups.Count -gt 0) { break }
        Write-JobsLog '未找到 原文件名@序号of总数 格式的分卷，请重新输入目录；Ctrl+C 可退出。'
        $Path = ''
    }
    $rows = @(for ($index = 0; $index -lt $groups.Count; $index++) {
        "$index`t$($groups[$index].Name) — $($groups[$index].Directory)（$($groups[$index].Paths.Count) 卷）"
    })
    $selection = Select-JobsVolumeOption -Rows $rows -Prompt '合并分卷组 > ' -Multi
    if ($selection.Action -eq 'cancel') { Write-JobsLog '已取消，没有合并。'; return }
    $failed = 0
    foreach ($row in $selection.Rows) {
        $group = $groups[[int]($row -split "`t", 2)[0]]
        $outputDirectory = $target.FullName
        if ($explicit -and -not $InPlace -and $group.Directory -ceq $target.FullName) {
            $parent = [IO.Path]::GetDirectoryName($target.FullName)
            if ($parent) { $outputDirectory = $parent }
        }
        try {
            Show-JobsSource '完整分卷合并' $group.Directory (Join-Path $outputDirectory $group.Name)
            $destination = Invoke-JobsFileMerge -Paths $group.Paths -OutputDirectory $outputDirectory
            Write-JobsLog ('已验证并发布：' + $destination)
        } catch [System.Management.Automation.PipelineStoppedException] {
            throw
        } catch {
            $failed++
            Write-JobsLog "合并失败：$($group.Name)；$($_.Exception.Message)"
        }
    }
    Write-JobsLog "合并结束：成功 $($selection.Rows.Count - $failed) 组，失败 $failed 组。日志：$script:JobsLog"
    if ($failed) { throw '有分卷组未合并成功。' }
}

# 公开入口先展示自述，-Check 只读，传统清单模式仍使用原实现。
function Invoke-JobsPortableVolumeTool {
    param([ValidateSet('SplitFile','MergeFile')][string]$Tool, [switch]$Check, [string]$Path, [Nullable[decimal]]$LimitMiB, [switch]$LegacyManifest, [string]$DefaultRoot, [switch]$InPlace)
    if ($LegacyManifest) {
        if (-not [string]::IsNullOrEmpty($Path) -or $null -ne $LimitMiB) { throw '-LegacyManifest 使用旧交互，不能与 -Path / -LimitMiB 混用。' }
        Invoke-JobsTool -Tool $Tool -Check:$Check
        return
    }
    $script:JobsLog = $null
    $introStyle = @{}
    if (-not [Console]::IsOutputRedirected -and -not (Test-Path Env:NO_COLOR) -and $env:TERM -ne 'dumb' -and $env:PLAIN_OUTPUT -ne '1') {
        $introStyle.ForegroundColor = 'Green'
    }
    Write-Host @introStyle '======== Jobs 跨平台原始分卷 ========'
    Write-Host @introStyle '用途：原文件名@序号of总数，大小与 SHA-256 校验，无覆盖发布；原件始终保留。'
    Write-Host @introStyle '单文件 / 目录输入；目录只扫描当前层或合并时一级子目录。需要可用 fzf；Ctrl+C 取消。'
    Write-Host @introStyle '多选使用 Enter 勾选，Space 确认。合并目录无效或找不到分卷时可重新输入。'
    Write-Host @introStyle '旧 JobsSplit-1 清单及 gzip 通过 -LegacyManifest 使用；日志在系统临时目录。'
    if ($Check) {
        $fzf = Get-Command fzf -CommandType Application -ErrorAction SilentlyContinue
        Write-Host ('只读加载通过；fzf：' + $(if ($fzf) { '已发现，运行时继续检查可用性。' } else { '未发现，交互选择前需准备。' }))
        return
    }
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw '交互入口仅支持 Windows；其它平台可 -Check 或运行隔离内核测试。' }
    do { $answer = Read-JobsText '按回车继续，Ctrl+C 取消。' } until ($answer.Length -eq 0)
    Assert-JobsVolumeSelector
    $script:JobsLog = Join-Path ([IO.Path]::GetTempPath()) ('Jobs-' + $Tool + '-' + [guid]::NewGuid().ToString('N') + '.log')
    Write-JobsLog ('日志：' + $script:JobsLog)
    if ($Tool -eq 'MergeFile') {
        Invoke-JobsRawMergeWorkflow -Path $Path -DefaultRoot $DefaultRoot -InPlace:$InPlace
        return
    }
    $explicit = -not [string]::IsNullOrEmpty($Path)
    while ($true) {
        if (-not $explicit) { $Path = Read-JobsText '输入单文件 / 目录，回车使用入口目录' $DefaultRoot }
        try { $target = Resolve-JobsVolumeInput $Path; break }
        catch {
            if ($explicit) { throw }
            Write-JobsLog "无效路径：$Path；$($_.Exception.Message)"
        }
    }
    Invoke-JobsRawSplitWorkflow -Target $target -LimitMiB $LimitMiB
}
