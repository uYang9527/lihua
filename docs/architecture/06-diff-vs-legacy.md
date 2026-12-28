# 新一代后台管理系统（lihua-next）与 lihua / lihua-web 差异对照

> 核查时点：2026-12-28。代码基线：`lihua@ff9553a`、`lihua-web@ef211df`、`lihua-next/backend@ca6c824`、`lihua-next/web@5b38677`。
> 契约基线：`/home/trae/lihua-next/architecture/openapi.yaml` **v1.0.4**（`docs/architecture` 同步件）。
> 本文只陈述可核对的事实，每条结论均对应代码位置或契约章节；无法从代码确认的内容不作推断。

## 0. 阅读说明

- **旧系统**：`/workspace/lihua-tzlqdpu5`（后端，Maven 多模块，端口 8085）、`/workspace/lihua-web-82fiqbj4`（管理端，端口 90）。
- **新系统**：`/home/trae/lihua-next/backend`、`/home/trae/lihua-next/web`。
- 归类口径：**新增**（旧无新有）、**重构**（能力保留但模型/协议/实现改变）、**移除**（旧有新无或未实现）、**保持**（语义与边界基本不变）。
- 文中的 `文件:行号` 均相对各自仓库根目录；跨仓同名类以“旧/新”前缀区分。

## 1. 结论摘要

新系统不是旧仓的版本升级，而是**按契约重建的模块化单体**：保留 RBAC 数据模型、Vue/Pinia/Antdv 技术栈与端口约定，重做权限判定、响应/错误模型、令牌与会话、WebSocket、主题与类型链路，并主动收窄了移动端、App 版本、对象存储、组件示例等范围。

| 指标 | 旧（lihua / lihua-web） | 新（lihua-next / web） | 说明 |
| --- | --- | --- | --- |
| 后端 Maven 模块 | 18（1 admin + 14 base + 1 websocket + 2 biz） | 12（1 admin + 9 framework + 2 module） | 合并基础能力、删除空 job 模块 |
| Java 文件 | 324 | 167 | 代码面约减半 |
| Controller | 36 | 18 | 旧含 8 个 `/app` 移动端控制器 |
| 权限注解 | 37 个，全部 `hasRole('ROLE_admin')` | 100 个，50 个不同 `hasAuthority` | 由“管理员/非管理员”改为权限点 |
| 数据表 | 19 | 20 | 新增 `sys_notice_target` |
| 后端测试 | 0 | 3 个单测 | 主保障是 147 项冒烟脚本 |
| 前端页面（`src/views/**/*.vue`） | 111 | 21 | 旧含 14 个组件示例页 |
| 前端源码 | 167 vue / 34,488 行 | 31 vue / 18,215 行 | 统一按 `src` 统计 |
| 前端 API 类型 | 53 个手写 api/type 文件 | 18 个 api 文件 + 5,874 行生成类型 | `openapi-typescript` |
| 契约文件 | 无机器可读契约（仅注解与文档） | `openapi.yaml` 114 paths / 138 operations / 56 perms | 契约先行 |

## 2. 功能差异（按模块）

### 2.1 认证与账户

| 能力 | 旧实现 | 新实现 | 归类 | 理由与证据 |
| --- | --- | --- | --- | --- |
| 登录端点 | `POST /system/auth/login`，返回 token 字符串 | `POST /api/v1/auth/login`，返回 `{token,expiresIn,mustChangePassword}` | 重构 | 统一 `/api/v1` 前缀与 envelope；旧 `BaseSysAuthenticationController.java:40-58`，新 `AuthController.java:36-43` |
| 令牌语义 | JWT 只承载 Redis `cacheKey`，服务端只 `decode` 不验签、无过期声明 | JWT(HS256) 验签，`sub/jti/pv/exp`，会话仍以 Redis 为事实源 | 重构 | 旧 `JwtUtils.java:11-25`、`LoginUserManager.java:38-70`；新 `JwtService.java:30-75`、`JwtAuthenticationFilter.java:45-110` |
| 续期 | 距过期 < 阈值时刷新 Redis TTL，token 不变 | 剩余 < 15m 时响应头 `X-New-Token` 换新 token | 重构 | 旧 `LoginUserManager.java:60-84`；新 `JwtAuthenticationFilter.java:103-118`、`application.yml:64-65` |
| 权限刷新 | `POST /system/auth/reloadData` 仅重装缓存，返回空 | `POST /auth/reload` 返回最新 `AuthProfile`，前端无需重登 | 重构 | 旧 `SysAuthenticationController.java:20-28`；新 `AuthController.java:73-76` |
| 同账号登录上限 | `SameAccountLoginSetting` 生效，`checkSameAccount` 踢掉最早会话 | 配置键仍在种子中，**无消费代码** | 移除（未实现） | 旧 `SysAuthenticationServiceImpl.java:212-240`；新仅 `SettingService.java:30` 定义常量 |
| 验证码 | `tianai-captcha 1.5.6`，`CaptchaTypeEnum` 多类型 | 自绘滑块（Java2D），仅 `SLIDER` | 重构 | 旧 `pom.xml:29`、`lihua-base-captcha`；新 `CaptchaService.java:24-100` |
| 登录锁定/限流 | `LoginLockProperties` + 失败计数 | `lihua.security.login-lock` + `RateLimiter` | 保持（实现变） | 旧 `LoginLockProperties`；新 `application.yml:67-72`、`AuthService.java:93-99` |
| 锁屏/解锁 | 无 | `POST /auth/unlock` | 新增 | 原型 P0 需求；新 `AuthController.java:78-81` |
| 一次性令牌 | Redis `ONCE_TOKEN`，主要用于 WS 握手 | `X-Once-Token` 保护高风险操作（重置密码/删除角色）；WS 改用 JWT | 重构 | 旧 `WebSocketInterceptor.java:40-60`；新 `OnceTokenService`、`AuthController.java:68-71` |
| 自助注册 | 支持（`SignUpSetting`） | 支持，注册开关同源 | 保持 | 两侧均有 `RegisterRequest` 与 `/auth/register` |

