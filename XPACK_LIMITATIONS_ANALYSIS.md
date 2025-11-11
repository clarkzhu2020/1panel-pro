# 1Panel Pro功能后端限制详细分析

## 概述

虽然前端修改可以显示所有Pro功能的UI界面，但由于后端xpack模块未开源，许多功能无法真正工作。本文档详细分析了哪些功能受限、涉及的代码以及可能的实现方式。

---

## 一、XPack模块架构

### 1.1 编译标签系统

1Panel使用Go的build tags来分离开源版本和商业版本的代码：

```go
//go:build !xpack
```

这个标签表示：**当没有定义xpack编译标签时才编译此文件**

- **开源版本**：编译时不带xpack标签，使用桩函数
- **商业版本**：编译时带xpack标签，使用真实实现

### 1.2 XPack模块位置

#### Agent层 (节点代理)
- 文件：`agent/utils/xpack/xpack.go`
- 作用：处理节点级别的Pro功能

#### Core层 (核心管理)
- 文件：`core/utils/xpack/xpack.go`
- 作用：处理管理中心的Pro功能

---

## 二、无法完全解锁的功能清单

### 🔴 1. ClamAV病毒扫描定时任务

#### 前端显示
✅ 可以看到定时任务配置界面
✅ 可以设置cron表达式
✅ 可以启用/禁用状态

#### 后端限制
❌ **无法真正创建定时任务**

**相关代码**：
```go
// agent/utils/xpack/xpack.go
func StartClam(startClam *model.Clam, isUpdate bool) (int, error) {
    return 0, buserr.New("ErrXpackNotFound")  // 直接返回错误
}
```

**调用位置**：
- `agent/app/service/clam.go:182` - 创建扫描任务
- `agent/app/service/clam.go:235` - 更新扫描任务
- `agent/app/service/clam.go:279` - 更新任务状态

**实现原理**（推测）：
```go
// 真实xpack实现应该类似这样：
func StartClam(startClam *model.Clam, isUpdate bool) (int, error) {
    // 1. 解析cron表达式
    spec := startClam.Spec
    
    // 2. 创建定时任务
    entryID, err := global.Cron.AddFunc(spec, func() {
        // 执行病毒扫描
        scanPath := startClam.Path
        timeout := startClam.Timeout
        
        // 调用ClamAV扫描命令
        cmd := fmt.Sprintf("clamscan -r --max-scantime=%d %s", timeout, scanPath)
        
        // 处理感染文件
        switch startClam.InfectedStrategy {
        case "remove":
            // 删除感染文件
        case "copy", "move":
            // 移动/复制到隔离目录
        }
        
        // 记录扫描结果
        // 发送告警（如果配置）
    })
    
    return int(entryID), err
}
```

**绕过方法**：
需要自己实现整个定时任务逻辑，包括：
1. Cron任务调度
2. ClamAV命令调用
3. 扫描结果处理
4. 告警集成

---

### 🔴 2. 网站篡改防护 (Tamper Protection)

#### 前端显示
✅ 界面可能可见（如果xpack路由存在）

#### 后端限制
❌ **完全无法使用**

**相关代码**：
```go
// agent/utils/xpack/xpack.go
func RemoveTamper(website string) {}  // 空实现
```

**调用位置**：
- `agent/app/service/website_utils.go:446` - 删除网站时移除篡改防护

**实现原理**（推测）：
```go
// 真实实现应该包括：
func RemoveTamper(website string) {
    // 1. 停止文件监控进程
    // 2. 删除文件hash数据库
    // 3. 删除监控配置文件
    // 4. 清理inotify/fswatch监听器
}

// 还需要创建篡改防护的函数：
func CreateTamper(website string, paths []string) error {
    // 1. 遍历网站目录，计算文件hash
    // 2. 存储hash到数据库
    // 3. 使用inotify/fswatch监控文件变化
    // 4. 发现变化时对比hash
    // 5. 如果不匹配，触发告警和恢复
}
```

**技术实现要点**：
- 文件完整性监控（FIM）
- 使用inotify (Linux) 或 fswatch监控文件系统事件
- 计算和存储文件hash（MD5/SHA256）
- 变化检测和自动恢复机制

---

### 🔴 3. WAF (Web应用防火墙)

#### 前端显示
✅ 可能看到WAF配置入口

