# Laptop Check: read-only health report for Windows laptops
$ErrorActionPreference = 'SilentlyContinue'
function Enc($t) { [System.Net.WebUtility]::HtmlEncode([string]$t) }
function GB($b) { '{0:N1} ГБ' -f ($b / 1GB) }
function Card($title, $value, $note) { "<div class='card'><h2>$title</h2><p class='big'>$value</p><p>$note</p></div>" }
Write-Host 'Проверяю ноутбук, это займёт около минуты...'

$cards = ''
# Battery
$xmlPath = Join-Path $env:TEMP 'laptop-check-battery.xml'
Remove-Item $xmlPath
powercfg /batteryreport /xml /output $xmlPath | Out-Null
$health = $null
if (Test-Path $xmlPath) {
  [xml]$report = Get-Content $xmlPath -Raw -Encoding UTF8
  $bat = @($report.BatteryReport.Batteries.Battery)[0]
  if ([double]$bat.DesignCapacity -gt 0) { $health = [math]::Round(100 * [double]$bat.FullChargeCapacity / [double]$bat.DesignCapacity) }
  Remove-Item $xmlPath
}
if ($null -ne $health) { $cards += Card 'Батарея' "$health%" 'Ёмкость по сравнению с новой' }
else { $cards += Card 'Батарея' 'нет данных' 'Windows не сообщила ёмкость' }

# Disks
foreach ($d in Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3') {
  if ($d.Size -gt 0) {
    $free = [math]::Round(100 * $d.FreeSpace / $d.Size)
    $note = "из $(GB $d.Size), это $free%"
    if ($free -lt 15) { $note += '. Места мало!' }
    $cards += Card "Свободно на $($d.DeviceID)" (GB $d.FreeSpace) $note
  }
}
# Memory and uptime
$os = Get-CimInstance Win32_OperatingSystem
if ($os) {
  $used = [math]::Round(100 * (1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize))
  $cards += Card 'Память занята' "$used%" "всего $(GB ($os.TotalVisibleMemorySize * 1KB))"
  $days = [math]::Floor(((Get-Date) - $os.LastBootUpTime).TotalDays)
  $cards += Card 'Без перезагрузки' "$days дн." 'Если всё тормозит, нажмите Перезагрузить'
}
# Temp folder
$temp = (Get-ChildItem $env:TEMP -Recurse -File -Force | Measure-Object Length -Sum).Sum
$cards += Card 'Временные файлы' (GB $temp) 'Чистить: Параметры, Система, Память'

# Startup apps
$startup = (Get-CimInstance Win32_StartupCommand | Sort-Object Name | ForEach-Object { "<li>$(Enc $_.Name)</li>" }) -join ''
# Biggest files in Downloads
$big = (Get-ChildItem (Join-Path $env:USERPROFILE 'Downloads') -Recurse -File |
  Sort-Object Length -Descending | Select-Object -First 10 |
  ForEach-Object { "<li>$(Enc $_.Name): <b>$(GB $_.Length)</b></li>" }) -join ''

$html = @"
<!doctype html><html lang="ru"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Laptop Check</title>
<style>*{box-sizing:border-box}body{margin:0;padding:48px 20px;font:16px 'Segoe UI',sans-serif;color:#f2f2f2;min-height:100vh;
background:radial-gradient(600px at 12% 8%,#ffffff1f,transparent),radial-gradient(700px at 92% 85%,#8a8f9c2b,transparent),#050506;background-attachment:fixed}
main{max-width:880px;margin:auto}h1{margin:0}main>p{color:#777;margin:4px 0 28px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:14px;margin-bottom:14px}
.card{background:linear-gradient(145deg,#ffffff12,#ffffff05);border:1px solid #ffffff1c;border-radius:22px;padding:22px;backdrop-filter:blur(24px);box-shadow:0 20px 50px #0008,inset 0 1px #ffffff1a;overflow-wrap:anywhere}
.card+.card{margin-top:0}main>.card{margin-bottom:14px}
h2{margin:0;font-size:15px;color:#d6d6dc}.big{font-size:32px;font-weight:700;margin:8px 0}.card p:last-child{color:#85858d;margin-bottom:0}
ul{list-style:none;padding:0;margin:12px 0}li{padding:9px 0;border-bottom:1px solid #ffffff12}li b{float:right;font-weight:400;color:#aaa;margin-left:12px}</style>
<main><h1>Laptop Check</h1><p>$(Get-Date -Format 'dd.MM.yyyy HH:mm')</p><div class="grid">$cards</div>
<div class="card"><h2>Автозагрузка</h2><ul>$startup</ul><p>Лишнее отключается в Диспетчере задач.</p></div>
<div class="card"><h2>Самое большое в Загрузках</h2><ul>$big</ul></div></main></html>
"@
$out = Join-Path $env:TEMP 'laptop-check.html'
$html | Out-File $out -Encoding utf8
if (Test-Path $out) { Start-Process $out } else { Write-Host 'Не удалось создать отчёт.' }