### 2.2 RBAC 与权限

| 能力 | 旧实现 | 新实现 | 归类 | 理由与证据 |
| --- | --- | --- | --- | --- |
| 后端鉴权 | 37 处 `@PreAuthorize("hasRole('ROLE_admin')")`，只覆盖写接口；读接口无注解 | 100 处 `hasAuthority('<perms>')`，覆盖读与写，50 个不同权限点 | 重构 | 旧 `SysUserController.java`（`queryPage` 无注解）；新各 Controller，`SecurityConfig.java:60-75` |
| 权限清单 | `sys_menu.perms` 存在，但主要用于前端按钮显隐 | 契约冻结 56 个（MVP 51 + App 版本 5）；种子生成 MVP 51 个按钮权限 | 重构 | 契约 03 §5.1；新 `V1__init.sql:414-483`（51 个 perms） |
| 前端按钮权限 | `v-hasPermission`（数组，缺一即移除）+ `v-hasRole` | `v-perm`（单值/数组，`every` 判定） | 重构 | 旧 `src/directive/has-permission.ts`、`has-role.ts`；新 `src/directives/perm.ts:4-23` |
| 会话角色结构 | 返回角色集合（含菜单信息） | `ProfileRole`（id/name/code/status），不含 `menuIds` | 重构 | 契约 1.5-2；新 `AuthProfile`/`ProfileRole`、`03-api-contract.md` |
| 超级管理员 | 角色编码 `ROLE_admin` 特判 | `super_admin` 装配全量 perms，代码不写角色特判 | 重构 | 旧 `SysAuthenticationServiceImpl.java:254`；新契约 C1/C5、`PermissionAssembler` |
| 数据范围 | 无字段、无实现 | `sys_role.data_scope` 占位字段，**未参与查询** | 新增（扩展点） | 新 `V1__init.sql:99`；契约明确 v1.x 不做行级数据权限 |
| 角色授权 | 菜单授权 + 授权用户 | 同左，`Role.menuIds` 仅详情返回 | 保持 | 两侧均有 assign-menu/assign-user 端点 |

### 2.3 平台业务能力

| 模块 | 旧实现 | 新实现 | 归类 | 理由与证据 |
| --- | --- | --- | --- | --- |
| 工作台 | 首页前端拼装多个列表/统计接口 | `GET /dashboard/summary?trendDays=` 聚合统计卡片、趋势、最新公告、最近登录 | 新增 | 契约 C3；新 `DashboardController`/`DashboardService` |
| 用户 | `save` 单端点保存、String 主键、Fesod 注解导入导出 | REST 新增/编辑分离、Long 主键序列化为 string、POI 导入导出 | 重构 | 旧 `SysUserController.java`；新 `UserController.java`、`JsonUtils.java:24-42` |
| 角色/菜单/部门/岗位 | CRUD + 树 + 选项 | 同左，状态/显示改 `tinyint`，菜单类型 `directory/page/button/link` | 保持（模型规范化） | 新 `V1__init.sql`；契约 6.3–6.5 |
| 字典 | Redis + 本地缓存，`reload/cache` 手动刷新 | L1 Caffeine 60s + Redis 12h，写操作按 code 主动失效 | 重构 | 旧 `DictDataLoader`、`SysDictTypeController.java:70-75`；新 `DictCacheManager.java:20-70` |
| 通知公告（管理） | 状态 String `0/1/2`、`user_scope` 字符串；重复发布抛错；无定时发布 | `tinyint 0/1/2/3`；`sys_notice_target` 受众表；定时发布；重复发布/撤回 200 幂等；撤回可重发并保留已读 | 重构 | 旧 `SysNotice.java:34-49`、`SysNoticeServiceImpl.java:146-199`；新 `NoticeService.java:118-190`、契约 1.6 |
| 我的通知 | `list/star/read/unread` 基础能力 | 收件箱分页/筛选/已读/星标/未读数，撤回后自动消失 | 保持 + 增强 | 旧 `BaseSysNoticeController.java:38-60`；新 `InboxController` |
| 附件 | 本地 + 阿里云 OSS 策略、普通/分片/秒传 | 仅本地存储；普通/分片/秒传、MD5 复用、HMAC 签名短链、在线预览 | 重构（能力收窄） | 旧 `AliyunStorageStrategyImpl.java`、`LocalStorageStrategyImpl.java`；新 `AttachmentService.java:39-275`、`LocalStorageService` |
| 操作/登录日志 | `@Log` → 异步事件 → 落库；分页/详情/删除/清空/导出 | `@Log` AOP 同步落库；分页/详情/删除/清空/导出 | 重构 | 旧 `LogAspect`+`HandleRecodeLog.java:57-151`；新 `LogAspect.java:30-90` |
| 系统设置 | 7 个配置项，前端主题保存在 `sys_user.theme` | 同 7 项 + `group_code`；主题改存 `sys_setting.user_theme:{userId}` | 重构 | 旧 `SysProfileServiceImpl.java:214-223`、`lihua.sql:649`；新 `SettingService.java:145-235` |
| 导入导出 | 用户导入导出、部门/岗位导出；Fesod 支持下拉/批注 | 用户/部门/岗位导入导出；POI 手写表头，无下拉/批注 | 重构（增强范围、简化格式） | 旧 `SysUserController.java:105-132`；新 `ExcelSupport.java`、`UserService` |
| 多标签页 | `sys_view_tab` + 前端 localStorage 恢复 | 同左，profile 下发 `viewTabs` | 保持 | 两侧均有 `ViewTab` 模型与 `/system/view-tabs` |