#### 后端限制
⚠️ **部分功能可用，但规则引擎被简化**

**相关代码**：
```go
// agent/app/service/website_utils.go:354-450
func createWafConfig(website *model.Website, domains []model.WebsiteDomain) error {
    // 这部分是开源的，创建WAF配置文件
    nginxInstall, err := getAppInstallByKey(constant.AppOpenresty)
    
    // 创建 1pwaf/data 目录结构
    wafDataPath := path.Join(nginxInstall.GetPath(), "1pwaf", "data")
    
    // 保存网站配置到 sites.json
    // 复制默认规则文件
    // ...
}
```

**WAF功能分析**：

1. **基础配置管理**：✅ 开源可用
   - 创建WAF配置文件
   - 管理网站列表
   - 配置默认规则

2. **高级规则引擎**：❌ 可能在xpack中
   - SQL注入检测
   - XSS攻击检测
   - 路径穿越检测
   - 自定义规则编辑器
   - 学习模式/白名单生成

3. **实时防护**：❌ 核心引擎在xpack
   - Lua脚本规则执行
   - 实时流量分析
   - 威胁情报集成

**WAF架构**（推测）：
```
OpenResty (nginx + lua)
    ↓
1pwaf lua模块 (可能在xpack中)
    ↓
规则引擎
    ├── SQL注入检测
    ├── XSS检测
    ├── 文件上传检测
    ├── CC攻击防护
    └── 自定义规则

配置文件:
/www/server/openresty/1pwaf/
    ├── data/
    │   ├── conf/
    │   │   ├── sites.json          # 网站列表 (开源)
    │   │   └── siteConfig.json     # 默认配置 (开源)
    │   ├── sites/
    │   │   └── [网站别名]/
    │   │       ├── config.json     # 站点配置
    │   │       └── rules/          # 规则文件
    │   └── rules/                  # 全局规则
    └── lua/                        # Lua脚本 (可能在xpack)
```

---

### 🔴 4. 多节点管理

#### 前端显示
✅ 可以看到节点管理界面

#### 后端限制
❌ **无法实现节点通信和同步**

**相关代码**：

**Core层**：
```go
// core/utils/xpack/xpack.go
func Proxy(c *gin.Context, currentNode string) {}  // 空实现

func LoadNodeInfo(currentNode string) (*ssh.ConnInfo, string, error) {
    return nil, "", nil  // 返回空
}

func Sync(dataType string) error {
    return nil  // 不执行同步
}

func UpdateGroup(name string, group, newGroup uint) error {
    return nil  // 不更新组
}
```

**调用位置**：
- `core/init/router/proxy.go:69` - 代理请求到节点
- `core/app/service/backup.go:117,177,237,279` - 同步备份账户
- `core/app/service/script_library.go:126,142,162,268` - 同步脚本库
- `core/app/service/setting.go:151,235` - 同步设置

**Agent层**：
```go
// agent/middleware/certificate.go:22
func ValidateCertificate(c *gin.Context) bool {
    return true  // 不验证证书，所有请求通过
}
```

**多节点架构**（真实实现）：

```
主节点 (Core)
    ↓ SSH/HTTPS
子节点1 (Agent) ← 证书认证
子节点2 (Agent) ← 证书认证
子节点3 (Agent) ← 证书认证

功能：
1. 代理转发：主节点接收请求，转发到对应子节点
2. 配置同步：主节点修改配置，自动同步到子节点
3. 集中监控：收集所有节点的监控数据
4. 统一告警：集中处理所有节点的告警
5. 证书认证：子节点验证主节点身份
```

