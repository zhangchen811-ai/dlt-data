# 更新超级大乐透历史开奖号码数据（从中国体彩网官方接口拉取并按期号增量合并）
# 用法：pwsh scripts/update_dlt_data.ps1
# 输出：data/dlt_draws_YYYY.csv（按期号年份分文件，升序，UTF-8 无 BOM）
[CmdletBinding()]
param(
    [string]$ProjectDir = ""
)

$ErrorActionPreference = 'Stop'
if (-not $ProjectDir) {
    if ($PSScriptRoot) { $ProjectDir = Split-Path -Parent $PSScriptRoot } else { $ProjectDir = (Get-Location).Path }
}
$dataDir = Join-Path $ProjectDir 'data'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
New-Item -ItemType Directory -Force -Path $dataDir | Out-Null

$apiBase = 'https://webapi.sporttery.cn/gateway/lottery/getHistoryPageListV1.qry?gameNo=85&provinceId=0&pageSize=100&isVerify=1&pageNo={0}'
$headers = @{ 'User-Agent' = 'Mozilla/5.0'; 'Referer' = 'https://static.sporttery.cn/' }

# 1. 拉取官方全部历史开奖
$apiRows = New-Object System.Collections.ArrayList
$page = 1
$pages = 1
do {
    $resp = Invoke-RestMethod -Uri ($apiBase -f $page) -Headers $headers -TimeoutSec 30
    if (-not $resp -or -not $resp.success) { throw "官方接口返回异常（第 $page 页）" }
    $pages = [int]$resp.value.pages
    foreach ($it in $resp.value.list) {
        $nums = @($it.lotteryDrawResult -split '\s+' | Where-Object { $_ -ne '' } | ForEach-Object { [int]$_ })
        if ($nums.Count -ne 7) { throw "期号 $($it.lotteryDrawNum) 开奖号码格式异常：$($it.lotteryDrawResult)" }
        [void]$apiRows.Add([pscustomobject]@{
                issue = [string]$it.lotteryDrawNum
                date  = [string]$it.lotteryDrawTime
                f1 = $nums[0]; f2 = $nums[1]; f3 = $nums[2]; f4 = $nums[3]; f5 = $nums[4]
                b1 = $nums[5]; b2 = $nums[6]
            })
    }
    $page++
    if ($page -le $pages) { Start-Sleep -Milliseconds 250 }
} while ($page -le $pages)

# 2. 读取本地已有的分年 CSV（按期号合并，官方数据优先）
$merged = @{}
foreach ($file in (Get-ChildItem -LiteralPath $dataDir -Filter 'dlt_draws_*.csv' -ErrorAction SilentlyContinue)) {
    foreach ($r in (Import-Csv -LiteralPath $file.FullName -Encoding UTF8)) {
        $merged[[string]$r.issue] = [pscustomobject]@{
            issue = [string]$r.issue; date = [string]$r.date
            f1 = [int]$r.front1; f2 = [int]$r.front2; f3 = [int]$r.front3; f4 = [int]$r.front4; f5 = [int]$r.front5
            b1 = [int]$r.back1; b2 = [int]$r.back2
        }
    }
}
$before = $merged.Count
$added = 0; $changed = 0
foreach ($row in $apiRows) {
    if (-not $merged.ContainsKey($row.issue)) { $added++ }
    elseif (($merged[$row.issue] | ConvertTo-Json -Compress) -ne ($row | ConvertTo-Json -Compress)) { $changed++ }
    $merged[$row.issue] = $row
}
$all = @($merged.Values | Sort-Object date, issue)
if ($all.Count -eq 0) { throw '没有可写入的数据' }

# 3. 按年份写出 data/dlt_draws_YYYY.csv
foreach ($g in ($all | Group-Object { '20' + $_.issue.Substring(0, 2) })) {
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.Append("issue,date,front1,front2,front3,front4,front5,back1,back2`n")
    foreach ($r in $g.Group) {
        [void]$sb.Append(("{0},{1},{2},{3},{4},{5},{6},{7},{8}`n" -f $r.issue, $r.date, $r.f1, $r.f2, $r.f3, $r.f4, $r.f5, $r.b1, $r.b2))
    }
    $path = Join-Path $dataDir ("dlt_draws_{0}.csv" -f $g.Name)
    [System.IO.File]::WriteAllText($path, $sb.ToString(), $utf8NoBom)
}

Write-Output ("官方接口获取 {0} 期；本地原有 {1} 期；新增 {2} 期；号码变更 {3} 期；合并后共 {4} 期" -f $apiRows.Count, $before, $added, $changed, $all.Count)
$last = $all[-1]
Write-Output ("最新：{0} 期 {1}  前区 {2} {3} {4} {5} {6}  后区 {7} {8}" -f $last.issue, $last.date, $last.f1, $last.f2, $last.f3, $last.f4, $last.f5, $last.b1, $last.b2)