### 2.4 运维、实时与外部系统

| 模块 | 旧实现 | 新实现 | 归类 | 理由与证据 |
| --- | --- | --- | --- | --- |
| 在线用户 | Redis 会话列表，强退删除会话 | 同源会话列表；强退**只删选中会话**，仅无其他会话才推 `FORCE_LOGOUT` + 4002 | 重构 | 旧 `LoginUserManager.java:96-160`；新 `LoggedUserService.java:36-60`、契约 1.6 |
| 缓存监控 | 前缀枚举分组 + key 详情/删除 | `lh:` 命名空间分组 + key 详情/删除 | 保持（键规范变） | 旧 `RedisKeyPrefixEnum`；新 `CacheKeys.java`、`MonitorController` |
| 服务监控 | CPU/内存/JVM/磁盘 | 同左 | 保持 | 旧 `MonitorServerController`；新 `ServerMonitorService` |
| WebSocket | `/ws-connect`，once-token + `clientId/clientType`，固定 2s×3 重试，无关闭码 | `/api/v1/ws?token=`，子协议 `lh.v1`，4001/4002/4003 关闭码，指数退避，跨实例 pub/sub | 重构 | 旧 `WebSocketConfig.java:25`、`WebSocketInterceptor.java`、`web-socket.ts:68-140`；新 `WsConfig`、`LhWebSocketHandler.java:30-50`、`RealtimePublisher.java:40-90`、`socket.ts` |
| 定时任务 | 外部 snail-job 菜单外链；`lihua-base-job` 仅有 pom、无源码 | 同左，删除空模块；公告/日志清理用 `@Scheduled` | 保持 | 旧 `lihua-base-job/pom.xml`；新 `application.yml:88-93`、`NoticeService` |
| App 版本 | 完整 CRUD/发布/下线 + App 端查询 | **无 Controller/Service/页面**，仅保留 `sys_app_version` 表 | 移除（未实现） | 旧 `SysAppVersionController.java`；新 README「未纳入本期」、`V1__init.sql:376` |
| 移动端 `/app/**` | 8 个 App 控制器（登录/公告/字典/设置/附件/用户/资料/版本） | 无 | 移除（范围外） | 旧 `lihua-biz/lihua-system/.../controller/app/` |
| 定时任务管理接口 | 无（外链） | 无（外链） | 保持 | `/monitor/job` 为前端外链，契约 6.10 |

## 3. 代码框架差异

### 3.1 模块划分

旧：`lihua-admin` + `lihua-base`（14 个能力模块）+ `lihua-websocket`（连接层）+ `lihua-biz`（`lihua-system`、`lihua-monitor`）。`lihua-system` 直接依赖 captcha/attachment/job/mybatis/excel/ws/sensitive 等 7 个模块。

新：`lihua-admin` + `lihua-framework`（9 个）+ `lihua-modules`（system、monitor）。`module-system` 依赖 9 个 framework，`module-monitor` 依赖 core/cache/security/log，**两个业务模块零互相依赖**（`lihua-modules/pom.xml`）。