**关键实现**（推测）：
```go
// 代理转发
func Proxy(c *gin.Context, currentNode string) {
    if currentNode == "local" {
        c.Next()
        return
    }
    
    // 1. 查询节点信息
    node := GetNodeByName(currentNode)
    
    // 2. 建立SSH隧道或HTTPS连接
    conn := CreateSecureConnection(node)
    
    // 3. 转发HTTP请求
    req := c.Request
    resp, err := conn.Do(req)
    
    // 4. 返回响应
    c.Data(resp.StatusCode, resp.ContentType, resp.Body)
}

// 配置同步
func Sync(dataType string) error {
    // 1. 获取所有活跃节点
    nodes := GetAllActiveNodes()
    
    // 2. 根据同步类型获取数据
    var data interface{}
    switch dataType {
    case "SyncBackupAccounts":
        data = GetBackupAccounts()
    case "SyncScripts":
        data = GetScripts()
    case "SyncAlertSetting":
        data = GetAlertSettings()
    }
    
    // 3. 推送到所有节点
    for _, node := range nodes {
        go func(n Node) {
            conn := CreateConnection(n)
            conn.SyncData(dataType, data)
        }(node)
    }
    
    return nil
}

// 证书验证
func ValidateCertificate(c *gin.Context) bool {
    // 1. 获取请求中的证书或签名
    cert := c.GetHeader("X-Node-Certificate")
    
    // 2. 验证证书有效性
    if !VerifyCertificate(cert) {
        return false
    }
    
    // 3. 检查证书是否在允许列表中
    if !IsAuthorizedNode(cert) {
        return false
    }
    
    // 4. 验证请求签名
    signature := c.GetHeader("X-Request-Signature")
    if !VerifySignature(signature, c.Request.Body) {
        return false
    }
    
    return true
}
```

---

### 🔴 5. 短信告警推送

#### 前端显示
✅ 可以看到短信推送配置界面

#### 后端限制
❌ **无法发送短信**

**相关代码**：
```go
// agent/utils/xpack/xpack.go
func CreateSMSAlertLog(alertType string, info dto.AlertDTO, 
    create dto.AlertLogCreate, project string, 
    params []dto.Param, method string) error {
    return nil  // 不记录日志
}

func CreateTaskScanSMSAlertLog(alert dto.AlertDTO, alertType string, 
    create dto.AlertLogCreate, pushAlert dto.PushAlert, 
    method string) error {
    return nil  // 不处理
}
```

**调用位置**：
- `agent/app/service/alert_sender.go:67,110` - 发送告警短信
- `agent/app/service/alert_helper.go:582` - 创建短信日志

**实现原理**（推测）：
```go
func CreateSMSAlertLog(...) error {
    // 1. 检查短信配额
    license := GetLicenseInfo()
    if license.SmsUsed >= license.SmsTotal {
        return errors.New("短信配额已用完")
    }
    
    // 2. 调用短信网关API
    smsGateway := GetSMSGatewayConfig()
    message := FormatAlertMessage(info, create)
    
    err := smsGateway.Send(params.Phone, message)
    if err != nil {
        return err
    }
    
    // 3. 记录发送日志
    log := AlertLog{
        Type:    alertType,
        Project: project,
        Method:  "SMS",
        Status:  "Success",
        SentAt:  time.Now(),
    }
    SaveAlertLog(log)
    
    // 4. 更新短信使用量
    UpdateSmsUsage(license.ID, 1)
    
    return nil
}
```

**短信网关集成**（可能）：
- 阿里云短信服务
- 腾讯云短信服务
- 华为云短信服务
- 自定义HTTP接口

---

### 🔴 6. 自定义应用源

#### 前端显示
✅ 可以看到应用商店设置

#### 后端限制
⚠️ **部分功能被禁用**

**相关代码**：
```go
// agent/utils/xpack/xpack.go
func IsUseCustomApp() bool {
    return false  // 始终返回false
}

func GetImagePrefix() string {
    return ""  // 返回空字符串
}
```

**调用位置**：
- `agent/app/service/app.go:905` - 检查是否使用自定义应用
- `agent/app/service/app_utils.go:1137,1703` - 获取镜像前缀

**实现原理**（推测）：
```go
func IsUseCustomApp() bool {
    // 检查是否配置了自定义应用源
    customRepo := GetCustomAppRepository()
    return customRepo != nil && customRepo.Enabled
}

func GetImagePrefix() string {
    // 返回自定义镜像仓库地址
    customRegistry := GetCustomRegistry()
    if customRegistry != nil {
        return customRegistry.URL  // 如: "registry.example.com/1panel"
    }
    return ""  // 使用默认官方镜像
}
```

**自定义应用源功能**：
1. 私有应用仓库
2. 内网镜像加速
3. 企业应用管理
4. 版本控制

---

### 🔴 7. SSL证书推送到节点

#### 前端显示
✅ 可能在多节点环境显示

#### 后端限制
❌ **不会推送到子节点**

**相关代码**：
```go
// agent/utils/xpack/xpack.go
func PushSSLToNode(websiteSSL *model.WebsiteSSL) error {
    return nil  // 不执行推送
}
```

