# LiHua Next 架构方案（v1.1.0 小团队体验版）

新一代后台管理系统（RBAC + 平台能力 + 监控运维）的架构设计文档集。参考 `lihua`（Spring Boot 单体）与 `lihua-web`（Vue3 管理端）两个仓库的**实际能力**重建，不是照搬：保留验证过的技术栈，重做权限模型、接口契约、类型链路与定时能力边界。

**MVP 范围**：登录/验证码/锁屏、运营工作台、用户列表 + 独立表单页、角色权限树与授权用户主从页、菜单/部门/岗位/字典/附件/公告、登录与操作日志、在线用户强退、缓存与服务监控、个人中心、多页签与主题。
**P1 范围**：附件在线预览、我的登录设备、系统设置分组。**v1.1 增量**：全局搜索、共享文件、轻量待办、成员卡片、角色模板、工作台扩展与 IM 分享深链。**App 版本自 v1.0.5 起移出本期**，仅保留 `sys_app_version` 表，不提供端点、权限与页面。
**明确不做**：组件示例页、行级数据范围、多租户。移动端 `/app/**` 接口、数据级（部门）权限、旧库整体迁移不纳入 v1.x，只保留扩展点；其中用户主题的一次性迁移脚本（`etl/legacy-user-theme-v1.0.5.sql`）已提供，可直接执行。定时任务管理沿用 snail-job 外链。

## 文档清单

| 文档 | 内容 | 给谁看 |
| --- | --- | --- |
| [01-architecture.md](./01-architecture.md) | 基线核对、技术选型、13 条 ADR、分层架构、部署拓扑、关键流程、非功能指标 | 全员 |
| [02-modules.md](./02-modules.md) | 后端 12 模块职责与依赖矩阵、前后端目录结构、旧新模块映射、落位决策树 | 前后端工程师 |
| [03-api-contract.md](./03-api-contract.md) | 传输约定、鉴权、错误码、分页、权限标识与清单、130 个路径的端点清单、C1–C6 与 v1.1 C1–C9 裁决、联调差异、WS 协议、变更流程 | 前后端工程师 |
| [openapi.yaml](./openapi.yaml) | OpenAPI 3.1 机器可读契约（155 个 operation，61 个 `x-permission` + 3 个服务级权限） | 工具链 / 前端类型生成 |
| [04-data-model.md](./04-data-model.md) | 数据规范、ER 图、23 张表职责、索引与演进、Flyway V3、旧主题迁移 | 后端工程师 |
| [schema.sql](./schema.sql) | V1 建库脚本 + 最小可运行种子（管理员、菜单、字典、配置；含 v1.1 三张协作表与角色种子；不含任务表） | 后端工程师 |
| [etl/legacy-user-theme-v1.0.5.sql](./etl/legacy-user-theme-v1.0.5.sql) | 旧 `sys_user.theme` 一次性迁移到 `sys_setting.user_theme:{userId}`（幂等，可独立执行） | 后端 / DBA |
| [flyway/V3__team_collab.sql](./flyway/V3__team_collab.sql) | v1.1 升级脚本：V3 建 3 表/3 角色/16 节点（合计 85 = 69 + 16）/13 权限 | 后端 / DBA |
| [flyway/V4__menu_sort_v1_1.sql](./flyway/V4__menu_sort_v1_1.sql) | 仅修正三个协作页面与系统目录排序，不改表结构 | 后端 / DBA |
| [05-delivery-plan.md](./05-delivery-plan.md) | P0–P5 阶段、里程碑、门禁、协作机制、风险与 DoD | 全员 / 项目管理 |
| [06-diff-vs-legacy.md](./06-diff-vs-legacy.md) | 新旧系统功能与框架差异对照（含证据索引） | 全员 / 交接 |
| [07-remediation-plan.md](./07-remediation-plan.md) | 安全/运维/性能/质量/体验整改清单与排期 | 管理 / 全员 |
| [08-v1.1-implementation-checklist.md](./08-v1.1-implementation-checklist.md) | v1.1 前后端实现清单与回归范围 | 前后端工程师 |

## 核心决策摘要

