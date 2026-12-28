# 03 接口契约

> 契约版本：**v1.1.0（2026-12-28 小团队体验增量，兼容 v1.0.5）**（机器可读文件：[openapi.yaml](./openapi.yaml)，`info.version=1.1.0`）
> 冻结依据：原型侧《需求与范围 v1.0》《信息架构与页面清单 v1.0》与 7 页可交互原型；C1–C6 对齐结论见 1.1，联调差异裁决见 1.2、1.4、1.5。
> 冻结后新增走「只增不改」，破坏性变更走第 11 节流程；移动端 `/app/**`、数据级（部门）权限、旧库迁移仍为扩展点，不纳入 v1.x。

## 1. 传输与通用约定

| 项 | 约定 |
| --- | --- |
| Base URL | `http://{host}:8085/api/v1`；开发期前端 `/api/v1` 由 Vite 代理直转，不做 rewrite |
| 协议 | HTTP/1.1 + HTTPS（生产由 nginx 终结）；WebSocket `/ws` |
| Content-Type | 请求 `application/json;charset=UTF-8`；上传 `multipart/form-data`；下载返回二进制流 |
| 字段命名 | JSON 一律 `camelCase`；数据库 `snake_case`，由 MyBatis-Plus 映射 |
| 主键 | 统一 `string`（雪花 ID 19 位，禁止按 number 处理） |
| 时间 | ISO-8601 带时区偏移，如 `2026-12-27T22:10:00+08:00`；仅日期用 `yyyy-MM-dd` |
| 状态 | `tinyint`：`0` 正常 / `1` 停用；不再使用 `'0'/'1'` 字符串 |
| 布尔 | 原生 `true/false`；不再使用 `'1'/'0'` |
| 空值 | 空集合返回 `[]`，不返回 `null`；无数据对象返回 `null` |
| 编码 | UTF-8；响应头 `Content-Type` 带 charset；下载文件名用 RFC 5987 `filename*=UTF-8''...` |
| 幂等 | 写端点支持可选 `Idempotency-Key`（同 key 10 分钟内重复请求返回首次结果）；后端另有 5 秒防重提交兜底 |
| 请求头 | `Authorization: Bearer <token>`、`X-Client-Type: web`（缺省 `web`）、`X-Trace-Id`（可选，服务端生成并回写响应头） |
| 跨域 | 白名单由 `app.cors.allowed-origins` 配置，开发默认 `http://localhost:90,http://localhost:9090`；生产通过环境变量注入，禁止 `*` 与携带凭证 |

统一响应体：

```json
{
  "code": 200,
  "msg": "成功",
  "data": {},
  "traceId": "7f3c1a9e2b4d4e10"
}
```

- `code`：见第 4 节；与 HTTP 状态码同源（业务语义码 `1xxx` 除外，见 4.2）。
- `msg`：面向用户的中文提示，前端可直接展示；技术细节只进日志。
- `traceId`：贯穿日志与响应，用于报障定位。
- 分页数据形如：

```json
{
  "code": 200,
  "msg": "成功",
  "data": {
    "records": [],
    "total": 0,
    "pageNum": 1,
    "pageSize": 10,
    "pages": 0
  },
  "traceId": "7f3c1a9e2b4d4e10"
}
```

## 1.1 与原型 v1.0 对齐结论（C1–C6）

| 编号 | 冻结结论 | 落地方式 |
| --- | --- | --- |
| C1 | 写接口一律按 perms 鉴权 | 所有管理类非 GET operation 挂 `@PreAuthorize("hasAuthority('<perms>')")`；管理类读接口同样要求 `read` perms；仅认证类（auth、profile、dashboard、inbox、view-tabs、sessions、附件回显/下载链接/业务解绑）只需登录。缺权限统一 403。 |
| C2 | 权限变更后的刷新口径 | 前端收到 WS `PERMISSION_CHANGED` 或点击「数据更新」后调用 `POST /auth/reload`（对应原型 `system/auth/reloadData`）；服务端按库重新装配会话并**返回最新 `AuthProfile`**；前端替换 user/permission store、重建动态路由、清理失效标签；**不退出登录、不更换 token**（剩余有效期 < 15m 时响应头照常续期），`permissionUpdate` 复位。 |
| C3 | 工作台聚合接口 | 新增 `GET /dashboard/summary?trendDays=7`，一次返回统计卡片、登录趋势、最新公告、最近登录，替代原型用 `user/page` + `log/login/page` + `loggedUser` + `notice/unread/count` 四请求拼装；`recentLogins` 仅在调用方有 `system:log:read` 时返回，否则 `[]`。 |
| C4 | 公告定时发布 | 支持。`NoticeSave.scheduledPublishTime` 传入即进入 `status=3 待发布`；平台内部调度每 60 秒扫描 `status=3 AND scheduled_publish_time <= now()`，以条件更新置为已发布并写 `release_time`，提交后 WS 推送。不依赖 snail-job，无需在外部调度中心配置。 |
| C5 | perms 命名补齐 | v1.0.5 为 51 个，v1.1 新增 13 个至 64 个（App 版本 5 个已于 v1.0.5 移出本期），见 5.1；动作词表固定 kebab-case。原型文案映射：`resetPwd`→`reset-password`、`forceLogout`→`force-logout`、`assignMenu`→`assign-menu`、`assignUser`→`assign-user`。菜单按钮种子按词表生成。 |
| C6 | 附件分片与签名有效期 | 普通上传单文件 ≤100MB；分片固定 5MB（可配 1–20MB），单文件 ≤2GB、分片数 ≤400；私密签名 URL 默认 3600 秒、最小 60 秒、最大 30 天；在线预览短链默认 600 秒；公开附件 `path=` 链接长期有效但校验行级 `isPublic`。 |

## 1.2 联调差异裁决（v1.0.1）

| # | 差异 | 裁决 | 对前后端的影响 |
| --- | --- | --- | --- |
| 1 | `/dashboard/summary`、公告、附件、日志、监控、导入导出未实现（P1） | **契约保持**，不降级、不删除；在 1.3 标注实现状态 | 前端按契约开发并用 mock 联调；后端已在 P1 补齐，契约不变 |
| 2 | `profile` 未返回 `theme`，主题存 `sys_setting` 的 `user_theme:{userId}` | **增补**：`AuthProfile.theme` 返回主题对象；后端从该配置键读取，未设置返回默认主题；`PUT /profile/theme` 不变 | 前端登录后直接用 `profile.theme` 初始化，少一次请求；后端补字段（可空兼容） |
| 3 | `profile.roles[].menuIds` 恒为空 | **不填值**：会话角色改用精简结构 `ProfileRole`（`id/name/code/status`，无 `menuIds`）；`menuIds` 只在角色详情接口返回 | 前端类型收窄，禁止依赖会话角色的 `menuIds`；需要菜单权限用 `permissions` |
| 4 | CORS 默认只放行 90 | **改为可配置白名单**：`app.cors.allowed-origins`，默认包含 90 与 9090；生产走环境变量 | 后端改配置项；前端多端口开发无需改代码 |
| 5 | `pageSize` 上限 100，超限返回「请求参数不合法」 | ~~**契约明确**：HTTP 400、`code=400`、`msg=请求参数不合法`，不返回字段级 `errors`~~ → **v1.0.4 修正**：以实现为准，字段级 `data=[{field,message}]`，见 1.6 第 3 项 | 前端分页组件上限 100；按字段级错误提示 |
| 6 | 字典为 Redis + 进程内两级缓存，直接改库不失效 | **写入文档**：直连数据库修改字典/设置属于不支持操作；必须调用「刷新缓存」（`system:dict:reload`）或重启 | 运维按文档执行；后端不新增自动监听（避免 binlog 依赖） |
| 7 | 验证码 `backgroundImage`/`templateImage` 已是完整 data URI | **明确字段语义**：两者均为 `data:image/...;base64,...` 完整串，可直接作为 `img src`；`data` 为滑块校验原始结构 | 前端不再拼接前缀；类型生成后按 string 处理 |
| 8 | 一次性令牌实际为 GET，POST 返回 405 | **统一为 GET** `/auth/once-token`；其他方法 405 | 前端确认用 GET；后端保持 |
| 9 | 验证码实际仅实现 `SLIDER` | **契约收敛**：`type` 枚举固定 `SLIDER`，`/auth/captcha/options` 只返回 SLIDER；新增类型需升小版本并同步前端组件 | 前端只渲染滑块；不要按类型做分支预留 |

### 1.3 实现状态（v1.0.5 时点）

**P1 已交付**：`/dashboard/summary`、`/system/notices/**`、`/system/inbox/**`、`/system/attachments/**`、`/system/logs/**`、`/monitor/**`、用户/部门/岗位导入导出均已实现，无 pending 端点。v1.0.3 的公告重发、会话角色字段删除、分页字段级错误、主题结构归一、强退语义、任务外链说明均已按本版落地；v1.0.4 按实现校正三处表述；v1.0.5 将 App 版本移出本期（表保留、无端点）、明确字典刷新独立权限、补充旧主题 ETL，**除 App 版本端点/权限外无其他删除**。后续如出现延期，只更新本节状态，不改契约。