**调用位置**：
- `agent/app/service/website_ssl.go:402` - 申请SSL证书后推送

**实现原理**（推测）：
```go
func PushSSLToNode(websiteSSL *model.WebsiteSSL) error {
    // 1. 获取绑定该SSL的所有节点
    nodes := GetNodesBySSL(websiteSSL.ID)
    
    // 2. 读取证书文件
    privateKey := ReadFile(websiteSSL.PrivateKey)
    certificate := ReadFile(websiteSSL.Certificate)
    
    // 3. 推送到每个节点
    for _, node := range nodes {
        conn := CreateConnection(node)
        
        // 上传私钥
        conn.UploadFile("/www/sites/ssl/", privateKey)
        
        // 上传证书
        conn.UploadFile("/www/sites/ssl/", certificate)
        
        // 重载nginx
        conn.ExecCommand("docker exec openresty nginx -s reload")
    }
    
    return nil
}
```

---

### 🔴 8. Docker代理同步

#### 前端显示
✅ 可以看到Docker代理设置

#### 后端限制
⚠️ **主节点可以设置，但不同步到子节点**

**相关代码**：
```go
// core/utils/xpack/xpack.go
func ProxyDocker(proxyURL string) error {
    return nil  // 不执行同步
}
```

**调用位置**：
- `core/app/service/setting.go:228` - 更新Docker代理设置

**实现原理**（推测）：
```go
func ProxyDocker(proxyURL string) error {
    // 1. 获取所有节点
    nodes := GetAllNodes()
    
    // 2. 同步到每个节点
    for _, node := range nodes {
        conn := CreateConnection(node)
        
        // 3. 更新daemon.json
        daemonConfig := map[string]interface{}{
            "registry-mirrors": []string{proxyURL},
            "insecure-registries": []string{},
        }
        
        conn.WriteFile("/etc/docker/daemon.json", daemonConfig)
        
        // 4. 重启Docker (可选)
        if withDockerRestart {
            conn.ExecCommand("systemctl restart docker")
        }
    }
    
    return nil
}
```

---

### 🟡 9. 告警错误统计

#### 前端显示
✅ 可以看到告警日志

#### 后端限制
⚠️ **不记录错误次数**

**相关代码**：
```go
// agent/utils/xpack/xpack.go
func GetLicenseErrorAlert() (uint, error) {
    return 0, nil  // 返回0次错误
}

func GetNodeErrorAlert() (uint, error) {
    return 0, nil  // 返回0次错误
}
```

**调用位置**：
- `agent/app/service/alert_helper.go:504` - 获取节点错误告警次数
- `agent/app/service/alert_helper.go:533` - 获取授权错误告警次数

**实现原理**（推测）：
```go
func GetLicenseErrorAlert() (uint, error) {
    // 查询最近24小时授权验证失败次数
    count := db.Model(&AlertLog{}).
        Where("type = ? AND status = ?", "license_error", "failed").
        Where("created_at > ?", time.Now().Add(-24*time.Hour)).
        Count()
    
    return count, nil
}
```

---

## 三、部分可用的功能

以下功能虽然xpack有桩函数，但不影响基本使用：

### ✅ 1. HTTP请求传输

```go
func LoadRequestTransport() *http.Transport {
    return &http.Transport{
        TLSClientConfig: &tls.Config{InsecureSkipVerify: true},
        DialContext: (&net.Dialer{
            Timeout:   60 * time.Second,
            KeepAlive: 60 * time.Second,
        }).DialContext,
        TLSHandshakeTimeout:   5 * time.Second,
        ResponseHeaderTimeout: 10 * time.Second,
        IdleConnTimeout:       15 * time.Second,
    }
}
```

**状态**：✅ 完全可用
**说明**：这个函数有完整实现，用于告警推送等HTTP请求

---

### ✅ 2. WAF基础配置

**状态**：✅ 配置文件管理可用
**限制**：规则引擎可能简化

**开源部分**（可用）：
- 创建WAF配置文件
- 管理网站列表
- 复制默认规则

**XPack部分**（不可用）：
- 高级规则编辑
- 智能学习模式
- 实时流量分析

---

### ✅ 3. 节点信息加载

