param([Parameter(Mandatory)][string]$PublicBaseUrl,[int]$Port=3306,[string]$User='root',[string]$DefaultsFile)
. "$PSScriptRoot/common.ps1"
With-Db $DefaultsFile $User $Port {param($dir)
    Prepare-New $dir
    Sql $dir (Read-Sql '01_init.sql')
    New-LocalConfig $dir $Port $PublicBaseUrl 'demo'
}
Write-Host '新库已建立，首次启动会用私有配置初始化管理员。'
