param()
. "$PSScriptRoot/common.ps1"
Load-Local
$env:SPRING_PROFILES_ACTIVE='local'
Push-Location -LiteralPath $ProjectRoot
try{
    $jar='campus-activity.jar'
    if(!(Test-Path -LiteralPath $jar)){$jar='backend/target/campus-activity.jar'}
    if(!(Test-Path -LiteralPath $jar)){throw '缺少可执行 JAR，请先构建或使用完整运行包。'}
    if(!$env:UPLOAD_DIR){if($jar -eq 'campus-activity.jar'){$env:UPLOAD_DIR='uploads'}else{$env:UPLOAD_DIR='runtime/uploads'}}
    & (Java-Exe) '-Dfile.encoding=UTF-8' -jar $jar
    if($LASTEXITCODE){throw "Java 退出码 $LASTEXITCODE"}
}finally{Pop-Location}