1. **形态**：前后端分离 + 模块化单体，单进程 8085；不拆微服务。拆分触发条件写在 ADR-013。
2. **技术栈**：Java 25 + Spring Boot 4.1.x + MyBatis-Plus + MySQL 8 + Redis/Redisson + Caffeine；Vue 3.5 + TS 6 + Vite 8 + Pinia 4 + Antdv Next。与参考仓一致，避免无谓迁移。
3. **权限**：`sys_menu.perms` 是唯一事实源，统一 `system:user:create` 形式；后端 `hasAuthority` 细粒度兜底，超管装配全量权限、代码不写角色特判。取代旧的 `hasRole('ROLE_admin')`。
4. **契约**：OpenAPI 3.1 单源，`/api/v1` + 复数资源 + REST 化；前端类型由 `openapi-typescript` 生成，禁止手写。取代旧前端手抄 `type.ts`。
5. **错误模型**：HTTP 状态码与 `code` 同源，业务语义码 `1xxx`，响应带 `traceId`；前端统一双通道归一。取代旧「一律 HTTP 200」。
6. **认证**：JWT（1h，剩余 < 15m 通过 `X-New-Token` 续期）+ Redis 会话 + `jti/pv`，支持强退、改密、权限变更即时生效。
7. **模块**：旧 14 个 `base-*` 合并为 9 个 `framework-*`，业务 2 个 `module-*`（system/monitor），业务模块零互相依赖，跨模块走事件。
8. **定时能力**：业务任务继续用 snail-job（菜单外链，不建任务表/任务管理端点）；公告到点发布、日志清理用 Spring TaskScheduler，条件更新保证幂等。
9. **附件**：存储抽象为 `local` / S3 兼容（MinIO/OSS/COS），HMAC 签名短链下载；本地可完整联调。
10. **数据**：雪花 bigint（JSON 字符串）、`tinyint` 状态、`datetime(3)`、唯一索引全生命周期、公告受众独立表、Flyway 管结构演进。
11. **标识符**：`admin / 123456` 首登强制改密；权限种子与 03 文档清单一致。
12. **范围收敛**：移动端 `/app/**`、数据级（部门）权限、旧库数据迁移仍在确认，v1.x 只留扩展点；组件示例页与多租户不做。

## 相对参考仓的改进点

| # | 旧状态 | 新方案 |
| --- | --- | --- |
| 1 | 后端只校验角色，前端单独维护按钮 perms | 同一权限字符串两端共用，服务端兜底 |
| 2 | 前端手写接口类型，易漂移 | OpenAPI 生成 + CI diff |
| 3 | URL 风格混杂（单数/驼峰/动词/状态入路径） | `/api/v1` + 复数 + 状态入 body |
| 4 | 14 个 base 模块，登记成本高 | 9 个 framework 模块，边界更清晰 |
| 5 | 定时任务依赖外部调度中心，页面只是外链 | 明确边界：业务任务继续 snail-job 外链，不重复建调度中心；平台内部定时自实现且幂等 |
| 6 | 业务错误一律 HTTP 200 | 状态码与 code 同源，便于网关与 APM |
| 7 | 附件绑定阿里云 SDK | S3 协议抽象，本地 MinIO 可跑 |
| 8 | 验证码接口返回第三方结构 | 统一 envelope |
| 9 | 状态用 `'0'/'1'` 字符串，布尔用字符串 | `tinyint` + 原生 boolean |
| 10 | 手写 `upgrade-*.sql` | Flyway 版本化迁移 |
| 11 | 公告受众只有单一 `user_scope` | `sys_notice_target` 支持部门/角色/用户 |
| 12 | 用户部门仅靠关联表，范围查询弱 | 部门 `path` 物化路径 |

## 与原型 v1.0 的对齐结论（C1–C6）

| 编号 | 结论 |
| --- | --- |
| C1 | 写接口一律 `hasAuthority` 按 perms 鉴权；前端 `v-perm` 与后端注解同字符串；越权 403 |
| C2 | 权限变更后 `POST /auth/reload`（原型 `system/auth/reloadData`）重新装配会话并返回最新 `AuthProfile`；不登出、不换 token |
| C3 | 新增 `GET /dashboard/summary` 聚合工作台指标，替代 4 个接口拼装；`recentLogins` 受 `system:log:read` 控制 |
| C4 | 公告支持定时发布：`status=3` + `scheduledPublishTime`，内部调度每 60 秒条件更新，幂等 |
| C5 | 权限标识补齐并冻结：v1.0.5 为 51 个；v1.1 新增 13 个至 64 个（system 59 + monitor 5）；App 版本 5 个自 v1.0.5 起移出本期；动作词表 kebab-case（`reset-password`、`force-logout`…） |
| C6 | 普通上传 ≤100MB；分片 5MB（1–20MB 可配）、单文件 ≤2GB；签名 URL 默认 1h、最大 30 天；预览短链 600s |

## 冻结结论

