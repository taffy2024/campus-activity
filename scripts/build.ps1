param()
. "$PSScriptRoot/common.ps1"
Push-Location -LiteralPath (Join-Path $ProjectRoot 'frontend')
try{& npm.cmd ci --no-audit --no-fund;if($LASTEXITCODE){throw 'npm ci 失败'};& npm.cmd run build;if($LASTEXITCODE){throw 'Vue 构建失败'}}finally{Pop-Location}
Push-Location -LiteralPath (Join-Path $ProjectRoot 'backend')
try{$env:JAVA_HOME=Split-Path -Parent (Split-Path -Parent (Java-Exe)); & .\mvnw.cmd -B clean package;if($LASTEXITCODE){throw 'Maven 构建失败'}}finally{Pop-Location}
