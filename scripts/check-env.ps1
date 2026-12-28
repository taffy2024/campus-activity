param([int]$Port=3306)
. "$PSScriptRoot/common.ps1"
if(Test-Path -LiteralPath (Join-Path $ProjectRoot 'config/local.env')){Load-Local;$Port=[int]$env:DB_PORT}
foreach($n in @('java','mysql','mysqld','mysqldump','node','npm','mvn')){
    try{
        if($n -eq 'java'){$exe=Java-Exe;& $exe -version}
        elseif($n -in @('npm','mvn')){$exe=(Get-Command "$n.cmd").Source;& $exe --version}
        else{$exe=Find-Tool $n;& $exe --version}
        Write-Host "$n  $exe"
    }catch{Write-Host "$n  未发现或无法读取"}
}
$webPort=if($env:SERVER_PORT){[int]$env:SERVER_PORT}else{8080}
foreach($p in @($Port,$webPort,5173)){Write-Host "端口 $p 本机 TCP 可连接：" (Test-NetConnection -ComputerName 127.0.0.1 -Port $p -InformationLevel Quiet -WarningAction SilentlyContinue)}
Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Format-Table InterfaceAlias,IPAddress -AutoSize | Out-String
Get-NetConnectionProfile -ErrorAction SilentlyContinue | Format-Table InterfaceAlias,NetworkCategory -AutoSize | Out-String
Get-NetFirewallProfile -ErrorAction SilentlyContinue | Format-Table Name,Enabled,DefaultInboundAction -AutoSize | Out-String
Get-NetFirewallPortFilter -ErrorAction SilentlyContinue | Where-Object LocalPort -eq $webPort | Get-NetFirewallRule -ErrorAction SilentlyContinue | Format-Table DisplayName,Enabled,Profile,Direction,Action -AutoSize | Out-String
Write-Host '手机入站可达性还需从手机实际访问。'