### 1.4 联调差异裁决（v1.0.2）

| # | 差异 | 裁决 | 对前后端的影响 |
| --- | --- | --- | --- |
| 1 | WebSocket 实际为 `/api/v1/ws?token=`（受 context-path 影响） | **契约对齐实现**：WS 与 REST 共用 `/api/v1`，地址改为 `ws://{host}:8085/api/v1/ws?token=`；前端代理必须开启 `ws: true` 且不 rewrite，生产 nginx 必须透传 `Upgrade`/`Connection` | 前端改 WS 地址与代理配置；nginx 增加 Upgrade 头；REST 无变化 |
| 2 | `profile.theme` 为新增字段 | **确认已定义**：v1.0.1 已在 `AuthProfile` 定义 `theme`，v1.0.2 确认后端实现一致（未设置返回默认主题对象） | 前端可直接读取；无需改动 |
| 3 | `/system/logs/types` 返回 `[{value,label}]` | **确认契约一致**：`LogTypeOption` 为 `{value:typeCode,label}` | 前端按数组渲染；无改动 |
| 4 | 附件仅本地存储 `storageType=local` | **能力声明**：枚举保留 `local`/`s3`，v1.0.2 仅 `local` 可用；S3/OSS 计划 P3 启用，前端不得假设当前一定有 `s3` | 前端展示按返回值；后端 P3 补实现，契约不破坏 |
| 5 | 登录日志 `region` 为 null（无 IP 归属地库） | **允许为空**：`region` 改为 `string \| null`（登录/操作日志、在线用户、我的设备、工作台最近登录同此约定），前端显示 `-` | 前端类型加 null 判断；后端保持 null |
| 6 | 导入结果 `{successCount,failCount,errors[]}` | **确认契约一致**：`ImportResult` 结构与字段名不变，`errors[]` 元素为 `{row,message}` | 前端直接消费；无改动 |

> 1.2 为 v1.0.1 时点裁决；其中第 5 项（分页上限错误）已被 v1.0.4 修正为「字段级错误位于 `data` 本身」，最终口径以 1.6 为准。

### 1.5 收口裁决（v1.0.3）

| # | 差异 | 裁决 | 对前后端的影响 |
| --- | --- | --- | --- |
| 1 | 公告撤回后不能重新发布 | **允许重发并明确状态机**：`0草稿/1已发布/2已撤回/3待发布`；`0/2/3 → 1` 可发布或重发，`1 → 2` 可撤回；发布/撤回同态重复调用为 200 幂等；已发布编辑/删除返回 1016（v1.0.4 统一，详见 1.6）。重新发布更新 `releaseTime`、保留已读记录并重新推送 WS `NOTICE` | 后端放开 `2→1` 并补校验；前端已发布态禁用编辑/删除，撤回后显示「重新发布」 |
| 2 | `AuthProfile.roles` 含 `menuIds` | **使用 `ProfileRole`（id/name/code/status）**，实现删除该字段；`Role.menuIds` 仅角色详情返回 | 前端会话角色不再有 `menuIds`；需重新生成类型 |
| 3 | `pageSize` 超限错误结构 | **以实现为准**：HTTP 400、`code=400`、`msg=请求参数不合法`，字段级错误位于 `data` 本身：`[{field:"pageSize",message:"每页条数最大为 100"}]`（**不是 `data.errors`**，v1.0.4 更正） | 前端取字段级提示，不再只读 `msg` |
| 4 | 主题存储键与结构 | **统一** `sys_setting.setting_key = user_theme:{userId}`，结构 `{mode,colorPrimary}`；读取兼容旧 `{dark,primaryColor}` 并在服务端归一化，写入只写新结构 | 前端按新结构读写；旧用户主题自动兼容，无需迁移 |
| 5 | 强退行为 | **仅删除选中会话**；删除后该用户仍有其他会话时不推送、不断开；仅当已无其他会话时才推送 `FORCE_LOGOUT` 并以 4002 关闭 WS | 后端按会话集合处理；前端 4002 统一回登录页，避免误踢其他设备 |
| 6 | 任务入口与 WS 重连 | `/monitor/job` 是前端路由/菜单外链，指向外部 snail-job，**本服务不实现任务接口**；WS 断线由前端指数退避重连，服务端不维护离线队列、不补发历史消息 | 前端不要请求 `/api/v1/monitor/job`；重连后主动拉 `profile` 与未读数补齐状态 |

### 1.6 收口裁决（v1.0.4，联调最终版）

| # | 差异 | 裁决 | 对前后端的影响 |
| --- | --- | --- | --- |
| 1 | 已发布公告编辑/删除实际返回 1016（「已发布公告不允许编辑/删除，请先撤回」），契约写 1023 | **以实现为准**：统一用 **1016**（409，「当前状态不允许该操作」），固定文案「已发布公告不允许编辑/删除，请先撤回」；**v1.0.3 新增的 1023 废止**（未有任何实现使用，同一 409 语义无须两个码） | 前端只需处理 409/1016；后端不改代码；类型与错误码映射表删除 1023 |
| 2 | 已发布再次发布、已撤回再次撤回实际返回 200，契约写 1016 | **明确幂等语义**：处于目标状态时重复调用返回 200 空操作——`status=1` 再发布：不改 `releaseTime`、不重复推送 `NOTICE`；`status=2` 再撤回：状态与已读记录不变。1016 仅用于真正非法迁移（如撤回草稿/待发布） | 前端可重复点击、可安全重试；不需要弹错，按成功刷新详情 |
| 3 | 字段级错误实际位于 `data: [{field,message}]`，契约写 `data.errors` | **以实现为准**：`data` 本身即字段级错误数组 `[{field,message}]`；分页超限示例 `[{field:"pageSize",message:"每页条数最大为 100"}]`；前端可同时兼容 `data` 与 `data.errors` 两种形态（过渡期） | 前端统一读 `data`，保留对 `data.errors` 的兜底；后端不改 |
| 4 | 主题旧数据归一化归属 | **确认由后端保证**：`GET /profile` 与 `PUT /profile/theme` 均返回/落库新结构 `{mode,colorPrimary}`，旧 `{dark,primaryColor}` 由服务端归一（147 项冒烟含旧键迁移用例） | 前端只按新结构处理；不需要任何旧键分支 |

### 1.7 范围校正（v1.0.5）

| # | 项 | 裁决 | 对前后端的影响 |
| --- | --- | --- | --- |
| 1 | 字典刷新缓存复用了 `system:dict:update` | **拆为独立权限 `system:dict:reload`**：刷新缓存只要求 reload，字典类型/数据编辑仍要求 `system:dict:update`；两者不互相隐含 | 后端把 `POST /system/dict-types/cache/reload` 的 `@PreAuthorize` 改为 `hasAuthority('system:dict:reload')`；菜单种子已含该按钮权限；前端刷新按钮使用 `v-perm="system:dict:reload"` |
| 2 | App 版本在契约中仍有端点与权限，但实现未落地 | **移出本期契约**：删除 `/system/app-versions/**` 5 个路径（7 个 operation）与 5 个 `system:app-version:*` 权限；`sys_app_version` 表保留但标注“未启用”，后续升版再恢复 | 前端不生成、不调用该域；后端无改动（本就没有 Controller）；数据表保留避免未来加表 |
| 3 | 旧主题未给出可执行迁移方案 | **补充 ETL**：从旧 `sys_user.theme`（全量外观 JSON）抽取 `mode`/`colorPrimary` 写入 `sys_setting.user_theme:{userId}`；旧数据未存 `themeMode` 时 mode 默认 `light`，仅迁移主色与模式，布局等其余项不迁移；脚本见 [etl/legacy-user-theme-v1.0.5.sql](./etl/legacy-user-theme-v1.0.5.sql) | 后端无需改代码；迁移由 DBA 一次性执行，幂等可重跑；旧库迁移仍属扩展点 |
| 4 | 各仓库存放的契约副本版本不一 | **以共享目录为权威**：`/home/trae/lihua-next/architecture/`（v1.0.5）；`backend/docs/architecture` 与 `web/openapi.yaml` 仅是历史快照，联调前必须替换为 v1.0.5 或删除 | 前端 `gen:api` 应指向 v1.0.5 文件；避免按旧快照生成 App 版本类型或 `data.errors` |

### 1.8 小团队体验裁决（v1.1.0，V1.1-C1 ~ C9）

