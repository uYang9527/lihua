# 01 技术选型与总体架构

> 文档状态：v1.1.0（2026-12-28 小团队体验增量；增量契约见 03/04，本文架构基线不变）
> 适用工程：`lihua-next`（后端） / `lihua-web`（前端，重建）
> 参考基线：`lihua` 3.1.0（后端单体）、`lihua-web` 3.1.1（Vue3 管理端）

## 1. 基线核对结论

对两个参考仓库逐项核对后的现状：

| 维度 | lihua（后端） | lihua-web（前端） |
| --- | --- | --- |
| 运行时 | Java 25（虚拟线程开启）、Spring Boot 4.1.2、Tomcat 8085 | Node >= 22.18、Vite 8.3.6、开发端口 90 |
| 构建 | Maven 多模块：`lihua-admin` + `lihua-base`（14 个子模块）+ `lihua-biz`（2）+ `lihua-websocket` | npm + `vue-tsc`，`@` 指向 `src` |
| 持久化 | MyBatis-Plus 3.5.18、MySQL 8、dynamic-datasource、全局逻辑删除 `del_flag` | 无本地持久化，仅 token（`lihua_token`）落 localStorage |
| 缓存 | Redis + Redisson 4.8 + Caffeine 二级缓存，自定义 TypedJsonJacksonCodec | 无 |
| 认证 | Spring Security + JWT（HS256，1h，剩余 < 15m 触发续期）+ Redis 会话快照 | `Authorization: Bearer`，401 单飞清理 |
| 授权 | 端点级仅 `hasRole('ROLE_admin')` 粗粒度；`sys_menu.perms` 只服务前端按钮 | 路由 role 过滤 + 按钮 perms 指令/判断 |
| 契约 | `{code,msg,data}`，分页 `{records,total,current,size,pages}`，业务错误一律 HTTP 200 | 手写 `src/api/**/type/*.ts`，按 system/monitor 分域 |
| 能力 | 19 张表：用户/角色/菜单/部门/岗位/字典/公告/附件/日志/设置/多标签/版本 | 27 个业务组件、6 个 Pinia store、动态路由 |
| 代理 | `server.servlet` 无 context-path | `/dev-api`、`/ws-connect` → `http://localhost:8085` |

现有实现能力完整，但存在 6 个结构性问题，正是新系统的改进靶点：

1. **两套权限事实源**：后端只认角色（`ROLE_admin`），前端按钮认 `sys_menu.perms`，同一个权限点在两端各写一份，越权与漏配无法在服务端兜底。
2. **契约双写**：前端 `type.ts` 手抄后端 DTO/VO，字段改名只能靠人肉搜索，漂移无检测。
3. **URL 风格不统一**：`system/user`（单数）、`system/dictData`（驼峰）、`PUT /status/{id}/{currentStatus}`（URL 带动词与状态）、Spring 原生 `/logout` 混用。
4. **基础模块过碎**：14 个 `lihua-base-*`，新增能力要在父 POM、消费方 POM、启动类三处登记。
5. **定时能力边界不清**：旧仓把任务管理外链给 Snail Job，`lihua-base-job` 基本是空壳；本期明确「业务调度继续用 snail-job、平台内部轻量定时自己实现」，不在单体内重复造调度中心。
6. **错误语义不统一**：验证码接口直接返回第三方 `ApiResponse`；业务错误、参数错误、系统错误全部 HTTP 200 + body code，网关/监控无法按状态码告警。

## 2. 技术选型总表

原则：**已验证的栈不折腾，把升级预算花在契约、权限、类型与可观测性上**。管理端脚手架不是技术试验田。

