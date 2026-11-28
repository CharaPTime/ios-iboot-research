<#
.SYNOPSIS
  从 The iPhone Wiki 抓 iPad2,1 9.0 (13A344) 的 iBoot/LLB 解密 key 候选行。

.DESCRIPTION
  本机 WSL 访问 theiphonewiki 会 504，所以改在 Windows 侧用你的网络抓。
  脚本会下载：
    1) https://www.theiphonewiki.com/wiki/Firmware_Keys/9.0        （版本索引，找 iPad2,1 条目）
    2) 找到的 iPad2,1 9.0 页面                                        （设备页，含 iBoot/LLB 的 IV/Key 表）
  然后把每行里出现的 32/64 位十六进制串连同该行文本打印出来，重点看含 iBoot / LLB 的行。

.EXAMPLE
  pwsh -File E:\iOS\iboot-build\fetch-ipad2-keys.ps1
#>
[CmdletBinding()]
param(
    [string]$OutDir = 'E:\iOS\iboot-build\artifacts\wiki'
)

$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

function Get-Page([string]$Url, [string]$Name) {
    $dst = Join-Path $OutDir $Name
    try {
        $r = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 60 `
            -Headers @{ 'User-Agent' = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' }
        [IO.File]::WriteAllText($dst, $r.Content)
        Write-Host ("OK   {0} -> {1} bytes" -f $Url, $r.Content.Length)
        return $r.Content
    } catch {
        Write-Warning ("FAIL {0} :: {1}" -f $Url, $_.Exception.Message)
        return $null
    }
}

$index = Get-Page 'https://www.theiphonewiki.com/wiki/Firmware_Keys/9.0' 'keys-9.0.html'
if (-not $index) {
    Write-Host ''
    Write-Host '索引页打不开，可以直接手动访问：https://www.theiphonewiki.com/wiki/Firmware_Keys/9.0'
    exit 1
}

# 在索引页里找 iPad2,1 的链接
$links = [regex]::Matches($index, 'href="(/wiki/[^"]*iPad2[^"]*9\.0[^"]*)"') |
         ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
if (-not $links) {
    Write-Host '没在索引页里匹配到 iPad2 的 9.0 链接，页面结构可能变了；已保存 HTML 供手工查看。'
} else {
    Write-Host ("找到 {0} 个候选页面：{1}" -f $links.Count, ($links -join ', '))
}

$pages = @()
foreach ($l in $links) {
    $name = ($l -replace '^/wiki/', '' -replace '[^\w\.\-]', '_') + '.html'
    $html = Get-Page ("https://www.theiphonewiki.com" + $l) $name
    if ($html) { $pages += ,@($l, $html) }
}

if (-not $pages) {
    Write-Host '没有抓到设备页。'
    exit 1
}

foreach ($pair in $pages) {
    Write-Host ''
    Write-Host ('===== ' + $pair[0] + ' =====') -ForegroundColor Cyan
    $html = $pair[1]
    # 去掉标签，按行拆，只保留含十六进制串的行
    $text = $html -replace '<[^>]+>', "`n"
    $lines = $text -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ }
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '\b[0-9a-fA-F]{32,64}\b') {
            Write-Host ('  ' + $lines[$i])
        }
        elseif ($lines[$i] -match '^(iBoot|LLB|iBSS|iBEC)$' -and $i + 4 -lt $lines.Count) {
            Write-Host ('  [' + $lines[$i] + '] ' + ($lines[($i+1)..([Math]::Min($i+6, $lines.Count-1))] -join ' | '))
        }
    }
}

Write-Host ''
Write-Host '把含 iBoot 那一行的 IV(32 hex) 和 Key(64 hex) 发我，我直接跑 symbolize.sh。'
