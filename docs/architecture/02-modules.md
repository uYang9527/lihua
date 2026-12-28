# 02 模块划分与目录结构

## 1. 划分原则

1. **按「变化原因」切模块**，不按技术分层切。基础设施（响应、缓存、安全）与业务域（用户、角色）分开，业务域之间平级。
2. **模块即边界**：跨模块只能通过 `framework-*` 提供的门面接口或 Spring 事件，禁止跨模块注入 Mapper、直接读写对方表。
3. **依赖单向**：`admin → modules → framework-* → framework-core`，不允许反向或环。
4. **模块数量以「能独立说清职责」为准**：参考仓 14 个 base 模块里，`excel`/`doc`/`sensitive` 不足以支撑独立模块，合并；`captcha` 属安全域，并入。

## 2. 后端模块清单

| 模块 | 职责 | 依赖 | 对应旧模块 |
| --- | --- | --- | --- |
| `lihua-admin` | 启动类、装配、全部配置、打包 | 全部 | `lihua-admin` |
| `lihua-framework-core` | 统一响应/异常/错误码、`BaseEntity`/`BaseDTO`/`PageQuery`/`PageResult`、枚举、树工具、JSON、IP、TraceId、校验分组、领域事件基类、脱敏注解 | 无（仅第三方基础库） | `base-common` + `base-sensitive` |
| `lihua-framework-web` | MVC 配置、CORS、全局异常处理、请求日志、限流、防重提交、springdoc、XSS 过滤 | `core` | `base-web` + `base-doc` |
| `lihua-framework-data` | MyBatis-Plus 配置、审计字段自动填充、分页插件、逻辑删除、排序归一化、Excel 导入导出、Flyway 迁移 | `core` | `base-mybatis` + `base-excel` |
| `lihua-framework-cache` | Redisson/Caffeine 二级缓存、key 规范、缓存操作门面、缓存监控数据源 | `core` | `base-cache` |
| `lihua-framework-security` | JWT、会话、登录/登出、权限装配、`@PreAuthorize` 支持、密码策略、登录锁定、验证码 | `core`、`data`、`cache` | `base-security` + `base-captcha` |
| `lihua-framework-dict` | 字典缓存、`DictEnum` 解析、字典值校验 | `core`、`data`、`cache` | `base-dict` |
| `lihua-framework-log` | 操作日志/登录日志注解与 AOP、异步落库、日志查询支撑 | `core`、`data` | `base-log` |
| `lihua-framework-attachment` | 存储抽象（local/s3）、上传（普通/秒传/分片）、签名下载链接、附件业务绑定 | `core`、`data`、`cache` | `base-attachment` |
| `lihua-framework-ws` | WS 连接管理、握手鉴权、心跳、Redis pub/sub 广播、消息投递门面 | `core`、`cache`、`security` | `base-ws` + `lihua-websocket` |
| `lihua-module-system` | 认证接口、个人中心、工作台聚合、用户/角色/菜单/部门/岗位、字典管理、设置、公告（含定时发布）、附件管理、日志查询、多标签、版本发布 | 全部 `framework-*` | `biz/lihua-system` |
| `lihua-module-monitor` | 在线用户、缓存监控、服务监控 | `framework-core`、`cache`、`security` | `biz/lihua-monitor` |

模块数：1 + 9 + 2 = 12（旧：1 + 14 + 2 + 1 = 18）。定时任务管理保持 snail-job 外链，不设后端模块。

### 依赖矩阵

| 依赖方 \ 被依赖 | core | web | data | cache | security | dict | log | attach | ws | system | monitor |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| core | - | | | | | | | | | | |
| web | ✓ | - | | | | | | | | | |
| data | ✓ | | - | | | | | | | | |
| cache | ✓ | | | - | | | | | | | |
| security | ✓ | | ✓ | ✓ | - | | | | | | |
| dict | ✓ | | ✓ | ✓ | | - | | | | | |
| log | ✓ | | ✓ | | | | - | | | | |
| attachment | ✓ | | ✓ | ✓ | | | | - | | | |
| ws | ✓ | | | ✓ | ✓ | | | | - | | |
| system | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | - | |
| monitor | ✓ | | | ✓ | ✓ | | | | | | - |
| admin | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

规则：

