# 高校学生活动全流程管理系统

从活动发布到现场签到，系统把管理员和参与者的操作串在同一场活动里。管理员可以编辑活动、设置报名截止时间和人数上限、查看签到看板。参与者可以通过活动链接查看详情、在线报名，在现场扫描动态二维码签到。

## 技术栈

| 模块 | 主要技术 |
| --- | --- |
| [前端](frontend/package.json) | Vue 3、Vue Router、Element Plus、Axios、Vite |
| [后端](backend/pom.xml) | Java 17、Spring Boot 3、Spring Security、MyBatis、ZXing |
| [数据库](database/) | MySQL 8.0.19 或更高版本 |

## 本地运行

在 Windows 的 PowerShell 中打开仓库根目录。准备 JDK 17、Node.js 22 或 24、npm、Maven 3.9 和 MySQL 客户端。首次构建需下载依赖。

### 1. 构建并运行单元测试

先构建前端，让 Maven 将静态资源一起打入后端 JAR。以下步骤无需初始化数据库。

```powershell
Set-Location frontend
npm.cmd ci --no-audit --no-fund
npm.cmd run build
Set-Location ../backend
mvn.cmd -B package
Set-Location ..
```

构建成功后会生成 `frontend/dist/index.html` 和 `backend/target/campus-activity.jar`。[签到单元测试](backend/src/test/java/campus/CheckinTokenTest.java)检查有效时间窗口的边界，以及签到凭证与活动、用途的绑定。

### 2. 首次初始化

请使用独立的本机 MySQL 测试实例。以下命令默认连接 3306 端口，需要建库和创建专用账号的权限。已有同名数据库、专用账号或本地配置时，请先核对现有环境，勿删除已有数据。

```powershell
.\scripts\init-db.ps1 -PublicBaseUrl 'http://127.0.0.1:8080'
```

脚本生成的 `config/local.env` 包含本地凭据，勿公开。字段说明见[配置示例](config/env.example)。

### 3. 启动服务

```powershell
$env:SERVER_ADDRESS = '127.0.0.1'
.\scripts\start-demo.ps1
```

打开 [本机登录页](http://127.0.0.1:8080/login)，使用本地配置中的管理员账号登录。首次启动完成后，如需样例，可在仓库根目录另开 PowerShell 运行 `.\scripts\seed-demo.ps1`。每次执行都会新增一组活动。

上述地址仅供本机访问。手机扫码联调需要另行配置手机可访问的服务地址和网络环境。

## 许可证

本项目自有代码和文档采用 [MIT 许可证](./LICENSE)。分发副本或实质性部分时，请保留版权声明和许可声明。

第三方内容沿用各自的许可。[Maven Wrapper 脚本](backend/mvnw)及其 [Windows 版本](backend/mvnw.cmd)按 [Apache License 2.0](https://www.apache.org/licenses/LICENSE-2.0) 提供。分发构建产物前，请按实际打包的依赖核对各自的许可和声明要求。