| 编号 | 裁决 | 落地方式 |
| --- | --- | --- |
| V1.1-C1 | **新增 `/system/directory/**`，不复用 `/system/users/options`**；读接口要求 `system:directory:read`，完整手机号另需 `system:directory:contact` | 目录数据与用户管理解耦，不要求 `system:user:read`；旧角色需用 role 模板或手工授权后才看到成员入口（与设计 8.5 一致） |
| V1.1-C2 | **复用 `sys_attachment` 物理存储、秒传与分片**，只新增业务归属表 | `sys_file_item.attachment_id` 引用附件；不修改 `sys_attachment` 任何字段 |
| V1.1-C3 | **本期单范围 + 继承**；不建 `sys_file_scope` | 子文件夹/文件可沿用父级有效范围，或收窄；多范围（一个对象给多个部门/角色）留 P1，届时再加表 |
| V1.1-C4 | **待办行级权限：指派人/创建人/`manage`；服务端过滤** | `scope=all` 需要 `system:todo:manage`；删除仅创建人或 manage；指派他人需要 `system:todo:assign`；越权查询返回空集 |
| V1.1-C5 | **扩展 `/dashboard/summary`，不拆接口** | 新增可选 `todos` 与 `recentUpdates`；旧客户端忽略未知字段，旧字段与 required 不变 |
| V1.1-C6 | **新增 `GET /search`**，六类聚合；小团队用 LIKE 可接受 | 按权限裁剪类别；keyword 1–50，limit 默认 5；不做拼音/分词，留 P1 |
| V1.1-C7 | **后端提供只读角色模板** | `GET /system/role-templates`，复用 `system:role:read`；模板编码 `admin/member/readonly`（与既有 `super_admin` 同为无前缀风格，不采用 `ROLE_*`） |
| V1.1-C8 | **日志摘要先由前端映射，v1.1 不改契约字段** | 不新增 VO 字段或列；若前端无法稳定映射，v1.2 再加可空字段 |
| V1.1-C9 | **常用筛选/列设置首版本地存储**，不建 `sys_user_view`、不提供接口 | localStorage 带版本号；跨设备同步留 P1，届时按 04 文档预留结构再加表 |

补充裁决：

- **待办权限比设计建议多 2 个**：为保证 v1.0.5 C1「写操作必须 perms」，新增 `system:todo:update`、`system:todo:delete`；`assign/manage` 仍作为服务级能力。
- **成员卡片不引入数据级权限**：只按角色 + `system:directory:contact` 字段脱敏；部门数据范围仅用于共享文件，不用于通讯录。
- **版本号采用 v1.1.0**（用户口径），设计文档 §8.7 的 v1.2 不再使用。

### 1.9 勘误：菜单节点 69 与 85（2026-12-28，不升契约版本）

- 设计稿（`design-v1.1` §3.1/§3.6）与部分评审材料中的「69 节点权限树」是 **v1.0 基线**：51 按钮 + 14 页面 + 3 目录 + 1 外链。
- v1.1 新增 16 个节点（3 页面 + 13 按钮），**实际种子为 85**：`V1` 69 + `V3` 16；权限总数 64（51 + 13）。
- 角色模板的 `nodeCount` 是**按模板集合实时计算**：`admin` 为 85，`member`/`readonly` 为各自子集；前端与验收文档不得写死 69。
- 本次不新增/删除节点与端点，仅同步文档、种子注释与排序基线（V4 只改 `sort`）；`openapi.yaml` 内容未变，契约版本保持 **v1.1.0**；以 `schema.sql` 与 `V3/V4` 为实际值。

## 2. 鉴权与会话

### 2.1 登录

`POST /auth/login`（免登录，限流 5 次/分钟/IP）

```json
{
  "username": "admin",
  "password": "123456",
  "captchaId": "c-8f2a",
  "captchaVerification": "track-json"
}
```

- `captchaId` / `captchaVerification` 仅在系统设置开启验证码时必填。
- 当前仅实现 `SLIDER`；`backgroundImage`、`templateImage` 为完整 data URI，可直接作为 `img src`；`data` 为滑块校验原始结构。
- 成功返回：

```json
{
  "code": 200,
  "msg": "成功",
  "data": {
    "token": "eyJhbGciOiJIUzI1NiJ9...",
    "expiresIn": 3600,
    "mustChangePassword": false
  },
  "traceId": "7f3c1a9e2b4d4e10"
}
```

- 失败：`1001` 用户名或密码错误、`1002` 账号锁定、`1003` 账号停用、`1005` 验证码错误。
- 登录成功后前端必须调用 `GET /profile` 获取路由与权限，不得把权限写死在前端。

### 2.2 携带与续期

- 所有受保护端点要求 `Authorization: Bearer <token>`。
- token 有效期 1h；剩余有效期 < 15m 时，任意成功响应会在响应头返回：
  - `X-New-Token: <新 token>`
  - `X-Token-Expires-In: 3600`
- 前端拦截器发现 `X-New-Token` 即替换本地 token，无需额外请求。
- token 携带 `jti`（会话标识）与 `pv`（权限版本）；服务端校验 Redis 会话存在，`pv` 落后则重新装配权限。

### 2.3 登出、强退、一次性令牌

| 端点 | 说明 |
| --- | --- |
| `POST /auth/logout` | 删除当前 `jti` 会话并记登录日志；幂等，已失效 token 调用同样返回 200 |
| 强退（管理员） | `DELETE /monitor/logged-users` 仅删除 body 中 `cacheKeys` 对应会话；若该用户仍有其他会话，不推送、不断开；仅当已无其他会话时推送 WS `FORCE_LOGOUT` 并以 4002 关闭连接 |
| `GET /auth/once-token` | 返回 60 秒有效的一次性令牌，用于重置密码、删除角色等高风险操作，放在 `X-Once-Token` 头；**仅支持 GET**，其他方法 405 |
| `POST /auth/reload` | 重新装配当前会话并返回最新 `AuthProfile`（对应原型 `system/auth/reloadData`），用于权限变更后的「数据更新」；不登出、不换 token |
| `POST /auth/unlock` | 锁屏解锁：校验当前账号密码，成功返回 200；锁屏状态由前端本地维护，服务端只做密码校验与限流 |
| `GET /profile/sessions` | 我的登录设备（P1）：列出本人所有 `jti` 会话，标记当前设备 |
| `DELETE /profile/sessions/{cacheKey}` | 下线本人指定设备（P1）；不支持删除他人会话，管理员走强退端点 |

### 2.4 匿名白名单

`/auth/login`、`/auth/register`、`/auth/captcha*`、`/open/**`、`/actuator/health`、`/v3/api-docs/**`、`/swagger-ui/**`、`/ws`。其余一律要求认证；匿名端点新增必须在 `SecurityConfig` 显式登记，禁止用通配符放宽。

## 3. 请求约定（分页、查询、校验）

- 分页请求放在 **POST body**（便于传复合筛选），字段 `pageNum`（默认 1，上限 9999）、`pageSize`（默认 10，上限 100）。`pageSize > 100` 返回 HTTP 400、`code=400`、`msg=请求参数不合法`，**字段级错误位于 `data` 本身**：`[{field:"pageSize",message:"每页条数最大为 100"}]`（不是 `data.errors`）。
- 列表类小数据（树、选项）用 GET，不返回分页结构。
- 排序固定：`sort asc, create_time desc`（或业务定义），**不接受前端任意排序字段**，避免 SQL 注入与索引失效。
- 校验分组：`CreateGroup` / `UpdateGroup` / `QueryGroup`；新增不校验 id，更新必校验 id。
- 字段级错误返回 400，`data` 为 `[{field, message}]`，前端定位到表单项；过渡期前端可同时兼容 `data` 与 `data.errors` 两种形态。

## 4. 响应码与错误模型

### 4.1 通用码（与 HTTP 状态码一致）

| code | HTTP | 语义 | 前端处理 |
| --- | --- | --- | --- |
| 200 | 200 | 成功 | 取 `data` |
| 400 | 400 | 参数/校验失败 | 展示 `msg`；字段级错误在 `data`（数组）时定位字段 |
| 401 | 401 | 未认证 / 登录过期 / token 无效 | 清理登录态，跳登录页（并发请求只执行一次） |
| 403 | 403 | 权限不足 | 提示无权限，不跳转 |
| 404 | 404 | 资源不存在 | 提示 |
| 405 | 405 | 方法不允许 | 提示（属开发期错误） |
| 409 | 409 | 资源冲突（唯一键、状态机不允许） | 提示 `msg` |
| 429 | 429 | 触发限流 | 按 `Retry-After` 秒数倒计时后重试 |
| 451 | 451 | IP 不在允许范围 | 跳「访问受限」页 |
| 500 | 500 | 未预期异常 | 提示 + 展示 traceId |
| 503 | 503 | 依赖不可用（Redis/DB/对象存储） | 提示稍后重试 |

> 与旧系统差异：旧系统所有错误一律 HTTP 200。新系统状态码与 `code` 同源，前端**必须**同时处理成功与错误两个分支，统一走 `normalizeError()`。

### 4.2 业务语义码（`1xxx`，HTTP 按其类别映射）

