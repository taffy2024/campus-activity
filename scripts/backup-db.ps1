param([string]$Destination,[int]$Port=0,[string]$User='root',[string]$DefaultsFile)
. "$PSScriptRoot/common.ps1"
if(Test-Path -LiteralPath (Join-Path $ProjectRoot 'config/local.env')){Load-Local}
if(!$Port){$Port=if($env:DB_PORT){[int]$env:DB_PORT}else{3306}}
if(!$Destination){$Destination=Join-Path $ProjectRoot ('backups/'+(Get-Date -Format yyyyMMdd-HHmmss))}
if(Test-Path -LiteralPath $Destination){throw '目标目录已存在，已停止以免覆盖。'}
[IO.Directory]::CreateDirectory($Destination)|Out-Null
With-Db $DefaultsFile $User $Port {param($dir)
    Db-Run (Find-Tool 'mysqldump') @('--defaults-extra-file=client.cnf','--default-character-set=utf8mb4','--single-transaction','--no-tablespaces','--routines','--triggers','--hex-blob','--set-gtid-purged=OFF','--result-file=dump.sql','campus_activity') '' $dir
    $dump=[IO.File]::ReadAllText((Join-Path $dir 'dump.sql'),$Utf8)
    # 仅移除对象定义行中的账户标识，不改 INSERT 业务文本。
    $dump=[regex]::Replace($dump,'(?m)^((?:/\*![0-9]+ |CREATE )[^;\r\n]*?)DEFINER=\x60[^\x60]*\x60@\x60[^\x60]*\x60\s*','$1')
    [IO.File]::WriteAllText((Join-Path $Destination 'backup.sql'),$dump,$Utf8)
}
$source=if($env:UPLOAD_DIR){$env:UPLOAD_DIR}elseif(Test-Path -LiteralPath (Join-Path $ProjectRoot 'campus-activity.jar')){'uploads'}else{'runtime/uploads'}
if(![IO.Path]::IsPathRooted($source)){$source=Join-Path $ProjectRoot $source}
if(Test-Path -LiteralPath $source){Copy-Item -LiteralPath $source -Destination (Join-Path $Destination 'uploads') -Recurse}
Write-Host "逻辑备份已保存至 $Destination"
