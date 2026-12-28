$ErrorActionPreference='Stop'
$ProjectRoot=Split-Path -Parent $PSScriptRoot
$Utf8=New-Object System.Text.UTF8Encoding($false)
function Load-Local {
    $f=Join-Path $ProjectRoot 'config/local.env'
    if(!(Test-Path -LiteralPath $f)){throw '缺少 config/local.env，请先初始化或恢复数据库。'}
    foreach($line in [IO.File]::ReadAllLines($f,$Utf8)){
        if($line -match '^([A-Z][A-Z0-9_]*)=(.*)$'){
            [Environment]::SetEnvironmentVariable($Matches[1],$Matches[2],'Process')
        }
    }
}
function Find-Tool([string]$name){
    $p=Get-Command "$name.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
    if($p){return $p.Source}
    $dirs=@($env:MYSQL_BIN)
    $dirs+=@(Get-ChildItem -Path "$env:ProgramFiles\MySQL\MySQL Server *\bin" -Directory -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | ForEach-Object {$_.FullName})
    foreach($d in $dirs){if($d -and (Test-Path -LiteralPath (Join-Path $d "$name.exe"))){return (Join-Path $d "$name.exe")}}
    throw "找不到 $name.exe，可在当前 PowerShell 设置 MYSQL_BIN 或 PATH。"
}
function Java-Exe {
    $dirs=@($env:JAVA17_HOME)
    $dirs+=@(Get-ChildItem -Path "$env:ProgramFiles\Eclipse Adoptium\jdk-17*" -Directory -ErrorAction SilentlyContinue | ForEach-Object {$_.FullName})
    $dirs+=@($env:JAVA_HOME)
    foreach($d in $dirs){if($d -and (Test-Path -LiteralPath (Join-Path $d 'bin/java.exe'))){return (Join-Path $d 'bin/java.exe')}}
    return (Find-Tool 'java')
}
function New-Secret {
    $bytes=New-Object byte[] 32
    $rng=[Security.Cryptography.RandomNumberGenerator]::Create()
    try{$rng.GetBytes($bytes)}finally{$rng.Dispose()}
    return [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+','-').Replace('/','_')
}
function Db-Run([string]$exe,[string[]]$arguments,[string]$sql,[string]$dir){
    # 工作目录和字节流 API 避免 PowerShell 5 重定向成 UTF-16，也避免 mysql 截断中文绝对路径。
    $si=New-Object Diagnostics.ProcessStartInfo
    $si.FileName=$exe
    $si.WorkingDirectory=$dir
    $si.UseShellExecute=$false
    $si.CreateNoWindow=$true
    $si.RedirectStandardInput=$true
    $si.RedirectStandardOutput=$true
    $si.RedirectStandardError=$true
    $si.StandardOutputEncoding=$Utf8
    $si.StandardErrorEncoding=$Utf8
    $si.Arguments=$arguments -join ' '
    $p=[Diagnostics.Process]::Start($si)
    $out=$p.StandardOutput.ReadToEndAsync()
    $err=$p.StandardError.ReadToEndAsync()
    try{
        if($sql){$b=$Utf8.GetBytes($sql);$p.StandardInput.BaseStream.Write($b,0,$b.Length)}
    }finally{$p.StandardInput.Close()}
    $p.WaitForExit()
    $msg=$err.Result
    if($p.ExitCode -ne 0){
        # SQL 语法错误可能回显密码片段，不打印完整错误文本。
        $code=[regex]::Match($msg,'(?:ERROR|Error)\s+\d+').Value
        throw "MySQL 命令失败 $code，退出码 $($p.ExitCode)。请检查账号权限、连接、新库条件及文件版本。"
    }
    return $out.Result.Trim()
}
function With-Db([string]$defaults,[string]$user,[int]$port,[scriptblock]$job){
    $work=Join-Path ([IO.Path]::GetTempPath()) ('campus-db-'+[guid]::NewGuid().ToString('N'))
    [IO.Directory]::CreateDirectory($work) | Out-Null
    try{
        $cnf=Join-Path $work 'client.cnf'
        if($defaults){Copy-Item -LiteralPath $defaults -Destination $cnf}
        else{
            if($user -notmatch '^[A-Za-z0-9_]+$'){throw '无效数据库用户名'}
            $secure=Read-Host "本地 MySQL $user 的密码" -AsSecureString
            $pass=([Net.NetworkCredential]::new('',$secure)).Password.Replace('\','\\').Replace('"','\"')
            [IO.File]::WriteAllLines($cnf,@('[client]',"user=$user",'host=127.0.0.1','protocol=TCP',"port=$port",('password="'+$pass+'"')),$Utf8)
        }
        & $job $work
    }finally{
        foreach($name in @('client.cnf','dump.sql')){$path=Join-Path $work $name;if(Test-Path -LiteralPath $path){[IO.File]::Delete($path)}}
        [IO.Directory]::Delete($work)
    }
}
function Sql([string]$dir,[string]$query){
    return Db-Run (Find-Tool 'mysql') @('--defaults-extra-file=client.cnf','--default-character-set=utf8mb4','--batch','--skip-column-names') $query $dir
}
function Read-Sql([string]$name){return [IO.File]::ReadAllText((Join-Path $ProjectRoot "database/$name"),$Utf8)}
function Prepare-New([string]$dir){
    $version=Sql $dir 'SELECT VERSION();'
    if($version -match 'MariaDB' -or [version](($version -split '-')[0]) -lt [version]'8.0.19'){throw "需要 MySQL 8.0.19 或以上。当前 $version"}
    $exists=Sql $dir "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name='campus_activity';"
    if($exists -ne '0'){throw 'campus_activity 已存在，已停止。请使用空实例或查看 migrations。'}
    $exists=Sql $dir "SELECT COUNT(*) FROM mysql.user WHERE User IN ('campus_app','campus_report') AND Host='localhost';"
    if($exists -ne '0'){throw '专用账号名已存在，已停止，以免改变现有账号。'}
    if(Test-Path -LiteralPath (Join-Path $ProjectRoot 'config/local.env')){throw '此目录已有私有配置，请使用新的运行包副本。'}
}
function New-LocalConfig([string]$dir,[int]$port,[string]$public,[string]$admin){
    $uri=$null
    if(![uri]::TryCreate($public,'Absolute',[ref]$uri) -or $uri.Scheme -notin @('http','https') -or $public -match '[\r\n]' -or $admin -notmatch '^[a-zA-Z0-9_]{1,50}$'){throw '公开地址或管理员名无效'}
    $app=New-Secret
    $report=New-Secret
    # 先保存私有口令，即使后续授权中断也能由 DBA 修复。
    $lines=@("DB_PORT=$port",'DB_USER=campus_app',"DB_PASSWORD=$app","DEMO_ADMIN_NAME=$admin",('DEMO_ADMIN_PASSWORD='+(New-Secret)),('CHECKIN_SECRET='+(New-Secret)),"PUBLIC_BASE_URL=$public","REPORT_PASSWORD=$report")
    [IO.File]::WriteAllLines((Join-Path $ProjectRoot 'config/local.env'),$lines,$Utf8)
    Sql $dir ((Read-Sql '04_accounts.template.sql').Replace('__APP_SECRET__',$app).Replace('__REPORT_SECRET__',$report))
}