| code | HTTP | 语义 | 使用场景 |
| --- | --- | --- | --- |
| 1001 | 401 | 用户名或密码错误 | 登录 |
| 1002 | 401 | 账号已锁定 | 登录（连续失败） |
| 1003 | 401 | 账号已停用 | 登录 |
| 1004 | 401 | 密码已过期，需修改 | 登录（定期改密开启） |
| 1005 | 400 | 验证码错误或已过期 | 登录/注册 |
| 1006 | 409 | 用户名已存在 | 新增用户/注册 |
| 1007 | 409 | 邮箱已存在 | 新增用户 |
| 1008 | 409 | 手机号已存在 | 新增用户 |
| 1009 | 400 | 原密码错误 | 修改密码 |
| 1010 | 409 | 角色编码已存在 | 角色保存 |
| 1011 | 409 | 部门编码已存在 | 部门保存 |
| 1012 | 409 | 岗位编码已存在 | 岗位保存 |
| 1013 | 409 | 字典编码已存在 | 字典类型保存 |
| 1014 | 409 | 存在子节点，不能删除 | 部门/菜单删除 |
| 1015 | 409 | 数据已被引用，不能删除 | 角色/岗位/字典删除 |
| 1016 | 409 | 当前状态不允许该操作 | 公告编辑/删除（已发布）、公告撤回（草稿/待发布）、版本发布 |
| 1017 | 404 | 附件不存在或已失效 | 下载/预览 |
| 1018 | 403 | 下载链接已过期或签名无效 | 附件下载 |
| 1019 | 400 | 任务处理器不存在 | 定时任务保存/手动执行 |
| 1020 | 409 | 任务正在执行 | 手动触发 |
| 1021 | 403 | 一次性令牌无效或已使用 | 高风险操作 |
| 1022 | 400 | 定时发布时间必须晚于当前时间 | 公告定时发布 |
| 1024 | 409 | 共享文件可见范围不能宽于上级 | 新建/移动文件夹、调整文件范围 |

> `1023`（公告已发布，请先撤回）于 v1.0.3 引入、从未被实现使用，**v1.0.4 废止**；已发布公告编辑/删除统一走 `1016`，文案固定「已发布公告不允许编辑/删除，请先撤回」。错误码表不保留空号复用。

- 错误码只增不改；新增需同步本文档、`openapi.yaml` 对应响应说明与前端错误码映射表，并通知前端。
- 后端禁止把异常堆栈、SQL、表名放进 `msg`。

## 5. 权限标识规范

格式：`{domain}:{resource}:{action}`，全小写，Kebab 用于多词动作（`force-logout`、`reset-password`）。

- `domain`：`system`（平台业务）、`monitor`（监控运维）。
- `action` 词表固定：`read`、`create`、`update`、`delete`、`export`、`import`、`upload`、`assign`、`assign-menu`、`assign-user`、`reset-password`、`force-logout`、`publish`、`revoke`、`run`、`reload`。
- 权限标识存在 `sys_menu.perms`（`menu_type=button`），角色勾选菜单时一并授权；`super_admin` 角色装配全量权限，代码不写角色特判。
- 前端 `v-perm` 与后端 `@PreAuthorize` **必须使用同一字符串**；新增端点未挂权限标识视为缺陷。

### 5.1 权限清单

| 域 | 权限标识 | 说明 |
| --- | --- | --- |
| 用户 | `system:user:read` | 列表/详情/选项 |
| | `system:user:create` | 新增 |
| | `system:user:update` | 编辑/改状态 |
| | `system:user:delete` | 删除 |
| | `system:user:reset-password` | 重置密码 |
| | `system:user:import` / `system:user:export` | 导入/导出 |
| 角色 | `system:role:read` / `create` / `update` / `delete` | CRUD |
| | `system:role:assign-menu` | 分配菜单权限 |
| | `system:role:assign-user` | 授权用户 |
| 菜单 | `system:menu:read` / `create` / `update` / `delete` | 菜单与按钮权限维护 |
| 部门 | `system:dept:read` / `create` / `update` / `delete` / `export` | |
| 岗位 | `system:post:read` / `create` / `update` / `delete` / `export` | |
| 字典 | `system:dict:read` / `create` / `update` / `delete` / `reload` | 类型与数据共用；`reload` 仅刷新缓存，不隐含编辑权 |
| 公告 | `system:notice:read` / `create` / `update` / `delete` / `publish` / `revoke` | |
| 附件 | `system:attachment:read` / `upload` / `delete` | 业务组件上传需 `upload` |
| 日志 | `system:log:read` / `delete` / `export` | 操作日志与登录日志共用 |
| 设置 | `system:setting:read` / `update` | |
| 待办（v1.1） | `system:todo:read` / `create` / `update` / `delete` / `assign` / `manage` | `assign`、`manage` 为服务级校验 |
| 共享文件（v1.1） | `system:file:read` / `upload` / `update` / `delete` / `manage` | `manage` 为服务级校验 |
| 通讯录（v1.1） | `system:directory:read` / `contact` | `contact` 控制完整手机号与导出 |
| 在线用户 | `monitor:logged-user:read` / `monitor:logged-user:force-logout` | |
| 缓存 | `monitor:cache:read` / `monitor:cache:delete` | |
| 服务 | `monitor:server:read` | |

统计：全量 **64 个**（system 59 + monitor 5；v1.1 新增 13 个）。其中 61 个直接出现在 `openapi.yaml` 的 `x-permission`，3 个为服务级权限（`system:todo:assign`、`system:todo:manage`、`system:file:manage`），列于 `x-service-permissions`。v1.0.5 起 App 版本 5 个权限移出本期，`sys_app_version` 表保留但未启用。

菜单节点：v1.1 种子共 **85 个**（v1.0 基线 69 + v1.1 新增 16），与 `schema.sql` / `flyway/V3__team_collab.sql` 一致；节点数只用于展示，权限判定以 `perms` 为准。

说明：字典数据读取、当前用户信息、个人中心、多标签、通知收件箱、工作台聚合、我的登录设备不需要权限标识（登录即可）。定时任务管理沿用 snail-job 外链，**不定义 `monitor:job:*` 权限**；App 版本不定义 `system:app-version:*` 权限。

## 6. 端点清单

> 「旧端点」列为参考仓实际路径，用于对照与迁移评估；新系统不保留旧路径。
> 权限列写「登录」表示仅需认证。

### 6.0 工作台

| 方法 | 路径 | 权限 | 说明 | 旧端点 |
| --- | --- | --- | --- | --- |
| GET | `/dashboard/summary` | 登录 | 工作台聚合：统计卡片、登录趋势（`trendDays` 7–30）、最新公告、最近登录 | 原型由 4 个接口拼装 |

> 聚合指标对所有登录用户开放；`recentLogins` 仅当调用方拥有 `system:log:read` 时返回，否则为空数组。

### 6.1 认证与个人中心

| 方法 | 路径 | 权限 | 说明 | 旧端点 |
| --- | --- | --- | --- | --- |
| POST | `/auth/login` | 免登录 | 登录 | `POST system/auth/login` |
| POST | `/auth/logout` | 登录 | 登出 | `POST /logout` |
| POST | `/auth/register` | 免登录 | 自助注册（开关控制） | `POST system/auth/register` |
| POST | `/auth/captcha` | 免登录 | 生成验证码（仅 SLIDER，返回完整 data URI） | `POST captcha/get` |
| GET | `/auth/captcha/options` | 免登录 | 验证码类型选项（仅 SLIDER） | `GET captcha/type/options` |
| GET | `/auth/once-token` | 登录 | 一次性令牌 | `GET system/auth/onceToken` |
| POST | `/auth/reload` | 登录 | 重新装配会话并返回最新 AuthProfile | `POST system/auth/reloadData` |
| POST | `/auth/unlock` | 登录 | 锁屏解锁（校验密码） | — |
| GET | `/profile` | 登录 | 用户信息 + 角色 + 权限 + 路由 + 部门 + 岗位 + 多标签 + **主题** + 权限版本 | `GET system/profile/info` |
| GET | `/profile/check` | 登录 | 登录后检查项（密码过期等） | `GET system/profile/postLoginCheck` |
| PUT | `/profile/basics` | 登录 | 修改昵称/头像/性别/邮箱/手机 | `POST system/profile/basics` |
| PUT | `/profile/password` | 登录 | 修改密码 | `POST system/profile/password` |
| PUT | `/profile/theme` | 登录 | 保存主题配置 | `POST system/profile/theme` |
| PUT | `/profile/default-dept/{deptId}` | 登录 | 设置默认部门 | `POST system/profile/default/{id}` |
| PUT | `/system/view-tabs/{menuId}` | 登录 | 固定/收藏标签 | `POST system/viewTab` |
| GET | `/profile/sessions` | 登录 | 我的登录设备（P1） | — |
| DELETE | `/profile/sessions/{cacheKey}` | 登录 | 下线本人指定设备（P1） | — |

### 6.2 用户

| 方法 | 路径 | 权限 | 说明 | 旧端点 |
| --- | --- | --- | --- | --- |
| POST | `/system/users/page` | `system:user:read` | 分页 | `POST system/user/page` |
| GET | `/system/users/{id}` | `system:user:read` | 详情（含部门/角色/岗位） | `GET system/user/{id}` |
| POST | `/system/users` | `system:user:create` | 新增 | `POST system/user` |
| PUT | `/system/users/{id}` | `system:user:update` | 编辑 | `POST system/user` |
| DELETE | `/system/users` | `system:user:delete` | 批量删除（body 为 id 数组） | `DELETE system/user` |
| PUT | `/system/users/{id}/status` | `system:user:update` | 启停（body `{status}`） | `PUT system/user/status/{id}/{status}` |
| POST | `/system/users/{id}/password/reset` | `system:user:reset-password` | 重置密码 | `POST system/user/resetPassword` |
| GET | `/open/users/availability` | 免登录（限流） | 用户名/邮箱/手机唯一性校验 | `GET system/user/checkUserName/**` |
| GET | `/system/users/options` | `system:user:read` | 按部门取用户选项 | `GET system/user/option/{deptId}` |
| POST | `/system/users/options` | `system:user:read` | 按 id 集合取用户选项 | `POST system/user/option` |
| POST | `/system/users/export` | `system:user:export` | 导出 Excel | `POST system/user/export` |
| GET | `/system/users/import-template` | `system:user:import` | 导入模板 | `GET system/user/exportTemplate` |
| POST | `/system/users/import` | `system:user:import` | 导入 Excel | `POST system/user/import` |