| 层 | 新系统选型 | 版本基线 | 与现状关系 | 选择理由 |
| --- | --- | --- | --- | --- |
| 语言/运行时 | Java 25 + 虚拟线程 | 25 | 沿用 | 与参考仓一致，IO 密集场景线程模型简单；升级语言无迁移成本 |
| 应用框架 | Spring Boot 4.1.x | 4.1.2+ | 沿用 | 团队与参考仓已验证，Spring Security 7 体系完整 |
| 构建 | Maven 多模块（12 个） | 3.9+ | 精简 | 保留模块边界，合并碎模块（见 02） |
| 持久层 | MyBatis-Plus | 3.5.18+ | 沿用 | SQL 可控、逻辑删除/分页/审计填充成熟；复杂查询写 XML 而不是 Criteria 拼装 |
| 数据库 | MySQL 8.0+ | 8.0.3x | 沿用 | 单库单实例；`utf8mb4_0900_ai_ci`、`DATETIME(3)` |
| 数据库迁移 | Flyway | 11.x | **新增** | 结构变更版本化，启动校验失败即中止；替代旧仓手写 `upgrade-*.sql` |
| 缓存/会话 | Redis 7 + Redisson | 4.8+ | 沿用 | 会话快照、字典二级缓存、限流计数、WS 广播 |
| 本地缓存 | Caffeine | 3.3+ | 沿用 | 字典/设置读多写少的 L1，减少 Redis 往返 |
| 认证 | JWT(HS256) + Redis 会话 + jti 吊销 | jjwt 0.12+ | 沿用并补强 | 保持无状态网关友好；补 jti/tokenVersion 让「强退、改密、权限变更」真正即时生效 |
| 授权 | `hasAuthority` 细粒度 + 超管全集注入 | Spring Security | **升级** | 权限标识与菜单/按钮同源，服务端兜底 |
| 参数校验 | Jakarta Validation + 校验分组 | 3.x | 沿用 | DTO 分组（Create/Update/Query） |
| 接口文档 | springdoc-openapi + OpenAPI 3.1 作为契约源 | 3.1.x | **升级** | 契约单一事实源，前端类型由它生成 |
| Excel | Fesod（Apache 孵化） | 2.1.0 | 沿用 | 参考仓已验证，替代 EasyExcel 维护风险 |
| 验证码 | tianai-captcha | 1.5.6 | 沿用 | 滑块/点选成熟，接 Redis |
| 富文本 | TinyMCE 8 | 8.x | 沿用 | 公告编辑已适配 |
| 文件存储 | LOCAL 先行，S3 兼容协议（MinIO/OSS/COS）P3 启用 | AWS SDK v2 / minio-java | **替换** | 去掉阿里云 SDK 绑定；v1.0.2 仅 local，s3 实现在 P3 补齐 |
| 定时任务 | 业务调度沿用 Snail Job（菜单外链）；平台内部定时用 Spring TaskScheduler | Spring 6.2 | 沿用 + 收敛 | 原型结论保持外部调度中心；公告到点发布、日志清理等内部轻量任务不引入任务管理表 |
| 实时推送 | WebSocket + Redis pub/sub | Spring WebSocket | 沿用并合并模块 | 多实例广播，连接层与消息边界合并为一个模块 |
| 前端框架 | Vue 3.5 + TypeScript 6 + Vite 8 | 同参考仓 | 沿用 | 团队熟悉，Antdv Next 组件覆盖管理端 |
| 状态/路由 | Pinia 4 + vue-router 5 | 同参考仓 | 沿用 | 动态路由 + 多标签已成型 |
| UI | Antdv Next 1.8 + UnoCSS | 同参考仓 | 沿用 | 与参考仓视觉/交互连续 |
| HTTP | axios + 统一归一化拦截器 | 1.21 | 沿用并升级 | 兼容「HTTP 状态码 + body code」双通道 |
| 类型同步 | `openapi-typescript` 生成 `src/api/generated` | 7.x | **新增** | 消灭手写类型漂移 |
| 部署 | Docker Compose：nginx / server / mysql / redis / minio | — | 沿用并补 minio | 单机可完整起环境 |

版本号统一在父 POM `dependencyManagement` 与前端 `package.json` 收口，禁止子模块各自写版本。