| 旧模块 | 新归属 | 处理 |
| --- | --- | --- |
| `lihua-base-common`（响应/异常/工具） | `framework-core` | 合并重写：`ApiResponse`/`ErrorCode`/`PageQuery`/`BaseEntity`/`RealtimeEvent` |
| `lihua-base-web` | `framework-web` | 保留 CORS/TraceId/全局异常，补 Jackson 全局约定、springdoc |
| `lihua-base-mybatis` | `framework-data` | MyBatis-Plus + 审计填充 + Flyway，移除 dynamic-datasource |
| `lihua-base-cache` | `framework-cache` | Redisson + Caffeine 门面、限流计数；未迁移跨实例失效广播 |
| `lihua-base-security` | `framework-security` | JWT 验签、jti/pv、会话、锁定、一次性令牌、滑块验证码 |
| `lihua-base-dict` | `framework-dict` | 保留“缓存 + Loader SPI”，缓存策略改 L1/L2 |
| `lihua-base-log` | `framework-log` | 保留 `@Log`，由异步事件改为 AOP 同步落库 |
| `lihua-base-attachment` | `framework-attachment` | 保留存储抽象，仅实现 local |
| `lihua-base-ws` + `lihua-websocket` | `framework-ws` | 两模块合并为连接/注册/推送一体 |
| `lihua-base-captcha` | `framework-security.captcha` | 自绘滑块，去掉 tianai 依赖 |
| `lihua-base-doc` | `framework-web.config.OpenApiConfig` | 合并 |
| `lihua-base-excel` | `module-system.support.ExcelSupport` | 下沉业务模块，Fesod 改 POI |
| `lihua-base-job` | — | 删除（旧模块也没有实现） |
| `lihua-base-sensitive` | — | 未迁移，仅日志切面做字段脱敏 |

### 3.2 包结构与分层

| 维度 | 旧 | 新 |
| --- | --- | --- |
| 根包 | `com.lihua` | `com.lihua`，基础能力收口到 `com.lihua.framework.*`，业务到 `com.lihua.module.*` |
| 业务分包 | 全局平铺：`controller` / `service` / `service.impl` / `model.dto` / `model.vo` / `entity` / `strategy`，所有域混在一起 | 按域聚合：`module/system/{controller,service,entity,mapper,model/dto,model/vo,support}` |
| DTO 组织 | 每个请求/响应一个类，约 23 个 dto、13 个 vo | 每域一个 `*Dto`/`*Vo` 容器（`AuthDto`、`NoticeDto`、`DashboardVo` 等），减少类数量 |
| 业务编排 | `strategy/` 策略族（缓存装配 7 个、注册 4 个、登录后检查 4 个） | 构造器注入 + `LoginSessionAssembler` / `DictDataLoader` 两个 SPI |
| 依赖方向 | 业务模块直接依赖基础模块；WebSocket 连接层独立模块 | `admin → modules → framework-*`，跨模块只走 SPI 或 `core` 的 `RealtimeEvent` |

### 3.3 权限模型

| 维度 | 旧 | 新 |
| --- | --- | --- |
| 判定方式 | `hasRole('ROLE_admin')`，37 处，且只加在写接口；读接口无注解，任何登录用户可读（如 `SysUserController.queryPage`） | `hasAuthority('<domain>:<resource>:<action>')`，100 处、50 个权限点，读写均鉴权 |
| 权限来源 | `sys_menu.perms` + 登录会话权限集合 | 同源，但 `super_admin` 显式取全量，角色勾选菜单即授权 |
| 越权响应 | 统一 200 + body `code=403` | HTTP 403 + `code=403`，`JsonAccessDeniedHandler` |
| 前端一致性 | 指令权限字符串与后端注解无强约束 | 契约冻结 56 个标识，`v-perm` 与 `@PreAuthorize` 必须同串（03 §5） |
| 数据范围 | 无 | `sys_role.data_scope` 占位，未生效 |

> 实质变化：旧系统“写操作只有管理员能做”，新系统可把“用户新增”单独授给某角色；新后端 50 个权限点已对齐契约 56 个中的 50 个，缺少的 6 个见 4.3。

### 3.4 接口契约与响应

| 维度 | 旧 | 新 |
| --- | --- | --- |
| 路径风格 | `/system/...`、`/app/system/...`，动词化（`save`、`release/{id}`、`reloadData`） | `/api/v1/**`，资源化（`POST/PUT/DELETE`、`/{id}/publish`、`/auth/reload`） |
| 响应体 | `{code,msg,data}`，`@JsonInclude(NON_NULL)` | `{code,msg,data,traceId}`，不丢 null |
| HTTP 状态 | 一律 200，业务错误靠 body code | HTTP 与 `code` 同源（400/401/403/404/409/429/451/500/503） |
| 错误码 | `200/400/401/403/405/422/429/451/500/501/502/503/505/507…`，校验统一 422 | 通用码 + `1xxx` 业务码（1001–1022），校验 400 |
| 校验错误 | 多字段文案 `；` 拼接成一条 `msg` | `data` 为 `[{field,message}]` 数组，`msg` 取首条 |
| 分页入参 | `BaseDTO.pageNum/pageSize`，上限 999999/100，分组校验 | `PageQuery` 1–9999 / 1–100，方法参数校验 |
| 分页响应 | MyBatis-Plus `IPage`：`current/size/records/total/pages` | `PageResult`：`pageNum/pageSize/records/total/pages` |
| 契约文件 | 无 | `openapi.yaml` 114 paths / 138 operations / 56 perms，`x-permission`/`x-websocket`/`x-notice-state-machine` 扩展 |

