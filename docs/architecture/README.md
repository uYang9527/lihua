# LiHua Next 架构方案（v0.9 草案）

新一代后台管理系统（RBAC + 平台能力 + 监控运维）的架构设计文档集。参考 `lihua`（Spring Boot 单体）与 `lihua-web`（Vue3 管理端）两个仓库的**实际能力**重建，不是照搬：保留验证过的技术栈，重做权限模型、接口契约、类型链路与任务调度。

**范围**：登录鉴权、用户/角色/菜单/部门/岗位、字典、通知公告、附件、定时任务、系统监控。
**不在本期**：移动端 `/app/**` 接口、多租户、数据级（部门）权限、旧库数据迁移。

## 文档清单

| 文档 | 内容 | 给谁看 |
| --- | --- | --- |
| [01-architecture.md](./01-architecture.md) | 基线核对、技术选型、13 条 ADR、分层架构、部署拓扑、关键流程、非功能指标 | 全员 |
| [02-modules.md](./02-modules.md) | 后端 13 模块职责与依赖矩阵、前后端目录结构、旧新模块映射、落位决策树 | 前后端工程师 |
| [03-api-contract.md](./03-api-contract.md) | 传输约定、鉴权、错误码、分页、权限标识与清单、115 个路径的端点清单、WS 协议、变更流程 | 前后端工程师 |
| [openapi.yaml](./openapi.yaml) | OpenAPI 3.1 机器可读契约（141 个 operation，每个带 `x-permission`） | 工具链 / 前端类型生成 |
| [04-data-model.md](./04-data-model.md) | 数据规范、ER 图、22 张表职责、索引与演进、Flyway 策略 | 后端工程师 |
| [schema.sql](./schema.sql) | V1 建库脚本 + 最小可运行种子（管理员、菜单、字典、配置、任务） | 后端工程师 |
| [05-delivery-plan.md](./05-delivery-plan.md) | P0–P4 阶段、里程碑、门禁、协作机制、风险与 DoD | 全员 / 项目管理 |

## 核心决策摘要

1. **形态**：前后端分离 + 模块化单体，单进程 8085；不拆微服务。拆分触发条件写在 ADR-013。
2. **技术栈**：Java 25 + Spring Boot 4.1.x + MyBatis-Plus + MySQL 8 + Redis/Redisson + Caffeine；Vue 3.5 + TS 6 + Vite 8 + Pinia 4 + Antdv Next。与参考仓一致，避免无谓迁移。
3. **权限**：`sys_menu.perms` 是唯一事实源，统一 `system:user:create` 形式；后端 `hasAuthority` 细粒度兜底，超管装配全量权限、代码不写角色特判。取代旧的 `hasRole('ROLE_admin')`。
4. **契约**：OpenAPI 3.1 单源，`/api/v1` + 复数资源 + REST 化；前端类型由 `openapi-typescript` 生成，禁止手写。取代旧前端手抄 `type.ts`。
5. **错误模型**：HTTP 状态码与 `code` 同源，业务语义码 `1xxx`，响应带 `traceId`；前端统一双通道归一。取代旧「一律 HTTP 200」。
6. **认证**：JWT（1h，剩余 < 15m 通过 `X-New-Token` 续期）+ Redis 会话 + `jti/pv`，支持强退、改密、权限变更即时生效。
7. **模块**：旧 14 个 `base-*` 合并为 9 个 `framework-*`，业务 3 个 `module-*`（system/monitor/job），业务模块零互相依赖，跨模块走事件。
8. **任务**：内置调度（Spring TaskScheduler + `sys_job` + DB 乐观锁抢占），取代外部 Snail Job 外链，任务页面真正可用。
9. **附件**：存储抽象为 `local` / S3 兼容（MinIO/OSS/COS），HMAC 签名短链下载；本地可完整联调。
10. **数据**：雪花 bigint（JSON 字符串）、`tinyint` 状态、`datetime(3)`、唯一索引全生命周期、公告受众独立表、Flyway 管结构演进。
11. **标识符**：`admin / 123456` 首登强制改密；权限种子与 03 文档清单一致。
12. **范围收敛**：App 端接口、旧数据迁移、数据权限本期不做，只留扩展点。

## 相对参考仓的改进点

| # | 旧状态 | 新方案 |
| --- | --- | --- |
| 1 | 后端只校验角色，前端单独维护按钮 perms | 同一权限字符串两端共用，服务端兜底 |
| 2 | 前端手写接口类型，易漂移 | OpenAPI 生成 + CI diff |
| 3 | URL 风格混杂（单数/驼峰/动词/状态入路径） | `/api/v1` + 复数 + 状态入 body |
| 4 | 14 个 base 模块，登记成本高 | 9 个 framework 模块，边界更清晰 |
| 5 | 定时任务依赖外部调度中心，页面只是外链 | 内置调度 + 任务日志闭环 |
| 6 | 业务错误一律 HTTP 200 | 状态码与 code 同源，便于网关与 APM |
| 7 | 附件绑定阿里云 SDK | S3 协议抽象，本地 MinIO 可跑 |
| 8 | 验证码接口返回第三方结构 | 统一 envelope |
| 9 | 状态用 `'0'/'1'` 字符串，布尔用字符串 | `tinyint` + 原生 boolean |
| 10 | 手写 `upgrade-*.sql` | Flyway 版本化迁移 |
| 11 | 公告受众只有单一 `user_scope` | `sys_notice_target` 支持部门/角色/用户 |
| 12 | 用户部门仅靠关联表，范围查询弱 | 部门 `path` 物化路径 |

## 契约状态

- 当前 **v0.9.0-draft**，`openapi.yaml` 已通过 `openapi-spec-validator` 校验（141 operations，引用全部可解析）。
- **冻结条件**：原型设计师确认信息架构与字段后，架构师发布 **v1.0.0**；冻结前的改动直接改文档，冻结后走 03 文档第 11 节流程。
- 每个 operation 的 `x-permission` 即权限标识；`anonymous` 为免登录，`authenticated` 为仅需登录。

## 上手顺序

- 后端工程师：读 02（模块与目录）→ 03（第 1–6 节约定与权限）→ 04 + schema.sql → 05 的 P0。
- 前端工程师：读 03（第 1–5 节、第 7 节 WS）→ 02 的前端目录与依赖规则 → 05 的 P0；`npm run gen:api` 从契约生成类型。
- 评审时优先看 ADR（01 第 3 节）与契约变更记录（03 第 11 节）。

## 约定

- 本目录是架构产出，不含业务实现代码；`schema.sql` 与 `openapi.yaml` 属于契约/数据基线，随实现迁入后端仓的 `deploy/db/` 与 `docs/`。
- 文档与契约不一致时，以 `openapi.yaml` 与 03 文档为准；表结构以 `schema.sql` 为准。