## 3. 架构决策记录（ADR）

每条包含：决策 / 理由 / 替代方案 / 影响。跨端分歧以此为准。

### ADR-001 保持前后端分离 + 模块化单体

- **决策**：新系统仍是一个后端进程（`lihua-admin` 装配），按 Maven 模块划分边界；前端独立构建，nginx 托管静态资源并反代 `/api`。不拆微服务、不引入注册中心/网关。
- **理由**：管理端并发与团队规模（后端 1 人、前端 1 人）不支持分布式复杂度；参考仓的 `lihua-cloud` 已证明拆分需要额外维护 Nacos/网关/契约同步，收益只在多团队并行时才成立。
- **替代方案**：
  - Spring Modulith：模块内事件与边界校验更优雅，但参考仓无先例、团队需学习，且当前问题不在模块治理。
  - 微服务：部署面翻倍，跨服务事务与鉴权成本高，明确否决。
- **影响**：模块间只允许「framework 向下依赖 + modules 平级事件解耦」。将来拆分的触发器写死在 ADR-013，避免提前设计。

### ADR-002 沿用 Java 25 + Spring Boot 4.1.x

- **决策**：不降级到 Boot 3.x/LTS 21。
- **理由**：参考仓已在生产形态使用（README 与 POM 一致）；降级意味着重写 Security 配置与部分 API；团队环境已具备 JDK 25。
- **替代方案**：Java 21 + Boot 3.5（保守，但等于放弃参考仓已验证成果）。
- **影响**：CI 镜像与本地环境必须 JDK 25；第三方库需确认支持 Boot 4（MyBatis-Plus、Redisson、springdoc 均已在参考仓验证）。

### ADR-003 持久层沿用 MyBatis-Plus，并收紧使用边界

- **决策**：继续 MyBatis-Plus；实体只做表映射，**禁止实体直接接收表单**；简单 CRUD 用 Wrapper，多表/投影/统计走 XML。
- **理由**：参考仓的 `entity / model/dto / model/vo` 分层已被验证；JPA 在复杂权限查询上会退化为 native SQL。
- **替代方案**：JPA/Hibernate（自动 DDL、关联加载方便，但 SQL 不可控）、jOOQ（类型安全但团队无经验）。
- **影响**：新增 `BaseEntity`（审计字段 + 逻辑删除）与 `BaseDTO/PageQuery`（分页上限 100），由 `framework-data` 统一提供；Service 不得手写 `create_time/create_id`。

### ADR-004 认证：JWT + Redis 会话，补强吊销语义

- **决策**：JWT HS256 作为传输凭证；Redis 保存会话快照（用户、角色、权限、部门、岗位、权限版本）；token 携带 `jti` 与 `pv`（permission version）。
- **理由**：保持无状态接入（网关/静态资源不查库），同时用 Redis 快照让权限变更、强退、改密立即生效；参考仓已按此形态运行，缺的只是显式的版本字段。
- **替代方案**：
  - 纯 JWT（无会话）：无法即时吊销，权限变更需等 token 过期，否决。
  - 不透明 token + Spring Session：吊销最直接，但每次请求需 Redis 往返且与现有前端 token 机制改动大。
  - OAuth2/OIDC：本系统无第三方接入诉求，过重。
- **影响**：`/auth/login` 返回 `token + expiresIn + mustChangePassword`；跨实例共享会话；登出/强退删除 `login:session:{userId}:{jti}` 并递增用户 tokenVersion。

### ADR-005 授权：菜单权限标识作为唯一事实源，后端细粒度校验

