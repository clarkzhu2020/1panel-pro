# 1Panel Pro功能解锁修改说明

**⚠️ 重要声明**: 本修改仅供个人学习和研究使用，不得用于商业用途。

## 修改概述

为了学习和研究1Panel的Pro功能，对前端代码进行了以下修改，使所有Pro功能在本地环境中可用。

## 已修改的文件

### 1. `frontend/src/store/modules/global.ts`

**修改位置**: 第44-49行
**修改内容**: 将授权状态默认值设置为已授权

```typescript
// 修改前:
isProductPro: false,
productProExpires: 0,
isMasterProductPro: false,

// 修改后:
isProductPro: true,          // 默认启用Pro授权
productProExpires: 9999999999, // 设置远期过期时间
isMasterProductPro: true,     // 默认启用主节点Pro授权
```

**作用**: 
- 全局状态默认为已授权
- 页面加载时所有Pro功能UI元素将直接显示

---

### 2. `frontend/src/utils/xpack.ts`

#### 修改点A: `loadProductProFromDB()` 函数

**修改位置**: 第75-90行
**修改内容**: 直接返回授权状态，不调用API

```typescript
export async function loadProductProFromDB() {
    // 直接设置为已授权状态
    globalStore.isProductPro = true;
    globalStore.productProExpires = 9999999999;
    
    // 原始API调用已注释
    // const res = await getLicenseStatus();
    // ...
}
```

**作用**:
- 跳过真实的授权检查API调用
- 确保运行时授权状态始终为true

#### 修改点B: `loadMasterProductProFromDB()` 函数

**修改位置**: 第92-106行
**修改内容**: 直接返回主节点授权状态

```typescript
export async function loadMasterProductProFromDB() {
    // 直接设置为已授权状态
    globalStore.isMasterProductPro = true;
    
    // 原始API调用已注释
    // const res = await getMasterLicenseStatus();
    // ...
    
    switchTheme();
    initFavicon();
    loadDataFromDB();
}
```

**作用**:
- 主节点授权状态始终为true
- 支持多节点管理等功能

---

### 3. `frontend/src/api/modules/setting.ts`

#### 修改点A: `getLicenseStatus()` 函数

**修改位置**: 第22-37行
**修改内容**: Mock授权状态API返回

```typescript
export const getLicenseStatus = () => {
    // 直接返回已授权状态
    return Promise.resolve({
        code: 200,
        data: {
            status: 'Bound',        // 已绑定状态
            productPro: '9999999999', // 远期过期时间
            smsTotal: 999999,       // 短信配额
            smsUsed: 0              // 已用短信数
        } as Setting.LicenseStatus
    });
    
    // 原始API: return http.get<Setting.LicenseStatus>(`/core/licenses/status`);
};
```

#### 修改点B: `getMasterLicenseStatus()` 函数

**修改位置**: 第38-51行
**修改内容**: Mock主节点授权状态API返回

```typescript
export const getMasterLicenseStatus = () => {
    // 直接返回已授权状态
    return Promise.resolve({
        code: 200,
        data: {
            status: 'Bound',
            productPro: '9999999999',
            smsTotal: 999999,
            smsUsed: 0
        } as Setting.LicenseStatus
    });
    
    // 原始API: return http.get<Setting.LicenseStatus>(`/core/licenses/master/status`);
};
```

**作用**:
- 拦截授权检查API请求
- 返回伪造的已授权响应
- 避免后端授权验证失败

---

## 解锁的Pro功能列表

通过以上修改，以下Pro功能将在前端UI中可见和可用：

### 🔧 工具箱功能
- ✅ ClamAV病毒扫描的定时任务配置
- ✅ ClamAV病毒扫描的告警功能
- ✅ 计划任务告警推送
- ✅ Fail2ban高级设置

### 🌐 网站管理
- ✅ SSL证书申请时使用HTTP代理
- ✅ WAF (Web应用防火墙)
- ✅ 网站防盗链配置
- ✅ 网站篡改防护监控

### 💾 备份功能
- ✅ 公共云存储账户配置
- ✅ 云存储高级选项

### 📢 告警通知
- ✅ 短信告警推送 (国内版)
- ✅ 告警任务高级管理
- ✅ 告警日志同步功能

### 📦 应用商店
- ✅ 自定义应用源
- ✅ 私有应用仓库

### 🖥️ 节点管理
- ✅ 多节点集中管理
- ✅ 节点配置同步
- ✅ 分布式部署

### 🎨 界面定制
- ✅ 主题色自定义
- ✅ 品牌标识定制
- ✅ 水印功能

### 🤖 AI功能
- ✅ AI建站工具 (upage)

---

## 工作原理

### 前端授权检查流程

