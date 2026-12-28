param([int]$Port=0,[string]$User='root',[string]$DefaultsFile)
. "$PSScriptRoot/common.ps1"
if(!$Port){Load-Local;$Port=[int]$env:DB_PORT}
With-Db $DefaultsFile $User $Port {param($dir)
    if((Sql $dir 'SELECT COUNT(*) FROM campus_activity.sys_admin WHERE status=1 AND deleted_at IS NULL;') -eq '0'){throw '请先启动一次系统以初始化管理员。'}
    Sql $dir (Read-Sql '02_demo_data.sql')
}