- **决策**：权限标识统一为 `{domain}:{resource}:{action}`（如 `system:user:create`），存于 `sys_menu.perms`；角色通过 `sys_role_menu` 关联；登录装配时把权限集合写入会话；端点用 `@PreAuthorize("hasAuthority('system:user:create')")`；超级管理员角色 `super_admin` 装配全部权限，代码不做特判。
- **理由**：消灭「后端只认角色、前端只认按钮」的双事实源，越权在服务端被拦截；权限清单可由菜单管理界面维护，无需改代码。
- **替代方案**：
  - 保留 `hasRole('ROLE_admin')`：实现最省事，但任何非超管角色都无法安全使用系统。
  - Casbin/ABAC：策略表达能力更强，但引入策略 DSL 与新存储，当前无数据级权限需求，不划算。
- **影响**：`sys_menu` 增加按钮型记录并写全 `perms`；前端按钮判断与后端注解使用同一字符串；权限清单见 03 文档第 6 节。数据级（部门）权限本期不做，保留 `sys_role.data_scope` 字段占位。

### ADR-006 缓存：Redisson + Caffeine 二级，键名规范化

- **决策**：沿用二级缓存；统一 key 前缀 `lh:{域}:{业务}:{标识}`；字典/设置走 L1(Caffeine)+L2(Redis)，用户会话只走 Redis；写操作先更库再删缓存，删除失败进重试队列（本地延迟重试）。
- **理由**：字典与设置在每次页面加载都被读取，二级缓存把 QPS 从 Redis 转移到进程内；统一 key 让缓存监控页面可分组展示。
- **替代方案**：纯 Redis（多一跳网络）、Spring Cache 抽象（注解方便但难以表达「先更库再删缓存 + 版本号」）。
- **影响**：`/monitor/cache/*` 按前缀分组；缓存删除必须幂等；不在缓存里存大对象（附件内容不缓存）。
- **运维约束**：字典/设置为两级缓存，直接改数据库不会触发失效，必须调用刷新缓存接口或重启；该约束写入 03/04 文档，后续如引入 binlog 订阅再放开。

### ADR-007 前端沿用 Vue3 技术栈，补类型生成与请求归一化

- **决策**：Vue 3.5 + TS 6 + Vite 8 + Pinia 4 + Antdv Next 不变；新增 `openapi-typescript` 生成类型、`v-perm` 指令、请求层「HTTP 状态码 + body code」双通道归一。
- **理由**：参考仓的目录与组件体系完整，重写收益低；真正的痛点是类型漂移与权限散落。
- **替代方案**：React + Ant Design（组件生态相当，但团队与参考仓经验在 Vue，重写成本高）。
- **影响**：`src/api/generated/` 为只读生成物，禁止手改；业务 api 文件只写函数与查询参数，类型从生成物导入。

### ADR-008 契约：OpenAPI 3.1 单一事实源，URL 版本化与 REST 化

- **决策**：所有端点挂在 `/api/v1` 下；资源名用复数（`/system/users`）；状态变更用 `PUT /{id}/status` + body，不用 URL 传状态；命令类用 `POST /{id}/{action}`；契约文件 `openapi.yaml` 入库，CI 做 lint 与 breaking-change 检查。前端类型由契约生成。
- **理由**：参考仓 URL 风格混杂，前端只能照抄；统一风格后，新端点无需讨论，契约可直接生成客户端。
- **替代方案**：保留旧路径以减少改动——但两端都是新建，没有历史包袱，保留旧风格只会把问题带进新系统。
- **影响**：对旧端点的映射关系在 03 文档逐条列出；升级旧前端不在本期范围。
- **例外**：附件下载 `/open/attachments/download` 为免登录签名链接，独立于 `/api/v1` 鉴权链（需要被 `<img>`/浏览器直接访问）。

### ADR-009 错误模型：HTTP 状态码与业务码同源，响应带 traceId