### 6.3 角色

| 方法 | 路径 | 权限 | 说明 | 旧端点 |
| --- | --- | --- | --- | --- |
| POST | `/system/roles/page` | `system:role:read` | 分页 | `POST system/role/page` |
| GET | `/system/roles/{id}` | `system:role:read` | 详情（含菜单 id） | `GET system/role/{id}` |
| POST | `/system/roles` | `system:role:create` | 新增 | `POST system/role` |
| PUT | `/system/roles/{id}` | `system:role:update` | 编辑 | `POST system/role` |
| DELETE | `/system/roles` | `system:role:delete` | 批量删除 | `DELETE system/role` |
| PUT | `/system/roles/{id}/status` | `system:role:update` | 启停 | `PUT system/role/status/{id}/{status}` |
| GET | `/system/roles/options` | `system:role:read` | 角色选项（`includeDisabled`） | `GET system/role/option` |
| GET | `/system/roles/{id}/menus` | `system:role:read` | 已授权菜单 id | — |
| PUT | `/system/roles/{id}/menus` | `system:role:assign-menu` | 覆盖式授权菜单 | 保存角色时携带 |
| POST | `/system/roles/{id}/users/page` | `system:role:assign-user` | 用户授权分页（含授权标记） | `POST system/role/user/{roleId}/page` |
| POST | `/system/roles/{id}/users` | `system:role:assign-user` | 批量授权 | `POST system/role/user/{roleId}` |
| DELETE | `/system/roles/{id}/users` | `system:role:assign-user` | 批量取消授权 | `DELETE system/role/user/{roleId}` |

### 6.4 菜单与按钮权限

| 方法 | 路径 | 权限 | 说明 | 旧端点 |
| --- | --- | --- | --- | --- |
| GET | `/system/menus/tree` | `system:menu:read` | 菜单树（可按名称/状态过滤） | `POST system/menu/list` |
| GET | `/system/menus/{id}` | `system:menu:read` | 详情 | `GET system/menu/{id}` |
| POST | `/system/menus` | `system:menu:create` | 新增（类型 directory/page/button/link） | `POST system/menu/{menuType}` |
| PUT | `/system/menus/{id}` | `system:menu:update` | 编辑 | 同上 |
| DELETE | `/system/menus` | `system:menu:delete` | 批量删除 | `DELETE system/menu` |
| PUT | `/system/menus/status` | `system:menu:update` | 批量启停（body `{ids,status}`） | `PUT system/menu/status/{status}` |
| GET | `/system/menus/options` | `system:menu:read` | 全量树选项 | `GET system/menu/option` |

### 6.5 部门与岗位

| 方法 | 路径 | 权限 | 说明 | 旧端点 |
| --- | --- | --- | --- | --- |
| GET | `/system/depts/tree` | `system:dept:read` | 部门树 | `POST system/dept/list` |
| GET | `/system/depts/{id}` | `system:dept:read` | 详情 | `GET system/dept/{id}` |
| POST | `/system/depts` | `system:dept:create` | 新增 | `POST system/dept` |
| PUT | `/system/depts/{id}` | `system:dept:update` | 编辑 | `POST system/dept` |
| DELETE | `/system/depts` | `system:dept:delete` | 批量删除 | `DELETE system/dept` |
| PUT | `/system/depts/{id}/status` | `system:dept:update` | 启停 | `PUT system/dept/status/{id}/{status}` |
| GET | `/system/depts/options` | `system:dept:read` | 部门选项 | `GET system/dept/option` |
| POST | `/system/depts/export` | `system:dept:export` | 导出 | `POST system/dept/export` |
| POST | `/system/posts/page` | `system:post:read` | 岗位分页 | `POST system/post/page` |
| GET | `/system/posts/{id}` | `system:post:read` | 详情 | `GET system/post/{id}` |
| POST | `/system/posts` | `system:post:create` | 新增 | `POST system/post` |
| PUT | `/system/posts/{id}` | `system:post:update` | 编辑 | `POST system/post` |
| DELETE | `/system/posts` | `system:post:delete` | 批量删除 | `DELETE system/post` |
| PUT | `/system/posts/{id}/status` | `system:post:update` | 启停 | `PUT system/post/status/{id}/{status}` |
| POST | `/system/posts/options` | `system:post:read` | 按部门批量取岗位（body deptIds） | `POST system/post/option` |
| POST | `/system/posts/export` | `system:post:export` | 导出 | `POST system/post/export` |

### 6.6 字典

| 方法 | 路径 | 权限 | 说明 | 旧端点 |
| --- | --- | --- | --- | --- |
| POST | `/system/dict-types/page` | `system:dict:read` | 类型分页 | `POST system/dictType/page` |
| GET | `/system/dict-types/{id}` | `system:dict:read` | 类型详情 | `GET system/dictType/{id}` |
| POST | `/system/dict-types` | `system:dict:create` | 新增类型 | `POST system/dictType` |
| PUT | `/system/dict-types/{id}` | `system:dict:update` | 编辑类型 | `POST system/dictType` |
| DELETE | `/system/dict-types` | `system:dict:delete` | 删除类型 | `DELETE system/dictType` |
| PUT | `/system/dict-types/{id}/status` | `system:dict:update` | 启停 | `PUT system/dictType/status/{id}/{status}` |
| POST | `/system/dict-types/cache/reload` | `system:dict:reload` | 刷新字典缓存（独立权限，不隐含编辑权） | `POST system/dictType/reload/cache` |
| GET | `/system/dict-data?dictTypeCode=` | 登录 | 按类型取数据（公共读） | `POST system/dictData/list` |
| POST | `/system/dict-data/options` | 登录 | 按类型编码批量取选项（body codes） | `POST system/dictData/option` |
| POST | `/system/dict-data` | `system:dict:create` | 新增数据 | `POST system/dictData` |
| PUT | `/system/dict-data/{id}` | `system:dict:update` | 编辑数据 | 同上 |
| DELETE | `/system/dict-data` | `system:dict:delete` | 批量删除 | `DELETE system/dictData` |

### 6.7 通知公告

| 方法 | 路径 | 权限 | 说明 | 旧端点 |
| --- | --- | --- | --- | --- |
| POST | `/system/notices/page` | `system:notice:read` | 管理分页 | `POST system/notice/page` |
| GET | `/system/notices/{id}` | `system:notice:read` | 详情（编辑态） | `GET system/notice/{id}` |
| GET | `/system/notices/{id}/preview` | `system:notice:read` | 管理端预览（不限状态） | `GET system/notice/managePreview/{id}` |
| POST | `/system/notices` | `system:notice:create` | 新增草稿 | `POST system/notice` |
| PUT | `/system/notices/{id}` | `system:notice:update` | 编辑（仅 0/2/3，已发布 1016） | `POST system/notice` |
| DELETE | `/system/notices` | `system:notice:delete` | 批量删除（已发布返回 1016，需先撤回） | `DELETE system/notice` |
| POST | `/system/notices/{id}/publish` | `system:notice:publish` | 发布/重新发布（0/2/3 → 1） | `POST system/notice/release/{id}` |
| POST | `/system/notices/{id}/revoke` | `system:notice:revoke` | 撤回（仅 1 → 2） | `POST system/notice/revoke/{id}` |
| POST | `/system/notices/{id}/readers/page` | `system:notice:read` | 已读/未读用户分页 | `POST system/notice/readInfo` |
| POST | `/system/inbox/notices/page` | 登录 | 我的通知分页 | `POST system/notice/list` |
| GET | `/system/inbox/notices/{id}` | 登录 | 已发布公告详情 | `GET system/notice/preview/{id}` |
| GET | `/system/inbox/notices/unread-count` | 登录 | 未读数 | `GET system/notice/unread/count` |
| PUT | `/system/inbox/notices/{id}/read` | 登录 | 标记已读 | `POST system/notice/read/{id}` |
| PUT | `/system/inbox/notices/{id}/star` | 登录 | 星标/取消 | `POST system/notice/star/{id}/{star}` |

> 定时发布：`POST /system/notices` 或 `PUT /system/notices/{id}` 的 body 传入 `scheduledPublishTime` 即进入 `status=3 待发布`；平台内部调度每 60 秒到点发布，发布/撤回权限复用 `system:notice:publish` / `revoke`。

**公告状态机**

