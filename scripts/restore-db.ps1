param([Parameter(Mandatory)][string]$Backup,[Parameter(Mandatory)][string]$PublicBaseUrl,[int]$Port=3306,[string]$User='root',[string]$DefaultsFile)
. "$PSScriptRoot/common.ps1"
$dump=Join-Path $Backup 'backup.sql'
if(!(Test-Path -LiteralPath $dump)){throw '备份目录缺少 backup.sql'}
$folder=if(Test-Path -LiteralPath (Join-Path $ProjectRoot 'campus-activity.jar')){'uploads'}else{'runtime/uploads'}
$src=Join-Path $Backup 'uploads'
$dest=Join-Path $ProjectRoot $folder
if((Test-Path -LiteralPath $dest) -and (Get-ChildItem -Force -LiteralPath $dest)){throw '上传目标目录非空，请使用新副本以免覆盖附件。'}
With-Db $DefaultsFile $User $Port {param($dir)
    Prepare-New $dir
    Sql $dir ('CREATE DATABASE campus_activity CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci; USE campus_activity;' + [Environment]::NewLine + [IO.File]::ReadAllText($dump,$Utf8))
    $admin='demo_'+[guid]::NewGuid().ToString('N').Substring(0,8)
    New-LocalConfig $dir $Port $PublicBaseUrl $admin
}
[IO.Directory]::CreateDirectory($dest)|Out-Null
if(Test-Path -LiteralPath $src){Get-ChildItem -LiteralPath $src -File | ForEach-Object {Copy-Item -LiteralPath $_.FullName -Destination $dest}}
Write-Host '恢复完成。旧管理员保留，用 config/local.env 的新演示账号登录。'