- **决策**：成功 `200`；参数/校验 `400`；未认证 `401`；无权限 `403`；不存在 `404`；冲突 `409`；限流 `429`；IP 限制 `451`；系统异常 `500`；依赖不可用 `503`。业务语义码使用 `1xxx` 段（如 `1001` 用户名或密码错误），HTTP 状态按其类别映射。响应体统一 `{code,msg,data,traceId}`，`data` 可为 `null`，校验错误时 `data` 本身为字段级错误数组 `[{field,message}]`。
- **理由**：旧系统 HTTP 200 承载一切，网关与 APM 无法按状态码统计；traceId 让用户报障可直接定位日志。
- **替代方案**：全部 HTTP 200 + body code（旧方式，前端改造成本最低但可观测性差）；RFC 7807 Problem Details（标准但前端与团队都要重新学习）。
- **影响**：前端拦截器必须同时处理成功分支（2xx）与错误分支（`error.response.data`），并提供唯一的 `normalizeError()`；不允许各页面自行判断状态码。

### ADR-010 定时能力：外部 snail-job + 内部轻量调度

- **决策**：业务定时任务继续使用 snail-job，菜单保持外链（`sys_menu.menu_type=link`），**不建任务管理表、不提供任务管理端点**；平台自身的定时动作（公告到点发布、日志保留清理、附件临时分片清理）用 Spring `TaskScheduler` 实现，任务清单在代码中固定，不接受运行期编排。
- **理由**：原型 v1.0 明确「定时任务仍用 snail-job 外链」；单体内再造一套带界面的调度中心会与外部调度职责重叠。平台内部动作数量少、逻辑固定，`@Scheduled` 足够，且避免为 2–3 个任务引入两张表与一套 CRUD。
- **替代方案**：内置完整调度（Quartz/自研 `sys_job`，功能全但重复建设）；把公告定时发布也交给 snail-job（需在外部系统配置任务与回调，部署耦合、本地难联调）。
- **影响**：`sys_job` / `sys_job_log` 不进入 v1.0 数据模型；内部任务必须幂等（公告发布用 `status=3 AND scheduled_publish_time<=now()` 条件更新，多实例重复扫描不会重复发布）；任务执行日志只进应用日志，不提供查询页面。

### ADR-011 主键与时间、枚举的序列化约定

- **决策**：主键 `bigint` 雪花（MyBatis-Plus `ASSIGN_ID`），JSON 一律序列化为**字符串**；时间统一 `DATETIME(3)`，接口用 ISO-8601 带时区（`2026-12-27T22:10:00+08:00`），服务端时区 `Asia/Shanghai`；状态字段用 `tinyint`（0 正常 / 1 停用），布尔字段用真正的 `boolean`，不再用 `'0'/'1'` 字符串。
- **理由**：19 位雪花超出 JS `Number.MAX_SAFE_INTEGER`，字符串是唯一安全形态（参考仓已按字符串使用）；`tinyint + boolean` 减少前端 `'1' === status` 之类隐式约定。
- **替代方案**：自增 ID（简单但泄露数据量、分库分表受限）；UUID（索引膨胀、可读性差）。
- **影响**：Jackson 全局配置 `Long -> String`；前端类型中 id 一律 `string`；旧库若迁移需做 `'0'/'1'` → `0/1` 转换（本期不迁移旧数据，见 05 文档）。

### ADR-012 附件存储抽象为 S3 兼容 + 本地

- **决策**：定义 `StorageProvider` 接口，内置 `local` 与 `s3`（MinIO/阿里云 OSS/腾讯 COS 均走 S3 协议）两种实现；下载统一走 HMAC 签名短链 `/open/attachments/download?key=...`，公开资源用 `path=` 校验行级 `is_public`。
- **理由**：去掉阿里云 SDK 绑定，开发/测试可用 MinIO 一键起；签名链接与存储实现解耦。
- **替代方案**：沿用阿里云 OSS SDK（生产可用但本地无法完整联调）；直接暴露对象存储 URL（泄露 bucket、无法审计）。
- **影响**：`sys_attachment.storage_type` 记录来源；迁移存储只改配置；签名密钥必须环境变量注入，缺失启动失败。v1.0.2 仅实现 `local`，`s3` 在 P3 启用，接口字段与枚举不变。

### ADR-013 演进边界（何时才考虑拆分）