| 当前状态 | 允许动作 | 目标状态 | 说明 |
| --- | --- | --- | --- |
| 0 草稿 | 发布 / 定时 / 编辑 / 删除 | 1 / 3 / 0 / — | 正常编辑 |
| 2 已撤回 | 重新发布 / 重新定时 / 编辑 / 删除 | 1 / 3 / 2 / — | **允许重发**；更新 `releaseTime`，保留已读记录并重新推送 WS `NOTICE` |
| 3 待发布 | 立即发布 / 到点发布 / 编辑 / 删除 | 1 / 1 / 3 / — | 立即发布清空定时时间；到点由内部调度执行 |
| 1 已发布 | 撤回；再次发布（幂等 200） | 2 / 1（不变） | 编辑/删除返回 1016；再次发布不报错，不改 `releaseTime`、不重复推送 |

- 错误与幂等：已发布编辑/删除返回 `1016`（409，文案「已发布公告不允许编辑/删除，请先撤回」）；撤回草稿/待发布返回 `1016`；**发布时已是 1、撤回时已是 2 均返回 200 空操作**；定时时间早于当前返回 `1022`（400）。

### 6.8 附件

| 方法 | 路径 | 权限 | 说明 | 旧端点 |
| --- | --- | --- | --- | --- |
| POST | `/system/attachments/page` | `system:attachment:read` | 附件分页 | `POST system/attachment/page` |
| GET | `/system/attachments/{id}` | `system:attachment:read` | 详情 | `GET system/attachment/{id}` |
| GET | `/system/attachments/{id}/url` | 登录 | 取签名下载链接（`expireSeconds`，默认 3600） | `GET system/attachment/url/{id}` |
| GET | `/system/attachments/{id}/preview` | 登录 | 在线预览 inline 短链（P1，默认 600 秒） | — |
| DELETE | `/system/attachments` | `system:attachment:delete` | 逻辑删除 | `DELETE system/attachment` |
| DELETE | `/system/attachments/{id}/force` | `system:attachment:delete` | 物理删除 | `DELETE system/attachment/force/{id}` |
| POST | `/system/attachments/upload` | `system:attachment:upload` | 单请求上传 | `POST system/attachment/storage/upload` |
| POST | `/system/attachments/fast-upload` | `system:attachment:upload` | 秒传（声明 md5/大小） | `POST .../storage/fast/upload` |
| POST | `/system/attachments/chunks` | `system:attachment:upload` | 创建分片会话 | `POST .../storage/chunk/start` |
| GET | `/system/attachments/chunks/{uploadId}/index` | `system:attachment:upload` | 已上传分片索引 | `GET .../chunk/uploadedIndex/{uploadId}` |
| POST | `/system/attachments/chunks/{uploadId}/{index}` | `system:attachment:upload` | 上传分片 | `POST .../chunk/upload/{uploadId}/{index}` |
| POST | `/system/attachments/chunks/merge` | `system:attachment:upload` | 合并（`uploadId`、`total`） | `POST .../chunk/merge/{total}` |
| POST | `/system/attachments/info` | 登录 | 按 id 批量回显 | `POST .../storage/info` |
| DELETE | `/system/attachments/business` | 登录 | 业务解绑删除 | `DELETE .../storage/business` |
| GET | `/open/attachments/download` | 免登录签名 | `key=` 私密验签 / `path=` 公开校验 | `GET system/attachment/storage/download` |

### 6.9 日志与设置

| 方法 | 路径 | 权限 | 说明 | 旧端点 |
| --- | --- | --- | --- | --- |
| POST | `/system/logs/operate/page` | `system:log:read` | 操作日志分页 | `POST system/log/operate/page` |
| GET | `/system/logs/operate/{id}` | `system:log:read` | 详情 | `GET system/log/operate/{id}` |
| DELETE | `/system/logs/operate` | `system:log:delete` | 批量删除 | `DELETE system/log/operate` |
| DELETE | `/system/logs/operate/all` | `system:log:delete` | 清空 | `DELETE system/log/operate/clear` |
| POST | `/system/logs/operate/export` | `system:log:export` | 导出 | `POST system/log/operate/export` |
| POST | `/system/logs/login/page` | `system:log:read` | 登录日志分页 | `POST system/log/login/page` |
| GET | `/system/logs/login/{id}` | `system:log:read` | 详情 | `GET system/log/login/{id}` |
| DELETE | `/system/logs/login` | `system:log:delete` | 批量删除 | `DELETE system/log/login` |
| DELETE | `/system/logs/login/all` | `system:log:delete` | 清空 | `DELETE system/log/login/clear` |
| POST | `/system/logs/login/export` | `system:log:export` | 导出 | `POST system/log/login/export` |
| GET | `/system/logs/login/by-session/{cacheKey}` | `system:log:read` | 按会话查登录日志 | `GET system/log/login/cacheKey/{cacheKey}` |
| GET | `/system/logs/types` | `system:log:read` | 日志类型选项 | `GET system/log/option` |
| GET | `/system/settings/{key}` | `system:setting:read` | 按 key 取配置 | `GET system/setting/{key}` |
| PUT | `/system/settings/{key}` | `system:setting:update` | 保存配置（body 为 JSON） | `POST system/setting` |
| GET | `/system/settings/default-password` | `system:user:create` | 默认密码（新增用户提示用） | `GET system/setting/defaultPassword` |
| GET | `/open/settings` | 免登录 | 公开开关：验证码/注册/灰度 | `GET system/setting/base/**` |

> `region` 字段依赖 IP 归属地库；v1.0.2 未接入，登录/操作日志、在线用户、我的设备、工作台最近登录的 `region` 均可能为 `null`，前端显示 `-`。

### 6.10 监控

| 方法 | 路径 | 权限 | 说明 | 旧端点 |
| --- | --- | --- | --- | --- |
| GET | `/monitor/logged-users` | `monitor:logged-user:read` | 在线用户 | `GET monitor/loggedUser` |
| DELETE | `/monitor/logged-users` | `monitor:logged-user:force-logout` | 强退（body cacheKeys） | `DELETE monitor/loggedUser` |
| GET | `/monitor/cache/memory` | `monitor:cache:read` | Redis 内存 | `GET monitor/cache/memory` |
| GET | `/monitor/cache/groups` | `monitor:cache:read` | 缓存分组 | `GET monitor/cache/group` |
| GET | `/monitor/cache/keys?prefix=` | `monitor:cache:read` | 前缀下 key 列表 | `GET monitor/cache/prefix/{prefix}` |
| POST | `/monitor/cache/key` | `monitor:cache:read` | key 详情 | `POST monitor/cache/info` |
| DELETE | `/monitor/cache/key` | `monitor:cache:delete` | 删除 key | `DELETE monitor/cache/key` |
| GET | `/monitor/server` | `monitor:server:read` | 服务器/JVM/磁盘 | `GET monitor/server` |

> 定时任务：按原型结论**继续使用 snail-job**，菜单为外链（`sys_menu.menu_type=link`、`link_path` 指向调度中心），本契约不提供任务管理端点，也不建 `sys_job` / `sys_job_log` 表。`/monitor/job` 是前端路由/外链入口，**不是本服务 API**，前端不得请求 `/api/v1/monitor/job`。公告定时发布与日志清理属于平台内部轻量调度，不暴露任务管理接口。

### 6.11 App 版本（v1.0.5 移出本期，后续扩展）

- **本期不提供任何 REST 端点，也不定义权限**：v1.0.4 及以前的 `/system/app-versions/page`、`/system/app-versions`、`/system/app-versions/{id}`、`/system/app-versions/{id}/publish`、`/system/app-versions/{id}/offline` 全部删除，对应 5 个 `system:app-version:*` 权限一并移除。
- **表结构保留**：`sys_app_version` 仍在 `schema.sql` 中，标注“未启用”，后续恢复时直接补 Controller/Service 与前端页面，不再加表。
- 版本发布相关错误码不单独占用；恢复时按 06/07 节模式补 `1016` 状态机校验。

### 6.12 运维端点

| 方法 | 路径 | 权限 | 说明 |
| --- | --- | --- | --- |
| GET | `/actuator/health` | 免登录（仅内网） | 存活/就绪 |
| GET | `/v3/api-docs` | 内网 | OpenAPI 文档 |
| GET | `/swagger-ui/index.html` | 内网 | 调试界面（生产默认关闭） |

### 6.13 全局搜索（v1.1）

| 方法 | 路径 | 权限 | 说明 |
| --- | --- | --- | --- |
| GET | `/search` | `authenticated` | `keyword` 1–50、`types` 逗号分隔、`limit` 1–20（默认 5） |

- 六类：`menu`、`user`、`role`、`notice`、`file`、`attachment`；**按权限裁剪类别**，无权限的类别不返回，不报 403。
- 裁剪规则：菜单取当前会话路由；成员需 `system:directory:read`；角色需 `system:role:read`；公告只搜当前用户可见且已发布的；文件需 `system:file:read` 且按可见范围过滤；附件需 `system:attachment:read`。
- 匹配方式：`LIKE '%keyword%'`，大小写不敏感；不做拼音、分词与纠错（P1）。
- 返回结构：`{keyword, groups:[{type, items:[{id,type,title,subtitle,path,extra}], truncated}]}`；`path` 为站内路由，可直接用于深链。