- `framework-core` 不允许依赖任何其他自有模块（否则环）。
- `module-*` 之间**零 Maven 依赖**。平台数据（当前用户、部门、角色）经 `LoginUserContext` 获取；跨模块副作用走 Spring 事件（例如公告发布后 `module-system` 发布 `NoticePublishedEvent`，`framework-ws` 监听后推送）。
- 若某能力被两个业务模块同时需要（如「给用户发站内信」），下沉到 `framework-core` 的接口 + `module-system` 的实现，通过事件调用，而不是让两个模块互相依赖。

## 3. 后端目录结构

```text
lihua-next/
├── pom.xml                                  # 父 POM：版本收口、模块聚合、编译插件
├── lihua-admin/
│   ├── pom.xml
│   └── src/main/
│       ├── java/com/lihua/LiHuaApplication.java
│       └── resources/
│           ├── application.yml              # 公共配置
│           ├── application-dev.yml          # 本地：MySQL/Redis/MinIO 连接
│           ├── application-prod.yml         # 生产：全部走环境变量
│           └── banner.txt
├── lihua-framework/
│   ├── pom.xml
│   ├── lihua-framework-core/
│   │   └── src/main/java/com/lihua/framework/core/
│   │       ├── model/                       # ResponseModel、PageQuery、PageResult、BaseEntity、BaseDTO
│   │       ├── exception/                   # BaseException、BizException、ErrorCode
│   │       ├── enums/                       # ResultCode、DictEnum、ClientType、SysStatus
│   │       ├── validation/                  # CreateGroup、UpdateGroup、QueryGroup
│   │       ├── event/                       # 领域事件基类
│   │       ├── sensitive/                   # @Sensitive + 脱敏序列化
│   │       └── utils/                       # tree/date/json/ip/trace/collection/url
│   ├── lihua-framework-web/
│   │   └── src/main/java/com/lihua/framework/web/
│   │       ├── config/                      # WebMvc、Cors、Jackson、OpenAPI
│   │       ├── exception/                   # GlobalExceptionHandler
│   │       ├── filter/                      # TraceIdFilter、XssFilter
│   │       ├── annotation/                  # @RateLimit、@PreventDuplicateSubmit
│   │       └── aspect/                      # 限流/防重切面
│   ├── lihua-framework-data/
│   │   └── src/main/java/com/lihua/framework/data/
│   │       ├── config/                      # MyBatisPlusConfig（分页、乐观锁、审计填充）
│   │       ├── handler/                     # AuditMetaObjectHandler
│   │       └── excel/                       # Excel 导入导出模板与异常
│   ├── lihua-framework-cache/
│   │   └── src/main/java/com/lihua/framework/cache/
│   │       ├── config/                      # Redisson、Caffeine
│   │       ├── CacheKeys.java               # key 前缀常量与构造方法
│   │       └── service/                     # CacheService（get/put/evict/batch）
│   ├── lihua-framework-security/
│   │   └── src/main/java/com/lihua/framework/security/
│   │       ├── config/                      # SecurityConfig、PasswordPolicy
│   │       ├── filter/                      # JwtAuthenticationFilter
│   │       ├── handler/                     # 401/403/登出响应
│   │       ├── session/                     # LoginSession、SessionStore（Redis）
│   │       ├── model/                       # CurrentUser、CurrentDept、CurrentRole、AuthProfile
│   │       ├── context/                     # LoginUserContext
│   │       └── captcha/                     # tianai 适配
│   ├── lihua-framework-dict/
│   ├── lihua-framework-log/
│   ├── lihua-framework-attachment/
│   │   └── src/main/java/com/lihua/framework/attachment/
│   │       ├── storage/                     # StorageProvider、LocalStorage、S3Storage
│   │       ├── service/                     # 上传/分片/合并/签名
│   │       └── model/                       # UploadResult、ChunkSession
│   └── lihua-framework-ws/
├── lihua-modules/
│   ├── pom.xml
│   ├── lihua-module-system/
│   │   └── src/main/
│   │       ├── java/com/lihua/module/system/
│   │       │   ├── controller/              # Auth/Profile/User…；v1.1 新增 TodoController、FileController、DirectoryController
│   │       │   ├── service/ + service/impl/  # v1.1 新增 TodoService、FileService、DirectoryService
│   │       │   ├── mapper/
│   │       │   ├── entity/
│   │       │   ├── model/dto|vo/
│   │       │   ├── enums/
│   │       │   └── event/
│   │       └── resources/mapper/            # XML 放 resources，按模块分目录
│   ├── lihua-module-monitor/
│   └── (无 job 模块：任务菜单指向 snail-job 外链)
├── deploy/
│   ├── db/schema.sql                        # 建库脚本（见 04）
│   ├── docker/compose.yaml
│   ├── docker/server/Dockerfile
│   └── docker/client/nginx.conf
└── docs/architecture/                       # 本文档集
```