- **决策**：满足以下任一条件才启动微服务/独立调度中心拆分：①单模块团队超过 3 人并行且发布互相阻塞；②任务/消息吞吐需要独立扩缩容；③需要对外开放 API 给第三方并独立限流计费。
- **理由**：提前拆分只会放大运维成本；把触发条件写明，避免以后拍脑袋。
- **影响**：模块间不出现跨模块 Mapper 访问、共享事务；跨模块只走 `framework-*` 提供的门面或 Spring 事件（参考仓 `CacheBlackIpEvent` 先例）。

## 4. 逻辑架构

```mermaid
flowchart TB
  subgraph 前端["lihua-web（Vue3）"]
    V["views 页面"] --> S["stores（user/permission/dict/theme/tabs）"]
    V --> A["api 域接口"]
    A --> G["generated 类型（OpenAPI 生成）"]
    A --> R["request 拦截器"]
  end

  subgraph 接入["接入层"]
    NG["nginx：静态资源 + /api 反代 + gzip"]
  end

  subgraph 后端["lihua-admin（单进程 8085）"]
    F1["framework-web：CORS / 全局异常 / 限流 / 防重 / 文档"]
    F2["framework-security：JWT / 会话 / 权限校验 / 验证码 / 密码策略"]
    C["module-* Controller"]
    SV["Service（事务边界）"]
    M["Mapper（MyBatis-Plus）"]
    F3["framework-cache / dict / log / attachment / ws"]
  end

  subgraph 数据["数据层"]
    DB[("MySQL 8")]
    RD[("Redis 7")]
    OS[("对象存储：本地磁盘 / MinIO / OSS")]
  end

  R --> NG --> F1 --> F2 --> C --> SV --> M --> DB
  SV --> F3
  F3 --> RD
  F3 --> OS
  F3 -. "Redis pub/sub" .-> F3
```

分层职责：

| 层 | 职责 | 禁止 |
| --- | --- | --- |
| `framework-*` | 横切能力（响应/异常/缓存/安全/日志/附件/WS），不含业务语义 | 引用任何 `module-*` |
| `module-*` | 领域用例、事务、DTO/VO 转换 | 直接访问其他模块的表或 Mapper |
| `lihua-admin` | 装配、配置、启动、打包 | 写业务逻辑 |

请求处理链路固定为：`TraceIdFilter → CORS → JwtAuthenticationFilter → 权限校验(@PreAuthorize) → 限流/防重 → Controller → Service(@Transactional) → Mapper → 缓存`。异常统一由 `GlobalExceptionHandler` 转成 `ResponseModel`，任何 Controller 不得 try-catch 后自行拼响应。

## 5. 运行时拓扑与部署

```mermaid
flowchart LR
  U["浏览器"] --> N["nginx:80（web 静态 + /api → server:8085）"]
  N --> S["lihua-admin:8085"]
  S --> M[("mysql:3306")]
  S --> R[("redis:6379")]
  S --> O[("minio:9000")]
  S -. "WS /api/v1/ws" .- U
```

- 配置分环境：`application.yml`（公共）+ `application-dev.yml` / `application-prod.yml`；敏感项（JWT 密钥、附件签名密钥、数据库口令、对象存储凭证）一律环境变量注入，缺失即启动失败（fail-fast）。
- CORS：`app.cors.allowed-origins` 为逗号分隔白名单，开发默认 `http://localhost:90,http://localhost:9090`，生产必须显式配置，禁止 `*` 与携带凭证。
- 健康检查：`GET /actuator/health`（仅 health，其他端点关闭）；compose `healthcheck` 探主端口；优雅停机 `server.shutdown=graceful`。
- 多实例要求：会话在 Redis（无状态）；WS 广播走 Redis pub/sub；内部定时任务用条件更新/分布式锁保证幂等。三者满足即可横向扩容。
- 前端：`npm run build` 产物由 nginx 托管，`/api`（含 WebSocket `/api/v1/ws`）反代到后端；WebSocket 需透传 `Upgrade`/`Connection` 头；生产开启 gzip 与长期缓存（`index.html` 不缓存）。