### 6.14 通讯录与成员卡片（v1.1）

| 方法 | 路径 | 权限 | 说明 |
| --- | --- | --- | --- |
| GET | `/system/directory/members` | `system:directory:read` | 跨部门成员列表，支持 keyword/deptId/pageNum/pageSize |
| GET | `/system/directory/members/{userId}` | `system:directory:read` | 名片详情（部门、岗位、加入时间） |
| GET | `/system/directory/departments` | `system:directory:read` | 部门树 |
| GET | `/system/directory/posts` | `system:directory:read` | 岗位选项 |
| GET | `/system/directory/export` | `system:directory:contact` | 导出通讯录，二次确认 + 操作日志 |

- **不引入数据级权限**：通讯录不受部门数据范围限制；仅按角色控制入口。
- 手机号：无 `system:directory:contact` 返回掩码并置 `phoneMasked=true`；导出必须同时具备 `contact` 与 `read`（服务端双校验）。
- 成员卡片与分享文案不得包含 token、完整手机号；分享只带 `userId`。
- 与用户管理解耦：不要求 `system:user:read`，也不复用用户分页接口。

### 6.15 轻量待办（v1.1）

| 方法 | 路径 | 权限 | 说明 |
| --- | --- | --- | --- |
| POST | `/system/todos/page` | `system:todo:read` | `scope=mine/created/all`，`all` 需 `manage` |
| GET | `/system/todos/{id}` | `system:todo:read` | 详情（非归属人返回 404/403，按安全策略） |
| POST | `/system/todos` | `system:todo:create` | 指派他人需 `system:todo:assign`，否则只能指派自己 |
| PUT | `/system/todos/{id}` | `system:todo:update` | 仅创建人或 `manage`；已完成不可改截止日（1016） |
| PATCH | `/system/todos/{id}/status` | `system:todo:update` | 指派人与创建人均可；0 待办 / 1 进行中 / 2 已完成 |
| DELETE | `/system/todos/{id}` | `system:todo:delete` | 仅创建人或 `manage`；指派人不能删除 |

- 行级规则由 Service 统一实现：`assigneeId`、`creatorId`、`manage` 三者判定；`scope=all` 与删除任意对象必须 `manage`。
- 状态机：`0 → 1 → 2`，允许 `1 → 0` 回退；完成写 `completedTime`；已完成改截止日返回 1016。
- `overdue` 由服务端按 `dueDate < 今天 && status != 2` 计算，不落库。
- 本期不做评论、子任务、提醒；工作台只取最多 5 条。

### 6.16 共享文件区（v1.1）

| 方法 | 路径 | 权限 | 说明 |
| --- | --- | --- | --- |
| GET | `/system/files/folders/tree` | `system:file:read` | 可见文件夹树，`includeRecycle` 可选 |
| POST | `/system/files/folders` | `system:file:upload` | 新建文件夹 |
| PUT | `/system/files/folders/{id}` | `system:file:update` | 重命名/移动/调整范围 |
| DELETE | `/system/files/folders/{id}` | `system:file:delete` | 逻辑删除，级联子节点进回收站 |
| POST | `/system/files/folders/{id}/restore` | `system:file:delete` | 从回收站恢复 |
| POST | `/system/files/page` | `system:file:read` | 文件分页，`recycle=true` 查回收站 |
| POST | `/system/files` | `system:file:upload` | 登记文件归属，复用附件存储 |
| GET | `/system/files/{id}/download` | `system:file:read` | 校验范围后返回文件流/短链 |
| DELETE | `/system/files/{id}` | `system:file:delete` | 逻辑删除进回收站 |
| POST | `/system/files/{id}/restore` | `system:file:delete` | 恢复文件 |
| GET | `/system/files/recent` | `system:file:read` | 最近更新，`limit` 1–20（默认 5） |

**可见范围（单范围 + 继承）**

| scopeType | 含义 | scopeId |
| --- | --- | --- |
| 0 | 全部成员 | 空 |
| 1 | 指定部门 | 部门 id |
| 2 | 指定角色 | 角色 id |
| 3 | 仅本人 | 空 |

- 有效范围 = 自身范围；`inheritScope=true` 时取父级有效范围。子级只能**等宽或收窄**：全部 → 任意；部门 → 同部门或子部门、仅本人；角色 → 同角色或仅本人；仅本人 → 仅本人。违反返回 `1024`（409）。
- 文件继承所属文件夹的有效范围；移动文件/文件夹时重新校验。跨范围访问按 403 处理，不泄露对象是否存在。
- 回收站保留 30 天，逻辑删除由 `del_flag + deleted_time` 标记；本期不提供“彻底删除”端点，由平台清理任务物理删除。
- 物理存储复用 `sys_attachment` 的秒传/分片/签名能力；共享文件只保存 `attachment_id` 与业务归属，不复制二进制。
- 附件大小、分片、签名有效期沿用 8 节约定；下载前必须完成可见范围校验。

### 6.17 角色模板（v1.1）

| 方法 | 路径 | 权限 | 说明 |
| --- | --- | --- | --- |
| GET | `/system/role-templates` | `system:role:read` | 返回 admin/member/readonly 三个只读模板 |

- 模板编码 `admin`、`member`、`readonly`，与现有 `super_admin` 同为无前缀风格；不提供 `ROLE_*` 别名。
- 响应含 `perms[]`、解析后的 `menuIds[]`、`nodeCount`；`admin` 为全部菜单节点（当前 85，含删除按钮），`member`/`readonly` 为各自子集，前端套用时二次确认；`super_admin` 不作为模板。**禁止前端硬编码 69/85**，以接口返回的 `nodeCount` 为准。
- 模板只读，不落库；套用只改前端勾选，必须点“保存权限”才写 `sys_role_menu`/角色 perms。
- 模板新增/修改随契约升版，不提供写接口。

## 7. WebSocket 协议

- 连接：`ws://{host}:8085/api/v1/ws?token=<jwt>`（与 REST 共用 context-path；浏览器无法自定义头，token 走查询参数；服务端校验 jti 会话）。
- 子协议：`lh.v1`；消息体统一 UTF-8 JSON。
- 代理要求：开发 Vite 将 `/api` 代理到 `http://localhost:8085` 并开启 `ws: true`（不 rewrite）；生产 nginx 需 `proxy_http_version 1.1`、`proxy_set_header Upgrade $http_upgrade`、`proxy_set_header Connection "upgrade"`，读超时建议 ≥ 60s。

**服务端 → 客户端**

```json
{ "id": "evt-01", "type": "NOTICE", "ts": "2026-12-27T22:10:00+08:00", "data": { "noticeId": "190...", "title": "系统维护通知", "priority": 1 } }
```

| type | data | 触发 |
| --- | --- | --- |
| `NOTICE` | `{noticeId,title,priority,noticeType}` | 公告发布 |
| `PERMISSION_CHANGED` | `{}` | 角色/菜单/用户授权变更 |
| `FORCE_LOGOUT` | `{reason}` | 管理员强退、改密、账号停用 |
| `PONG` | `"pong"` | 心跳应答 |
| `SYSTEM` | `{level,message}` | 平台级提示（灰度、版本更新） |

**客户端 → 服务端**

```json
{ "type": "PING", "data": "ping" }
```

- 心跳 30 秒一次；连续 2 次无 `PONG` 视为断线，**断线重连由前端指数退避**（1s→2s→4s→…→30s 封顶，重连成功后复位）。
- 关闭码：`4001` token 无效、`4002` 会话被替换或强退后已无其他会话、`4003` 超出连接上限。收到 `4002` 前端统一清理登录态并回登录页；`4001` 同 401 处理。
- 强退语义：管理员强退只删除选中 `cacheKey` 对应会话；该用户仍有其他会话时不推送 `FORCE_LOGOUT`、不断开任何连接。仅当删除后已无其他会话，才向残留连接推送 `FORCE_LOGOUT` 并以 `4002` 关闭。
- 可靠性：**服务端不维护离线队列、不补发历史消息**；公告等持久数据由收件箱接口补齐（重连后前端主动拉 `profile`、未读数与列表），`PERMISSION_CHANGED`、`SYSTEM` 等瞬时事件丢失即丢失，不重放。

## 8. 文件与导出约定

- 上传：普通上传单文件 ≤ 100MB；分片固定 5MB（配置范围 1–20MB），分片文件单文件 ≤ 2GB、分片数 ≤ 400；`multipart/form-data`，字段名 `file`；扩展名白名单由配置控制。
- 存储能力：v1.0.2 仅本地存储（`storageType=local`）；`s3`（S3 兼容对象存储）计划 P3 启用，字段与枚举保留，前端按返回值展示，不得假设当前一定存在 `s3`。
- 上传响应：`{id, originalName, size, md5, url, storageType, fastUpload}`；`url` 为可直接访问的签名短链。
- 下载：`/open/attachments/download?key=` 返回 `302` 到对象存储预签名地址，或本地文件流；签名有效期默认 3600 秒、最小 60 秒、最大 30 天；`path=` 公开链接长期有效但校验 `is_public`。
- 在线预览（P1）：`GET /system/attachments/{id}/preview` 返回 `{url, contentType, expireSeconds}`，`url` 为 `Content-Disposition: inline` 的短链，默认 600 秒。
- Excel 导出：`POST` 返回 `application/vnd.openxmlformats-officedocument.spreadsheetml.sheet`，文件名用 `Content-Disposition: attachment; filename*=UTF-8''...`。
- 导入：返回 `{successCount, failCount, errors:[{row,message}]}`，不因单行失败中断整个文件（除非表头错误）。
- 前端下载统一走 `blob` 分支，401/403 时需读取响应体错误信息（`responseType: 'blob'` 下的 JSON 错误要用 `FileReader` 解析）。