- **v1.0.0 于 2026-12-27 冻结**；**v1.0.1 / v1.0.2 / v1.0.3 / v1.0.4 / v1.0.5（2026-12-28）为联调校准与范围校正补丁**，**v1.1.0 为小团队体验增量**。v1.0.1–v1.0.4 只做兼容性增补与语义收敛；v1.0.5 删除了 App 版本域（经确认）；v1.1.0 只增不改，新增搜索/待办/文件/成员/模板等能力。
- C1–C6 已全部收口（见上表）：写接口 perms 鉴权、reload 返回最新 AuthProfile、工作台聚合、公告定时发布、权限标识、附件分片与签名有效期。
- v1.0.1 校准 9 项：profile 增补 theme、会话角色改 ProfileRole、CORS 白名单可配（90/9090）、分页上限错误说明、字典直改库不失效、验证码 data URI 与 SLIDER、once-token 仅 GET。
- v1.0.2 校准 6 项：WS 地址对齐 `/api/v1/ws` 与代理 Upgrade 要求、确认 theme/日志类型/导入结果结构、`region` 允许 null、附件当前仅 local（s3 留 P3）、P1 实现状态改为已完成。
- v1.0.3 收口 6 项：公告撤回后可重发并冻结状态机（1016）、`AuthProfile.roles` 固定 `ProfileRole` 并删 `menuIds`、`pageSize>100` 返回 400 + 字段级错误、主题统一 `user_theme:{userId}` + `{mode,colorPrimary}` 并兼容旧结构、强退仅删选中会话且无其他会话才 `FORCE_LOGOUT`+4002、`/monitor/job` 为外部 snail-job 外链且 WS 不补发历史消息。
- v1.0.4 最终对齐实现 4 项（无端点/字段变更）：已发布公告编辑/删除统一 **1016**（1023 废止）、发布/撤回同态重复调用 **200 幂等**、字段级错误位于 **`data` 本身** `[{field,message}]`（非 `data.errors`）、**主题旧键归一化由后端保证**（冒烟含旧键迁移）。
- v1.1.0 小团队体验增量 9 项：全局搜索、共享文件（单范围继承）、轻量待办、成员卡片、角色模板、列表视图偏好（本地）、工作台 summary 扩展、IM 分享深链、日志摘要前端映射；只增不改 v1.0.5 端点与表结构。
- v1.0.5 范围校正 4 项：字典刷新缓存改用独立权限 `system:dict:reload`（编辑仍 `system:dict:update`）、App 版本移出本期（删 5 个路径/7 个 operation/5 个权限，表保留未启用）、补充旧 `sys_user.theme` → `user_theme:{userId}` 一次性 ETL、明确各仓契约快照以本目录 v1.0.5 为权威。
- 定时任务管理保持 snail-job 外链，不建任务表、不提供任务端点；平台内部仅保留公告发布与日志清理的轻量定时。
- 移动端 `/app/**`、数据级（部门）权限、旧库整体迁移**不纳入 v1.x**，仅保留扩展点；其中用户主题迁移脚本已提供，可直接执行。

## 契约状态

- **v1.1.0（2026-12-28）**：`openapi.yaml` 通过 `openapi-spec-validator` 校验，130 个路径 / 155 个 operation / 64 个权限标识（61 个 `x-permission` + 3 个服务级），引用全部可解析；相较 v1.0.5 新增 21 个路径、24 个 operation、13 个权限与 3 张表，旧端点与表结构不变；菜单种子合计 **85 个节点（v1.0 69 + v1.1 16）**，以 `schema.sql` / `V3` 为准；节点数勘误见 03 文档 1.9（不升契约版本）。
- P1 端点（dashboard/公告/附件/日志/监控/导入导出）已全部交付，03 文档 1.3 状态为已完成；App 版本移出本期，不属于待实现项。
- 冻结后新增字段可先上；破坏性变更（删字段、改类型、改路径、改权限标识）走 03 文档第 11 节流程。
- 每个 operation 的 `x-permission` 即权限标识；`anonymous` 为免登录，`authenticated` 为仅需登录。

### 契约快照与权威版本

- **权威版本：本目录 `/home/trae/lihua-next/architecture/`（v1.1.0）**，含 `openapi.yaml`、`schema.sql`、`flyway/V3__team_collab.sql` 与 ETL 脚本；共享给前后端任务时以该目录为准。
- 各仓库内的副本（`lihua-next/backend/docs/architecture/`、`lihua-next/web/openapi.yaml`）是**历史快照**，可能停留在 1.0.0/1.0.3，缺少 v1.0.4/v1.0.5/v1.1.0 修正。
- 联调或执行 `npm run gen:api` 前，必须用本目录 v1.1.0 覆盖仓库副本，或删除仓库副本并直接指向共享目录；禁止依据过期副本生成类型或评审契约。
- 仓库副本的更新时间应写入各自 README；发现版本不一致时，以本目录 `info.version` 为准并同步，不得反向修改本目录。

## 上手顺序

- 后端工程师：读 02（模块与目录）→ 03（第 1–6 节约定与权限）→ 04 + schema.sql → 05 的 P0。
- 前端工程师：读 03（第 1–5 节、第 7 节 WS）→ 02 的前端目录与依赖规则 → 05 的 P0；`npm run gen:api` 从契约生成类型。
- 评审时优先看 ADR（01 第 3 节）与契约变更记录（03 第 11 节）。

## 约定

- 本目录是架构产出，不含业务实现代码；`schema.sql` 与 `openapi.yaml` 属于契约/数据基线。后端仓 `deploy/db/`、`docs/architecture/` 与前端仓 `openapi.yaml` 只能作为**已同步的副本**，版本必须与 v1.1.0 一致。
- 文档与契约不一致时，以 `openapi.yaml` 与 03 文档为准；表结构以 `schema.sql` 为准。