### 包与文件约定

- 根包固定 `com.lihua`（`@SpringBootApplication` 扫描 + `@MapperScan("com.lihua.**.mapper")`，不要改根包，否则装配失效）。
- 业务模块内固定分层：`controller → service(接口+impl) → mapper → entity`，出入参用 `model/dto`（入）与 `model/vo`（出），**Entity 不出现在 Controller 签名里**。
- Mapper XML 放 `src/main/resources/mapper/{module}/{Mapper}.xml`，配置 `mybatis-plus.mapper-locations=classpath*:mapper/**/*.xml`；接口与 XML 同名。
- 配置类只允许出现在 `lihua-admin` 或 `framework-*`；业务模块通过 `@ConfigurationProperties` 绑定 `application*.yml` 中的配置，不携带自己的 yml。
- 表归属：平台表前缀 `sys_`，业务扩展表用业务前缀；`module-*` 只操作自己的表。

## 4. 前端目录结构

```text
lihua-web/
├── .env.development                    # VITE_APP_BASE_API=/api/v1, VITE_APP_WS=/api/v1/ws
├── .env.production
├── vite.config.ts                      # 端口 90，/api 代理到 8085（ws: true，保留 Upgrade 头）
├── package.json                        # scripts: dev / build / gen:api
├── openapi.yaml -> ../lihua-next/docs/architecture/openapi.yaml   # 构建期读取（或拷贝一份）
└── src/
    ├── api/
    │   ├── request.ts                  # axios 实例 + 双通道错误归一 + token 注入
    │   ├── generated/schema.d.ts       # openapi-typescript 生成，只读
    │   ├── system/
    │   │   ├── auth.ts  profile.ts  dashboard.ts  user.ts  role.ts  menu.ts
    │   │   ├── dept.ts  post.ts  dict.ts  notice.ts
    │   │   └── attachment.ts  log.ts  setting.ts  view-tab.ts
    │   └── monitor/
    │       ├── logged-user.ts  cache.ts  server.ts
    ├── components/                     # 通用业务组件（dict-tag、user-select、attachment-upload、lock-screen…）
    │                                   # v1.1 新增 search-palette、column-setting、member-card、todo-drawer
    ├── composables/                    # useTable、usePermission、useDict、useDownload
    ├── directives/
    │   └── perm.ts                     # v-perm="'system:user:create'"
    ├── layout/                         # 侧边栏、顶栏、多标签、内容区
    ├── router/
    │   ├── index.ts                    # 静态路由（登录、工作台、错误页）
    │   ├── static-routes.ts
    │   ├── dynamic.ts                  # 后端 routers → RouteRecordRaw
    │   └── guards.ts                   # 登录态、权限、标题、进度条
    ├── stores/
    │   ├── user.ts  permission.ts  dict.ts
    │   ├── theme.ts  view-tabs.ts  setting.ts
    ├── styles/                         # 变量、重置、UnoCSS 快捷类
    ├── utils/
    │   ├── download.ts  validate.ts  web-socket.ts  tree.ts
    ├── views/
    │   ├── login/
    │   ├── dashboard/                  # 运营工作台（替代旧技术栈卡片首页）
    │   ├── system/{user,role,menu,dept,post,dict,notice,attachment,log,setting,profile}/
    │   ├── todos/  files/  members/      # v1.1 我的待办、共享文件、成员
    │   ├── monitor/{logged-user,cache,server}/
    │   └── error/
    ├── App.vue
    └── main.ts
```

### 前端依赖规则