### 8.1 IM 分享深链（v1.1）

- 统一格式：`https://{host}/s/{type}/{id}?from={source}`，`type` 为 `notice/file/todo/member`；不使用自定义 scheme，不携带 token、签名 URL、完整手机号。
- 前端路由映射：公告 `/system/notice/detail/{id}`、文件 `/files?fileId={id}`、待办 `/todos?todoId={id}`、成员 `/members?userId={id}`；`/s/**` 由前端重定向到上述路由。
- 未登录跳 `/login?redirect=<同源相对路径>`，登录后回跳；`redirect` 必须是站内相对路径，禁止外链与开放重定向。
- 接收方按自身权限重新校验：403 展示无权限页；对象已删除/撤回展示占位，不返回历史内容。
- 复制文案模板：`【公告】{title} - {url}`、`【文件】{displayName} - {url}`、`【待办】{title} - {url}`、`【成员】{nickname} - {url}`。

## 9. 缓存与一致性约定（契约相关部分）

- 字典/设置变更后，服务端立即失效 L1/L2；前端不需要手动刷新，但字典管理页提供「刷新缓存」按钮（`system:dict:reload`）。
- **运维注意**：字典/设置采用 Redis + 进程内两级缓存，直接改数据库不会触发失效；必须调用刷新缓存接口或重启服务，否则读到旧值（详见 04 文档 4.3）。
- 权限变更后不强制下线：前端收到 `PERMISSION_CHANGED` 显示「数据更新」红点，用户确认后调 `POST /auth/reload` 并重建路由。
- 附件删除为逻辑删除，列表不再展示；已签发的下载链接在有效期内仍可用（业务语义：链接即凭证）。

## 10. OpenAPI 与前端类型

- 契约文件：[openapi.yaml](./openapi.yaml)，`info.version=1.1.0`，共 130 个路径 / 155 个 operation / 64 个权限标识（61 个 `x-permission` + 3 个 `x-service-permissions`）；v1.1.0 新增 21 个路径 / 24 个 operation / 13 个权限，旧端点与表结构不变。
- 每个 operation 带 `x-permission` 扩展（免登录写 `anonymous`，仅登录写 `authenticated`），便于生成权限矩阵与做越权检查。
- 前端生成命令（在 `lihua-web`）：

```bash
npm run gen:api
# package.json: "gen:api": "openapi-typescript ../lihua-next/docs/architecture/openapi.yaml -o src/api/generated/schema.d.ts"
```

- CI 校验：`spectral lint openapi.yaml` + `openapi-diff`（对比主干，破坏性变更需人工批准）；前端构建前执行 `gen:api` 并检查 `git diff --exit-code`，防止契约与类型不一致。

## 11. 契约变更流程

1. 提变更：在契约文件或 issue 中写明新增/修改的端点、字段、错误码，附影响面（前端页面、后端模块）。
2. 评估：架构师确认是否破坏性（删除字段/改类型/改路径/改权限标识均属破坏性）。
3. 同步：破坏性变更需同一天内前后端同分支合并；新增字段允许先后端上线（前端忽略未知字段）。
4. 记录：在本文档末尾「变更记录」追加一行，并在 `openapi.yaml` 提升 `info.version`（SemVer）。
5. 冻结期内（v1.0.0 之后）禁止直接改已发布端点语义；废弃端点先标记 `deprecated: true`，至少保留一个小版本。

### 变更记录

| 版本 | 日期 | 变更 | 影响 |
| --- | --- | --- | --- |
| 0.9.0-draft | 2026-12-27 | 首版草案：路径 REST 化、细粒度权限、错误码体系、内置任务契约 | 前后端均未开工，无迁移成本 |
| 1.0.0 | 2026-12-27 | **冻结版**：按原型 v1.0 收口 C1–C6；新增工作台聚合、锁屏解锁、我的登录设备、附件在线预览；公告支持定时发布（`status=3` + `scheduledPublishTime`）；移除任务管理端点与 `sys_job`（定时任务仍为 snail-job 外链）；新增错误码 1022 | 前后端按此实现；job 端点不实现；`/auth/reload` 改为返回 `AuthProfile` |
| 1.0.1 | 2026-12-28 | **联调校准**：`AuthProfile` 增补 `theme`、会话角色改用 `ProfileRole`（去掉空 `menuIds`）；明确分页上限错误、验证码 data URI/SLIDER、once-token 仅 GET、CORS 白名单可配置、字典直改库不失效；标注 P1 未实现端点 | 均为兼容性增补；前端类型需重新生成；后端补 `theme` 字段与 CORS 配置项，其余按文档执行 |
| 1.0.2 | 2026-12-28 | **P1 交付校准**：WS 地址对齐 `/api/v1/ws` 并补代理要求；确认 `profile.theme`、日志类型、导入结果结构；`region` 允许 null；附件说明仅 local（s3 留 P3）；P1 实现状态改为已完成 | 前端改 WS 地址与代理配置、`region` 加空值判断；后端无接口改动；REST 契约不变 |
| 1.0.3 | 2026-12-28 | **联调遗留收口**：①公告允许撤回后重发并内置状态机（`0/1/2/3`，`2→1` 重发）；②`AuthProfile.roles` 固定为 `ProfileRole`（无 `menuIds`），实现删字段；③`pageSize>100` 明确 HTTP 400 + 字段级错误（「每页条数最大为 100」）；④主题统一键 `user_theme:{userId}`、结构 `{mode,colorPrimary}`，读取兼容旧 `{dark,primaryColor}` 并在服务端归一；⑤强退仅删选中会话，仅无其他会话时才 `FORCE_LOGOUT` + 4002 关闭；⑥`/monitor/job` 为外部 snail-job 前端外链、本服务不实现，WS 重连前端指数退避、服务端不补发历史消息（本版把已发布编辑/删除写作 1023、字段级错误写作 `data.errors`，均被 1.0.4 校正） | 前端：公告页加「重新发布」与状态约束、重新生成类型（`roles` 无 `menuIds`）、分页读字段级错误、主题读写新结构、4002 统一下线、不要请求 `/monitor/job`；后端：放开公告 `2→1`、删 `roles.menuIds`、分页错误带字段级信息、主题读取归一化、强退按会话集合判断、确认无 job 接口 |
| 1.0.4 | 2026-12-28 | **联调收口最终版（纯文档对齐实现，无端点/字段变更）**：①已发布公告编辑/删除统一返回 `1016`（文案固定），v1.0.3 的 `1023` 废止；②发布已是 1、撤回已是 2 明确为 200 幂等（不改 `releaseTime`、不重复推送）；③字段级错误统一位于 `data` 本身 `[{field,message}]`（非 `data.errors`），前端可双形态兼容；④确认主题旧结构归一化由后端保证（冒烟含旧键迁移） | 前端：错误码映射删 1023、重复点击按成功处理、字段级错误读 `data`；后端：无需改代码，仅按契约保持现状 |
| 1.0.5 | 2026-12-28 | **范围校正（含一次经确认的删除）**：①字典刷新缓存改用独立权限 `system:dict:reload`，编辑仍 `system:dict:update`；②App 版本移出本期，删除 `/system/app-versions/**` 5 个路径（7 个 operation）与 5 个 `system:app-version:*` 权限，`sys_app_version` 表保留但未启用；③补充旧 `sys_user.theme` → `sys_setting.user_theme:{userId}` 的一次性 ETL（仅 mode/colorPrimary，mode 缺失默认 light）；④明确各仓库契约快照以 v1.0.5 为权威 | 前端：删除版本域页面/类型/权限常量，`gen:api` 重新生成，字典刷新按钮用 `reload`；后端：字典刷新注解改 `hasAuthority('system:dict:reload')`，无其他代码改动；DBA：按需执行主题 ETL（幂等） |
| 1.1.0 | 2026-12-28 | **小团队体验增量（只增不改）**：①全局搜索 `/search`；②共享文件（文件夹 + 单范围继承 + 回收站 + 复用附件存储）；③轻量待办（行级归属 + 状态机）；④成员卡片（角色 + 字段脱敏，不引入数据级权限）；⑤角色模板 `admin/member/readonly`；⑥工作台 summary 增补 `todos/recentUpdates`；⑦IM 分享深链（无机器人）；⑧列设置/常用筛选本地存储；⑨日志摘要前端映射 | 前端：新增待办/文件/成员页面、搜索面板、列设置与深链路由；后端：新增 3 表与 todo/file/directory 域、13 个权限与 3 个角色种子；DBA：执行 Flyway V3；旧端点/字段/旧角色授权不变 |