## 6. 关键流程

### 6.1 登录与会话

1. `POST /api/v1/auth/login`（免登录，限流）→ 校验验证码（若开启）→ 校验账号密码（BCrypt）→ 检查状态/锁定/密码有效期。
2. 生成 `jti`，装配会话：用户、角色、权限集合、部门树、岗位、默认部门、`permissionVersion`；写 `login:session:{userId}:{jti}`（TTL = token 有效期）。
3. 返回 `{token, expiresIn, mustChangePassword}`；前端存 token，调用 `GET /api/v1/profile` 拉取路由、按钮权限与主题。
4. 每次请求：JWT 验签 → 校验 `jti` 会话存在 → 若 `pv` 落后当前版本，重新装配会话（权限热更新）→ 续期判断（剩余 < 15m 时响应头 `X-New-Token`）。
5. 登出/强退：删除会话 + 递增 `tokenVersion`；强退只删除管理员选中的 `cacheKey` 会话，若该用户仍有其他会话则不推送 `FORCE_LOGOUT`、不断开连接，仅当已无其他会话时才推送并以 4002 关闭 WS；改密、角色/菜单变更：递增受影响用户的 `permissionVersion`，WS 推送 `PERMISSION_CHANGED`。

### 6.2 权限装配与实时刷新

1. 登录或 `GET /profile` 时，按 `sys_user_role → sys_role_menu → sys_menu` 求权限并集，超级管理员直接取全量 `perms`。
2. 菜单变更事务提交后：递增权限版本 → 找受影响在线用户（按角色反查会话）→ 发 `PERMISSION_CHANGED` → 前端置「数据更新」红点，用户点击后调 `POST /auth/reload`（重新装配会话并返回最新 `AuthProfile`）。
3. 服务端 `@PreAuthorize` 兜底；前端 `v-perm` 只做展示层控制。

### 6.3 附件上传与下载

1. 小文件：`POST /system/attachments/upload`（multipart）→ 流式计算 MD5 → 命中已有物理文件则秒传（复制行）→ 否则落盘/上传对象存储 → 写 `sys_attachment` → 返回 `{id,url,md5,...}`。
2. 大文件：`POST /chunks` 建上传会话 → 前端按 5MB 分片 `POST /chunks/{uploadId}/{index}` → `GET /chunks/{uploadId}/index` 断点续传 → `POST /chunks/merge?total=n` 原子合并。
3. 下载：`GET /system/attachments/{id}/url` 返回带 HMAC 的短链（默认 1h）；浏览器直连 `/open/attachments/download?key=...`，服务端验签后 302 到对象存储预签名地址或直接流式返回本地文件。

### 6.4 公告发布与实时推送

1. 保存草稿 → 发布 `POST /system/notices/{id}/publish`：状态置「已发布」、写发布人与时间、按受众（全员/部门/角色/用户）展开 `sys_notice_target`。
2. 事务提交后（`TransactionSynchronization.afterCommit`）投递 WS 消息 `NOTICE` 给在线受众；离线用户靠 `GET /system/inbox/notices/unread-count` 拉取（WS 不补发历史消息）。
3. 撤回：`1 已发布 → 2 已撤回`，不再出现在用户收件箱，已读记录保留用于审计。
4. 重新发布：`2 已撤回 → 1 已发布`（也允许 `0/3 → 1`），更新 `releaseTime`、保留已读记录并重新推送 WS `NOTICE`；已发布状态不允许编辑/删除（1016，文案「已发布公告不允许编辑/删除，请先撤回」），须先撤回；已是发布态再次发布、已撤回态再次撤回均为 200 幂等空操作（不改时间、不重复推送）。

### 6.5 公告定时发布与平台内部定时