| 层 | 可依赖 | 禁止 |
| --- | --- | --- |
| `views` | `components`、`stores`、`composables`、`api`、`utils` | 直接使用 axios；直接读写 localStorage 业务键 |
| `components` | `composables`、`utils`、`stores`（只读） | 直接发业务请求（除纯展示组件的上传/下载封装） |
| `stores` | `api`、`utils` | 依赖 `views`/`components` |
| `api` | `request`、`generated` | 依赖 `stores`（避免循环：token 由 `request` 从 `utils/token` 读取） |
| `router` | `stores`、`layout`、`views` | 依赖具体业务组件内部状态 |

约定：

- `src/api/generated/schema.d.ts` 由 `npm run gen:api` 生成，**禁止手改**；业务 api 文件从 `components['schemas']` 取类型。
- 页面不写 `if (code === 401)`，统一由 `request.ts` 的 `normalizeError()` 处理；校验失败时 `data` 本身是 `[{field,message}]`，由 `normalizeError()` 转成表单字段提示（兼容 `data.errors` 兜底）。
- 权限判断只用 `v-perm` / `usePermission().has()`，权限字符串必须与后端 `@PreAuthorize` 完全一致（见 03 文档第 6 节）。
- 每个域一个 api 文件、一个 views 目录；跨域组合逻辑放 `composables`，不新建「万能 api」。
- `theme` store 以 `GET /profile` 返回的 `theme`（`{mode,colorPrimary}`）初始化；`PUT /profile/theme` 只负责持久化，不再单独查询主题；旧值 `{dark,primaryColor}` 由服务端归一化，前端不写兼容分支。
- WS 断线由 `useWebSocket` 指数退避重连（1s→30s），重连成功后主动拉 `profile` 与未读数补齐状态；服务端不补发历史消息，前端不实现离线消息队列。

## 5. 旧仓 → 新仓模块映射

| 旧模块/目录 | 新位置 | 处理方式 |
| --- | --- | --- |
| `lihua-base-common` | `framework-core` | 沿用工具与响应模型，重写错误码 |
| `lihua-base-sensitive` | `framework-core/sensitive` | 合并 |
| `lihua-base-web` | `framework-web` | 合并，全局异常重写 |
| `lihua-base-doc` | `framework-web/config/OpenAPI` | 合并 |
| `lihua-base-mybatis` | `framework-data` | 合并，补 `BaseEntity`/`PageQuery` |
| `lihua-base-excel` | `framework-data/excel` | 合并 |
| `lihua-base-cache` | `framework-cache` | 沿用，补 key 规范 |
| `lihua-base-security` | `framework-security` | 重写权限装配与吊销 |
| `lihua-base-captcha` | `framework-security/captcha` | 合并 |
| `lihua-base-dict` | `framework-dict` | 沿用 |
| `lihua-base-log` | `framework-log` | 沿用 |
| `lihua-base-attachment` | `framework-attachment` | 重写存储抽象 |
| `lihua-base-ws` + `lihua-websocket` | `framework-ws` | 合并，连接层与消息面同模块 |
| `lihua-base-job` | 移除 | 保持 snail-job 外链，不建后端模块；公告到点发布等内部定时放进 `module-system/schedule` |
| `lihua-biz/lihua-system` | `module-system` | 沿用领域模型，接口 REST 化 |
| `lihua-biz/lihua-monitor` | `module-monitor` | 沿用 |
| `lihua-web/src/api/**/type/*.ts` | `src/api/generated` | 删除手写类型，改生成 |
| `lihua-web/src/stores` | 同名 | 保留 6 个 store，职责不变 |
| `lihua-web/src/views` | 同名 | 按新接口重写调用 |

## 6. 新功能落位决策树

1. 是横切能力（缓存、日志、安全、附件、WS、Excel）？→ 在 `lihua-framework-*` 对应模块扩展，不新建模块。
2. 是平台自身业务（用户、角色、菜单、公告…）？→ `lihua-module-system`。
3. 是监控/运维视角？→ `lihua-module-monitor`。
4. 是调度相关？→ 业务任务配置到 snail-job（外部系统，菜单外链）；平台内部定时放 `module-system/schedule`，不新建模块。
5. 是独立业务域（如工单、订单）？→ 新建 `lihua-module-{domain}`，只依赖 `framework-*`，在父 POM 与 `lihua-admin` 各登记一行。
6. 需要被两个以上业务模块使用？→ 接口下沉 `framework-core`，实现留在拥有数据的模块，用 Spring 事件或门面接口调用。