### 3.5 数据访问与迁移

| 维度 | 旧 | 新 |
| --- | --- | --- |
| 迁移方式 | 手工执行 `deploy/db/lihua.sql`，无 Flyway（全仓无 flyway 依赖） | Flyway `V1__init.sql` + `V2__seed.sql`，启动自动迁移（`application.yml:24-28`） |
| 主键 | 实体 `String id` + `IdType.ASSIGN_ID`，库内 `bigint` | 实体 `Long id`，Jackson 统一序列化为字符串（`JsonUtils.java:24-42`、`BaseEntity.java:15-35`） |
| 状态/删除 | `char(1)` `'0'/'1'`，`del_flag` 字符串 | `tinyint` `0/1`，`@TableLogic` |
| 审计字段 | `createId/updateId` 字符串，需业务显式赋值 | `createBy/updateBy` Long，由 `AuditMetaObjectHandler` 统一填充 |
| 多数据源 | `dynamic-datasource 4.6.0` | 单数据源（移除依赖） |
| 表数量 | 19 | 20（新增 `sys_notice_target`；两侧均无 `sys_job`） |
| 时间/JSON | 默认 Jackson；`ResponseModel` 忽略 null | 全局 `+08:00`、Long→String、保留 null（`JacksonConfig`） |
| 数据范围 | 无 | `data_scope` 占位列 |

### 3.6 缓存策略

| 维度 | 旧 | 新 |
| --- | --- | --- |
| 结构 | `RedisCacheManager` + `LocalCacheManager` 双管理器 | `CacheService` 统一门面：L1 Caffeine（60s，上限 2000）+ L2 Redisson |
| 跨实例失效 | Redis pub/sub 广播 `INVALIDATE_LOCAL_CACHE`（`RedisTopicEnum`） | **未实现**，注释写明“跨实例即时失效由 P2 的 pub/sub 补齐”（`CacheService.java:19`） |
| 字典 | Redis + 本地缓存，手动 `reload/cache` | Redis 12h + L1 60s，写后按 code 主动失效 |
| Key 规范 | `REDIS_CACHE_*` 前缀枚举，便于监控分组 | `lh:{domain}:{biz}:{id}`（`CacheKeys.java`），监控按 `lh:` 分组 |
| 限流/锁定 | 业务内直接用 Redisson 原子类 | `RateLimiter` + `lh:limit:*`、`lh:login:fail/lock` |

### 3.7 日志与监控

| 维度 | 旧 | 新 |
| --- | --- | --- |
| 操作日志 | `@Log` → `applicationEventPublisher` → `@Async` 消费落库（`HandleRecodeLog.java:57-151`） | `@Log` AOP 在 `finally` 同步落库（`LogAspect.java:30-90`），失败不影响业务 |
| traceId | Filter 写入 MDC，日志可查，但响应体不含 | Filter + 响应体 `traceId` 字段，前端错误提示可带出 |
| 参数脱敏 | `lihua-base-sensitive` 注解 + 切面 + Excel/日志各自处理 | 仅 `LogAspect` 正则脱敏 `password/token/secret/captchaVerification`，截断 2000 字符 |
| 监控端点 | 3 个 Controller（在线用户/缓存/服务器） | 1 个 `MonitorController` 9 个端点，权限点 `monitor:*` |
| 日志清理 | 未见内置清理任务 | 平台内部 `@Scheduled`（公告发布、日志保留） |

### 3.8 WebSocket

| 维度 | 旧 | 新 |
| --- | --- | --- |
| 连接地址 | `/ws-connect?token=&clientId=&clientType=`（nginx 单独 location） | `/api/v1/ws?token=<jwt>`，与 REST 共用 context-path |
| 鉴权 | 一次性 token（Redis 换 userId），一次性删除；clientId 区分设备 | JWT 验签 + Redis 会话命中；同一用户多端由会话注册表维护 |
| 子协议 | 无 | `lh.v1` |
| 心跳 | 客户端 PING → 服务端 PONG（`HeartbeatWsMessageReceiver`） | 同左，连续 2 次无 PONG 判定断线（`socket.ts:20-40`） |
| 关闭码 | 无业务关闭码，仅 1000/异常 | 4001 token 无效、4002 会话被替换/强退、4003 超连接上限 |
| 重连 | 固定 2s，最多 3 次，之后停止 | 指数退避 1s→30s，4001/4002/4003 不再重连 |
| 跨实例 | Redis pub/sub `WS_PUSH` 扇出 | Redis pub/sub `RealtimeEvent` 扇出，本机连接表投递 |
| 离线补偿 | 无，前端靠接口拉取 | 无，契约明确“不补发历史消息”，重连后拉 profile/未读数 |

### 3.9 前端架构与状态管理