1. 公告保存时传入 `scheduledPublishTime` → 状态置 `3 待发布`；未传则保持草稿，手动发布走 `POST /notices/{id}/publish`。
2. 平台内部调度每 60 秒执行：`UPDATE sys_notice SET status=1, release_time=NOW(3) WHERE status=3 AND scheduled_publish_time<=NOW(3)`，逐条条件更新保证多实例不重复发布；成功后在事务提交后推送 WS `NOTICE`。
3. 同一调度器承担日志保留清理（操作/登录日志 180 天）与过期分片清理；任务清单固定在代码中，不提供管理界面，业务定时任务仍由 snail-job 负责。

## 7. 非功能指标与约束

| 维度 | 目标 | 落地手段 |
| --- | --- | --- |
| 响应 | 简单查询 P95 < 300ms（单实例 200 并发） | 索引覆盖、避免 N+1、字典走缓存 |
| 上传 | 单文件 ≤ 100MB，分片 5MB | 流式处理，禁止 `getBytes()` 全量进堆 |
| 首屏 | 生产环境 < 2s（内网） | 路由懒加载、gzip、静态资源长缓存 |
| 安全 | 密码 BCrypt、登录失败锁定、IP 白名单、限流、防重提交 | `framework-security` + `@RateLimit` / `@PreventDuplicateSubmit` |
| 传输 | 仅 HTTPS（生产由 nginx 终结） | HSTS；CORS 白名单由 `app.cors.allowed-origins` 配置（默认 90/9090） |
| 审计 | 所有写操作留痕，含 traceId | `@Log` 注解 + AOP，敏感字段脱敏 |
| 可观测 | traceId 贯穿日志与响应；慢 SQL > 500ms 告警 | MDC + 响应体 traceId + p6spy/慢日志 |
| 数据保留 | 操作/登录日志 180 天；附件临时分片 24 小时 | 平台内部定时清理（Spring TaskScheduler，幂等批量删除） |

## 8. 与旧仓的沿用 / 重写 / 废弃清单

| 能力 | 旧实现 | 新决策 | 说明 |
| --- | --- | --- | --- |
| RBAC 数据模型 | 5 张关联表 + 菜单树 | 沿用并规范化 | 增加按钮权限种子、唯一索引、`tinyint` 状态 |
| 基础能力模块 | 14 个 `lihua-base-*` | 合并为 9 个 `framework-*` | 见 02 文档映射表 |
| 认证 | JWT + Redis 快照 | 沿用 + `jti/pv` | 补齐即时吊销与权限热更新 |
| 授权 | `hasRole('ROLE_admin')` | 细粒度 `hasAuthority` | 旧方式仅保留超管语义（通过全集权限实现） |
| App 端接口 | `controller/app/**` | **v1.x 不纳入** | 移动端仓库不在本期范围，仍在确认；保留 `/app` 前缀扩展位 |
| 定时任务 | 外部 Snail Job（页面外链） | 沿用外部 Snail Job；平台内部轻量定时只做公告发布/日志清理 | 不新增任务表与任务管理页 |
| 附件 | 本地 + 阿里云 OSS SDK | 本地 + S3 兼容 | 本地可联调 MinIO |
| 验证码 | tianai-captcha | 沿用 | 但响应改为统一 envelope |
| 数据脱敏 | `lihua-base-sensitive` | 沿用（并入 framework-core） | `@Sensitive` 注解 |
| 动态数据源 | dynamic-datasource | 保留依赖，默认单库 | 读写分离预留，不默认开启 |
| 前端类型 | 手写 `type.ts` | OpenAPI 生成 | 旧文件在重建时删除 |
| 前端请求 | 只按 body code 判断 | 双通道归一 | 见 ADR-009 |
| 多标签页 | `sys_view_tab` + store | 沿用 | 表结构简化 |
| 版本发布 | `sys_app_version` | **移出本期**（表保留、未启用） | 依赖 App 端，v1.0.5 起不提供端点/权限/页面，后续扩展再恢复 |
