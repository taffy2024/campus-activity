param([string]$Listen='127.0.0.1',[switch]$ReuseBackend)
. "$PSScriptRoot/common.ps1"
Load-Local
$env:JAVA_HOME=Split-Path -Parent (Split-Path -Parent (Java-Exe))
$env:DEV_HOST=$Listen
$env:UPLOAD_DIR=Join-Path $ProjectRoot 'runtime/uploads'
$env:SPRING_PROFILES_ACTIVE='local'
$backend=Join-Path $ProjectRoot 'backend'
$backendPort=if($env:SERVER_PORT){[int]$env:SERVER_PORT}else{8080}
$api="http://127.0.0.1:$backendPort/api/public/types"
$job=$null
Push-Location -LiteralPath (Join-Path $ProjectRoot 'frontend')
try{
    if(!(Test-Path -LiteralPath 'node_modules')){& npm.cmd ci;if($LASTEXITCODE){throw 'npm ci 失败'}}
    if($ReuseBackend){
        $response=Invoke-RestMethod -Uri $api -TimeoutSec 6
        if($response.code -ne 0 -or !$response.data){throw '指定端口未返回活动类型字典。'}
    }else{
        $listeners=[Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners()
        if($listeners.Port -contains $backendPort){throw "后端端口 $backendPort 已被占用。如是本项目已有实例，可加 -ReuseBackend。"}
        $job=Start-Job -ArgumentList $backend -ScriptBlock {param($path) Set-Location -LiteralPath $path;& .\mvnw.cmd spring-boot:run;if($LASTEXITCODE){throw 'Maven 启动失败'}}
        Write-Host '等待 Java 后端与数据库就绪。首次构建可能需要下载依赖。'
        do{
            if($job.State -in @('Failed','Stopped','Completed')){Receive-Job $job;throw 'Java 后端提前退出。'}
            try{$response=Invoke-RestMethod -Uri $api -TimeoutSec 2}catch{$response=$null}
            if(!$response){Start-Sleep -Milliseconds 500}
        }until($response -and $response.code -eq 0)
    }
    & npm.cmd run dev
}finally{if($job){Stop-Job $job;Receive-Job $job;Remove-Job $job};Pop-Location}