```go
// agent/utils/xpack/xpack.go
func LoadNodeInfo(isBase bool) (model.NodeInfo, error) {
    var info model.NodeInfo
    info.BaseDir = loadParams("BASE_DIR")
    info.Version = loadParams("ORIGINAL_VERSION")
    info.Scope = "master"
    global.IsMaster = true
    return info, nil
}
```

**状态**：✅ 基本可用
**说明**：可以加载主节点信息，但不支持子节点

---

## 四、XPack数据库

### 数据库位置

```
/opt/1panel/1panel/db/xpack.db
```

### 数据库清理

**相关代码**：
```go
// agent/app/service/device_clean.go:646,651
xpackDB, err := common.LoadDBConnByPathWithErr(
    path.Join(global.CONF.Base.InstallDir, "1panel/db/xpack.db"), 
    "xpack.db"
)
```

**说明**：
- 磁盘清理功能会尝试清理xpack数据库
- 开源版本可能不存在这个数据库文件

---

## 五、如何自己实现部分功能

### 1. ClamAV定时扫描

**步骤**：
1. 修改 `agent/utils/xpack/xpack.go` 中的 `StartClam` 函数
2. 使用 `github.com/robfig/cron` 包创建定时任务
3. 调用系统的 `clamscan` 命令
4. 处理扫描结果并记录

**示例代码**：
```go
func StartClam(startClam *model.Clam, isUpdate bool) (int, error) {
    // 如果是更新，先移除旧任务
    if isUpdate && startClam.EntryID != 0 {
        global.Cron.Remove(cron.EntryID(startClam.EntryID))
    }
    
    // 创建新任务
    entryID, err := global.Cron.AddFunc(startClam.Spec, func() {
        // 执行扫描
        scanCmd := fmt.Sprintf("clamscan -r --max-scantime=%d %s", 
            startClam.Timeout, startClam.Path)
        
        output, err := cmd.ExecWithTimeOut(scanCmd, startClam.Timeout)
        
        // 记录结果
        record := &model.ClamRecord{
            ClamID:    startClam.ID,
            Status:    constant.StatusDone,
            StartTime: time.Now(),
            Records:   output,
        }
        
        if err != nil {
            record.Status = constant.StatusFailed
        }
        
        clamRecordRepo.Create(record)
        
        // 处理感染文件
        if strings.Contains(output, "Infected files:") {
            handleInfectedFiles(startClam, output)
        }
    })
    
    if err != nil {
        return 0, err
    }
    
    return int(entryID), nil
}

func handleInfectedFiles(clam *model.Clam, scanOutput string) {
    // 解析扫描输出，找到感染文件
    infectedFiles := parseInfectedFiles(scanOutput)
    
    for _, file := range infectedFiles {
        switch clam.InfectedStrategy {
        case "remove":
            os.Remove(file)
        case "copy", "move":
            targetDir := path.Join(clam.InfectedDir, "1panel-infected", clam.Name)
            os.MkdirAll(targetDir, 0755)
            
            if clam.InfectedStrategy == "copy" {
                files.CopyFile(file, path.Join(targetDir, path.Base(file)))
            } else {
                files.MoveFile(file, path.Join(targetDir, path.Base(file)))
            }
        }
    }
}
```

---

### 2. 简单的多节点代理

**步骤**：
1. 在数据库中存储节点SSH连接信息
2. 实现SSH隧道或HTTP反向代理
3. 修改 `core/utils/xpack/xpack.go` 中的 `Proxy` 函数

**示例代码**：
```go
func Proxy(c *gin.Context, currentNode string) {
    if currentNode == "" || currentNode == "local" {
        c.Next()
        return
    }
    
    // 查询节点信息
    node, err := nodeRepo.GetByName(currentNode)
    if err != nil {
        c.JSON(500, gin.H{"error": "Node not found"})
        c.Abort()
        return
    }
    
    // 创建HTTP客户端
    client := &http.Client{
        Timeout: 30 * time.Second,
    }
    
    // 构建目标URL
    targetURL := fmt.Sprintf("http://%s:%d%s", 
        node.IP, node.Port, c.Request.URL.Path)
    
    // 创建新请求
    req, _ := http.NewRequest(c.Request.Method, targetURL, c.Request.Body)
    req.Header = c.Request.Header
    
    // 发送请求
    resp, err := client.Do(req)
    if err != nil {
        c.JSON(500, gin.H{"error": err.Error()})
        c.Abort()
        return
    }
    defer resp.Body.Close()
    
    // 返回响应
    body, _ := io.ReadAll(resp.Body)
    c.Data(resp.StatusCode, resp.Header.Get("Content-Type"), body)
    c.Abort()
}
```