| 维度 | 旧（lihua-web） | 新（lihua-next/web） |
| --- | --- | --- |
| 技术栈 | Vue 3.5 / Vite 8.3 / TS 6 / Pinia 4 / Vue Router 5 / Antdv Next 1.8 / UnoCSS / TinyMCE / VueUse / lodash | Vue 3.5 / Vite 8.3 / TS 6 / Pinia 4 / Vue Router 5 / Antdv Next 1.8；**无 UnoCSS/TinyMCE/VueUse/lodash** |
| API 层 | `src/api/system/<域>/<域>.ts` + `type/*.ts` 手写类型，共 53 个 ts | `src/api/{system,monitor}/*.ts` + `generated/schema.d.ts`，类型从契约生成 |
| 状态 | 6 个 store：user/permission/theme/dict/view-tabs/setting | 6 个 store：user/permission/theme/dict/view-tabs/**realtime** |
| 主题 | `theme` store 含布局/侧边/圆角/磨砂/页签/点击效果等完整配置，登录后防抖保存到后端，`theme-mode` 存 localStorage | 仅 `{mode,colorPrimary}`，`localStorage['lh_theme']` + `AuthProfile.theme` 初始化，`PUT /profile/theme` 持久化 |
| 动态路由 | `permission.initDynamicRouter`，同时检查静态路由 `meta.role` | `permission.buildRoutes`，完全按后端 `routers` + `isRouteAvailable()` 能力开关 |
| 显隐控制 | `v-hasPermission` + `v-hasRole` | `v-perm` |
| 请求层 | `utils/request.ts`：只判 body `code`，401/451 特判，错误文案 3 秒去重 | `api/request.ts`：HTTP 状态与业务码双通道，`ApiError` 归一，401 单飞，字段级错误取 `data`（兼容 `data.errors`） |
| 令牌续期 | 无 | 响应头 `x-new-token` 自动替换 |
| 布局/组件 | 3 种布局、15+ 业务组件、14 个组件示例页、富文本/裁剪/表格设置等 | 单布局、2 个业务组件（DictTag/SliderCaptcha）、无示例页，公告正文用 `a-textarea` |
| 构建插件 | UnoCSS + svg-loader + esbuild drop console | 仅 Vue 插件；`run-s` 串行 type-check → build |
| Mock | 无 | `VITE_APP_MOCK` + axios adapter，按契约返回 |

### 3.10 构建、类型与配置

| 维度 | 旧 | 新 |
| --- | --- | --- |
| 契约生成 | 无，手写类型 | `npm run gen:api`（`openapi-typescript`），禁止手写接口类型 |
| 代理 | `/dev-api` → `http://localhost:8085` 并 **rewrite 去掉前缀**；WS `/ws-connect` | `/api/v1` 原样代理（后端 context-path 一致），WS `/api/v1/ws` 且 `ws: true` |
| token 存储 | `lihua_token`（VueUse `useStorage`） | `lh_token`（`localStorage`，单一读写入口） |
| 主题存储 | `theme-mode` + 后端 `sys_user.theme` 全量 JSON | `lh_theme` + 后端 `sys_setting.user_theme:{userId}` |
| 后端配置 | `token.secret`、`login.lock`、`attachment.*`、`aliyun.oss.*` | `lihua.security.*`、`lihua.cors.*`、`lihua.attachment.*`（仅 local）、`lihua.ws.*`、`lihua.notice.*` |
| 部署 | compose：nginx/client + server + mysql + redis；手工导 SQL | compose：mysql + redis + admin；Flyway 自动建库；附 147 项冒烟脚本；无前端容器 |

## 4. 关键取舍与影响

### 4.1 带来实质收益的差异

1. **权限可验证地下沉到后端**：37 处 `hasRole` → 100 处 `hasAuthority`（50 个权限点），越权从“前端隐藏”变为后端 403；冒烟脚本已断言子账号访问未授权接口返回 403（`deploy/scripts/smoke-test.py:338`）。
2. **令牌模型更安全**：旧 token 服务端只 decode、无签名校验与过期时间，完全依赖 Redis key 不可猜；新 token HS256 验签 + `exp` + `jti` + `pv`，并能识别 token 伪造/过期。
3. **契约与类型单一事实源**：旧仓 53 个手写 api/type 文件，新仓 18 个 api 文件 + 5,874 行生成类型；接口漂移在 `gen:api` 的 diff 中暴露。
4. **错误可观测性**：响应带 `traceId`、HTTP 状态与业务码同源，网关、前端、日志可用同一标识定位；旧仓响应体无 traceId。
5. **部署可重复**：Flyway 管理 20 张表 + 种子，替代手工 SQL；新增 147 项冒烟脚本，覆盖登录、RBAC、公告、附件、日志、监控、强退等主链路。
6. **公告能力完整化**：定时发布、受众表、幂等重发、保留已读，解决了旧系统“重复发布报错、无定时、受众单一”的问题。
7. **代码面收敛**：后端 Java 文件 324 → 167、模块 18 → 12；前端 views 111 → 21、源码 34.5k → 18.2k 行，交接与编译成本下降。
8. **实时通道契约化**：子协议、关闭码、指数退避、跨实例 pub/sub 都有契约与实现对应，旧前端只有固定重试 3 次且无业务关闭码。

### 4.2 刻意不做的范围（有文档依据）

| 项 | 依据 | 影响 |
| --- | --- | --- |
| 移动端 `/app/**` | README「明确不做」、01 §8 旧仓映射 | 旧 8 个 App 控制器不迁移；移动端需另立项目 |
| App 版本管理 | 新后端 README「未纳入本期」、契约 6.11 标注 P1 | 表 `sys_app_version` 保留，接口与页面均无 |
| 行级数据范围 | 契约 1 节、04 §7 | `data_scope` 仅占位，不参与查询 |
| 多租户 | README「明确不做」 | 所有表无 `tenant_id` |
| 旧库数据迁移 | 契约 1 节 | 需另做 ETL，见 4.4 |
| 定时任务管理 | 契约 6.10、ADR-010 | 继续 snail-job 外链，不建 `sys_job` |
| 组件示例页 | 原型范围、README | 旧仓 14 个 `views/component/*` 不迁移 |
| 对象存储 S3/OSS | 契约 1.4-4、04 §4.6 | 仅 `local`，`storage_type=s3` 预留 P3 |

### 4.3 代价与已知缺口（建议后续处理）

以下均能从代码或契约直接核对，按影响排序：

| # | 缺口 | 证据 | 影响 |
| --- | --- | --- | --- |
| 1 | App 版本接口未实现，但契约仍列 5 个权限与 6.11 端点 | `grep app-version` 仅命中表与种子；新后端 README 列为未纳入 | 前端无页面、后端无端点；契约 1.3“P1 全部交付”与实际不符，需下次契约补丁澄清 |
| 2 | `system:dict:reload` 已定义但未使用，刷新缓存端点要求 `system:dict:update` | 新 `DictTypeController.java:80-84`；种子 `V1__init.sql` 有 reload 按钮 | 只授 `dict:reload` 的角色无法刷新缓存；权限清单与实际不一致 |
| 3 | 同账号最大登录数未实现 | 仅 `SettingService.java:30` 常量；旧 `SysAuthenticationServiceImpl.java:212-240` 有实现 | 旧能力回退；多端登录不受限（当前默认配置也是关闭） |
| 4 | 防重提交/接口限流/`Idempotency-Key` 未实现 | 新仓无 `@PreventDuplicateSubmit`/`@RateLimit`/幂等键处理；README 明确未纳入 | 高频重复提交只能靠前端；旧仓有 3 处注解 |
| 5 | 跨实例 L1 缓存失效未实现 | `CacheService.java:19` 注释“P2 补齐” | 多实例下字典/设置最长 60s 不一致；旧仓有 Redis 广播失效 |
| 6 | 数据脱敏模块未迁移 | 旧 `lihua-base-sensitive`；新仅日志正则 | 用户手机号/邮箱等接口返回未统一脱敏，需按字段自行处理 |
| 7 | 附件仅 `local`，旧阿里云 OSS 能力缺失 | 新 `AttachmentService.java:42` 固定 `local`；旧 `AliyunStorageStrategyImpl` | 多云/OSS 部署需等 P3 |
| 8 | 通知公告错误文案按动作拆分 | 新 `NoticeService.java:119`「…编辑…」、`:138`「…删除…」；契约合并为「编辑/删除」 | 前端展示无影响（均为 1016），文档需注明 |
| 9 | `pageSize` 超限的 `msg` 与契约不同 | 新 `GlobalExceptionHandler`：`msg` 取首条字段错误「每页条数最大为 100」；契约写「请求参数不合法」 | 前端读 `data` 数组不受影响；按 `msg` 判断的调用方会差异 |
| 10 | 仓内契约快照过期 | `backend/docs/architecture/openapi.yaml` 为 1.0.0；`web/openapi.yaml` 为 1.0.3；权威为 `/home/trae/lihua-next/architecture` 1.0.4 | 开发若引用仓内快照会看到 `data.errors`、App 版本端点等旧描述 |
| 11 | 测试覆盖薄 | 新后端 3 个单测、前端无单测/e2e；旧后端 0 测试 | 主保障是 147 项冒烟，重构时缺少回归网 |

### 4.4 迁移与交接注意事项

1. **契约以共享目录为准**：`/home/trae/lihua-next/architecture/openapi.yaml`（v1.0.4）。`backend/docs/architecture` 与 `web/openapi.yaml` 是历史快照，联调前应替换或删除，避免“两份契约”。
2. **旧前端不能直接改 baseURL 复用**：
   - 路径：`/system/**` → `/api/v1/**`，`save` → `POST/PUT`，`reloadData` → `auth/reload` 且返回 `AuthProfile`；
   - 响应：不再“HTTP 200 + body code”，必须处理 4xx/5xx；分页 `current/size` → `pageNum/pageSize`；
   - 权限：按钮字符串需与 56 个 perms 对齐，旧 `v-hasPermission` 改 `v-perm`；
   - 主题：旧全量主题 JSON 只保留 `mode/colorPrimary`，其余布局配置在新系统无落点。
3. **数据迁移需单独 ETL**（不在本期范围）：
   - 状态/删除：`char '0'/'1'` → `tinyint 0/1`；
   - 主键：`String` 实体 → `bigint` + JSON 字符串输出，导入时注意精度；
   - 公告：`sys_notice.user_scope` → `sys_notice_target`，`status` 需映射到 `0/1/2/3`；
   - 主题：旧 `sys_user.theme`（全量主题 JSON，见 `lihua.sql:649`、`SysProfileServiceImpl.java:214-223`）与新 `sys_setting.user_theme:{userId}` 结构不同；新代码只兼容旧键 `UserTheme:{userId}`，**不读取 `sys_user.theme`**，迁移脚本需显式转换；
   - 附件：旧 `storage_location/path` 与新 `storage_type/storage_path` 字段名不同，需按行映射。
4. **决策待确认**：App 版本是否恢复（影响 5 个权限与前端页面）、同账号登录限制是否补回、对象存储与跨实例缓存失效的优先级。
5. **部署差异**：新 compose 只有 mysql/redis/admin，前端 `dist` 需另配 nginx；WebSocket 反代必须透传 `Upgrade/Connection`，路径为 `/api/v1/ws`。

## 5. 证据索引

### 5.1 旧系统关键文件

| 主题 | 位置 |
| --- | --- |
| 安全配置/匿名白名单 | `lihua-base/lihua-base-security/src/main/java/com/lihua/security/config/SecurityConfig.java:50-119` |
| JWT 与登录会话 | `.../security/utils/JwtUtils.java:11-25`、`.../security/manager/LoginUserManager.java:38-160` |
| 统一响应/异常 | `lihua-base/lihua-base-common/.../ResponseModel.java:17-31`、`lihua-base/lihua-base-web/.../GlobalExceptionHandle.java:38-150` |
| 分页基类 | `lihua-base/lihua-base-mybatis/.../BaseDTO.java:19-48` |
| 公告状态机 | `lihua-biz/lihua-system/.../SysNoticeServiceImpl.java:146-199` |
| 日志异步落库 | `lihua-base/lihua-base-log/.../HandleRecodeLog.java:57-151` |
| WS 连接/鉴权 | `lihua-websocket/.../WebSocketConfig.java:25`、`.../WebSocketInterceptor.java:36-60` |
| 附件 OSS/本地策略 | `lihua-base/lihua-base-attachment/.../AliyunStorageStrategyImpl.java`、`LocalStorageStrategyImpl.java` |
| 旧前端请求/WS/主题 | `src/utils/request.ts:51-120`、`src/utils/web-socket.ts:68-140`、`src/stores/theme.ts:23-60`、`src/stores/user.ts:121-130` |
| 旧库结构 | `deploy/db/lihua.sql:330-355`（菜单）、`:649`（用户主题） |

### 5.2 新系统关键文件

| 主题 | 位置 |
| --- | --- |
| 响应/错误码/异常 | `lihua-framework/lihua-framework-core/.../ApiResponse.java`、`.../ErrorCode.java`、`lihua-framework-web/.../GlobalExceptionHandler.java` |
| 分页与实体 | `.../core/model/PageQuery.java`、`PageResult.java`、`BaseEntity.java` |
| 安全与令牌 | `lihua-framework-security/.../JwtService.java`、`JwtAuthenticationFilter.java`、`session/SessionStore.java`、`config/SecurityConfig.java` |
| 公告状态机 | `lihua-module-system/.../service/NoticeService.java:118-190` |
| 强退 | `lihua-module-monitor/.../service/LoggedUserService.java:36-60` |
| WS | `lihua-framework-ws/.../handler/LhWebSocketHandler.java`、`publisher/RealtimePublisher.java`、`config/WsConfig.java` |
| 缓存/字典 | `lihua-framework-cache/.../CacheService.java`、`CacheKeys.java`、`lihua-framework-dict/.../DictCacheManager.java` |
| 附件 | `lihua-framework-attachment/.../AttachmentService.java`、`storage/LocalStorageService.java` |
| 迁移脚本 | `lihua-admin/src/main/resources/db/migration/V1__init.sql`、`V2__seed.sql` |
| 配置 | `lihua-admin/src/main/resources/application.yml` |
| 冒烟 | `deploy/scripts/smoke-test.py`（147 项断言） |
| 新前端请求/主题/实时 | `src/api/request.ts`、`src/stores/theme.ts`、`src/stores/realtime.ts`、`src/utils/socket.ts` |
| 新前端路由/权限 | `src/router/guards.ts`、`src/stores/permission.ts`、`src/directives/perm.ts`、`src/config/features.ts` |

### 5.3 架构文档

| 文档 | 用途 |
| --- | --- |
| `docs/architecture/01-architecture.md` | 技术选型、ADR、部署与关键流程 |
| `docs/architecture/02-modules.md` | 12 模块职责、依赖矩阵、前端目录 |
| `docs/architecture/03-api-contract.md` | 传输约定、权限、错误码、端点、WS、变更记录（v1.0.4） |
| `docs/architecture/04-data-model.md` | 20 张表、ER、索引、迁移策略 |
| `docs/architecture/05-delivery-plan.md` | P0–P4 阶段、门禁、风险 |
| `docs/architecture/openapi.yaml` | 机器可读契约 v1.0.4 |