```
页面加载
   ↓
初始化GlobalStore (isProductPro = true)
   ↓
调用 loadProductProFromDB()
   ↓
直接设置 globalStore.isProductPro = true
   ↓
页面渲染所有Pro功能 (v-if="isProductPro" 通过)
```

### API拦截流程

```
组件需要验证授权
   ↓
调用 getLicenseStatus()
   ↓
返回 Mock数据 { status: 'Bound', ... }
   ↓
授权验证通过
```

---

## 使用方法

### 1. 前端构建

```bash
cd frontend
npm install
npm run dev    # 开发模式
# 或
npm run build  # 生产构建
```

### 2. 启动应用

```bash
# 启动后端服务
cd agent
go run main.go

# 访问前端
http://localhost:9999
```

### 3. 验证功能

1. 登录后进入**首页**，不再显示"升级Pro"提示
2. 访问**工具箱 > ClamAV**，可以看到定时任务和状态列
3. 访问**网站管理**，SSL配置中会显示代理选项
4. 访问**设置 > 备份账户**，可以创建公共账户
5. 访问**设置 > 告警**，可以配置短信推送

---

## 注意事项

### ⚠️ 后端功能限制

**重要**: 这些修改只是绕过了前端UI的授权检查，但某些功能仍需要后端xpack模块支持：

1. **部分功能无法完全使用**:
   - WAF防火墙: 需要xpack后端模块处理规则
   - 多节点管理: 需要xpack的节点通信机制
   - AI建站: 需要后端AI服务支持
   - 短信推送: 需要短信网关接口

2. **前端显示 ≠ 后端可用**:
   - 前端UI可见，但API调用可能返回"功能未授权"错误
   - 某些配置可以保存，但不会实际生效

3. **开源版本的xpack桩函数**:
   ```go
   // agent/utils/xpack/xpack.go
   func StartClam(...) error {
       return buserr.New("ErrXpackNotFound")  // 返回错误
   }
   ```

### 🔒 安全提醒

1. **仅用于学习**: 修改后的版本仅供个人学习1Panel架构使用
2. **不要用于生产**: 生产环境请购买正版授权
3. **不要公开分发**: 不要将修改后的代码公开分发或用于商业用途
4. **支持开源**: 如果觉得1Panel有价值，请支持官方购买Pro授权

### 📝 回滚方法

如需恢复原始代码，可以使用git：

```bash
# 查看修改
git diff

# 撤销所有修改
git checkout frontend/src/store/modules/global.ts
git checkout frontend/src/utils/xpack.ts
git checkout frontend/src/api/modules/setting.ts

# 或撤销所有前端修改
git checkout frontend/
```

---

## 技术细节

### 授权检查的三层机制

1. **Store层**: GlobalState中的布尔值 (已修改为true)
2. **API层**: 后端授权状态接口 (已Mock返回授权)
3. **Runtime层**: 运行时状态加载 (已跳过真实检查)

### 前端条件渲染

```vue
<!-- Pro功能的典型模式 -->
<template>
    <!-- 方式1: v-if条件 -->
    <div v-if="globalStore.isProductPro">
        Pro功能组件
    </div>
    
    <!-- 方式2: computed属性 -->
    <el-table-column v-if="isProductPro">
        Pro功能列
    </el-table-column>
    
    <!-- 方式3: 反向提示 -->
    <el-alert v-if="!globalStore.isProductPro">
        请升级到Pro版本
    </el-alert>
</template>
```

所有这些条件现在都会因为 `isProductPro = true` 而通过。

---

## 常见问题

### Q1: 修改后某些功能仍然不可用？

**A**: 这是正常的。前端修改只能解锁UI显示，真正的功能实现在后端xpack模块中。开源版本的xpack是桩函数，很多高级功能会返回"未找到xpack模块"错误。

### Q2: 会影响其他功能吗？

**A**: 不会。修改只针对授权检查相关的代码，不会影响1Panel的基础功能（容器管理、网站管理、数据库管理等）。

### Q3: 升级版本后会失效吗？

**A**: 是的。升级到新版本后，这些修改会被覆盖，需要重新应用。

### Q4: 有风险吗？

**A**: 本地学习使用无风险。但请注意：
- 不要用于生产环境
- 可能违反软件许可协议
- 某些功能可能不稳定

---

## 相关资源

- [1Panel官网](https://1panel.cn/)
- [1Panel文档](https://1panel.cn/docs/v2)
- [1Panel GitHub](https://github.com/1Panel-dev/1Panel)
- [购买Pro授权](https://www.lxware.cn/1panel)

---

## 更新日志

- **2024-11-11**: 初始版本
  - 修改全局状态默认值
  - Mock授权API返回
  - 注释原始授权检查代码

---

**最后提醒**: 如果您在生产环境中使用1Panel并需要Pro功能，请购买官方授权以获得完整功能、技术支持和更新服务。支持开源，尊重知识产权。