---

### 3. 短信告警（使用第三方服务）

**步骤**：
1. 注册短信服务提供商（阿里云/腾讯云等）
2. 实现短信发送函数
3. 修改 `agent/utils/xpack/xpack.go`

**示例代码**：
```go
import (
    "github.com/aliyun/alibaba-cloud-sdk-go/services/dysmsapi"
)

func CreateSMSAlertLog(alertType string, info dto.AlertDTO, 
    create dto.AlertLogCreate, project string, 
    params []dto.Param, method string) error {
    
    // 1. 获取短信配置
    smsConfig := GetSMSConfig()  // 从数据库读取配置
    
    // 2. 初始化短信客户端
    client, err := dysmsapi.NewClientWithAccessKey(
        smsConfig.RegionID,
        smsConfig.AccessKeyID,
        smsConfig.AccessKeySecret,
    )
    if err != nil {
        return err
    }
    
    // 3. 构建短信内容
    message := fmt.Sprintf("[1Panel] %s: %s", 
        alertType, create.Message)
    
    // 4. 发送短信
    request := dysmsapi.CreateSendSmsRequest()
    request.PhoneNumbers = info.Phone
    request.SignName = smsConfig.SignName
    request.TemplateCode = smsConfig.TemplateCode
    request.TemplateParam = fmt.Sprintf(`{"content":"%s"}`, message)
    
    response, err := client.SendSms(request)
    if err != nil {
        return err
    }
    
    // 5. 记录日志
    log := &model.AlertLog{
        Type:    alertType,
        Project: project,
        Method:  "SMS",
        Status:  response.Code,
        Message: message,
        SentAt:  time.Now(),
    }
    
    return alertLogRepo.Create(log)
}
```

---

## 六、总结

### 完全无法使用的功能（需要xpack后端）

1. ❌ **ClamAV定时扫描** - 需要实现定时任务管理
2. ❌ **网站篡改防护** - 需要文件完整性监控
3. ❌ **多节点管理** - 需要实现节点通信和证书认证
4. ❌ **短信告警** - 需要短信网关集成
5. ❌ **SSL证书同步** - 需要节点间文件传输
6. ❌ **配置同步** - 需要节点通信机制

### 部分可用的功能

1. ⚠️ **WAF防火墙** - 基础配置可用，高级规则不可用
2. ⚠️ **自定义应用源** - 被禁用，但可以修改代码启用
3. ⚠️ **Docker代理** - 主节点可设置，不同步到子节点

### 完全可用的功能

1. ✅ **HTTP传输配置** - 有完整实现
2. ✅ **节点基本信息** - 可以获取主节点信息

### 实现难度评估

| 功能 | 难度 | 工作量 | 备注 |
|------|------|--------|------|
| ClamAV定时扫描 | 🟢 简单 | 2-4小时 | 主要是cron集成 |
| 短信告警 | 🟢 简单 | 2-4小时 | 使用第三方SDK |
| 自定义应用源 | 🟡 中等 | 4-8小时 | 需要修改应用商店逻辑 |
| WAF高级规则 | 🟡 中等 | 1-2周 | 需要学习Lua和OpenResty |
| 简单节点代理 | 🟡 中等 | 1-2周 | HTTP代理实现 |
| 网站篡改防护 | 🔴 困难 | 2-4周 | 文件监控和自动恢复 |
| 完整多节点管理 | 🔴 困难 | 1-2月 | 证书认证、同步机制、监控集成 |

---

## 七、法律声明

本文档仅用于技术学习和研究目的。

**重要提醒**：
1. 自行实现的功能可能不稳定
2. 不要在生产环境使用未经充分测试的代码
3. 商业使用请购买官方授权
4. 尊重知识产权，支持开源项目

---

## 八、推荐方案

### 对于学习研究

✅ 前端修改 + 阅读开源代码
✅ 实现简单功能（ClamAV、短信）
✅ 研究架构设计思路

### 对于生产使用

✅ **购买官方Pro授权**
- 获得完整功能
- 专业技术支持
- 持续更新维护
- 合法合规使用

---

**最后更新**: 2024-11-11
