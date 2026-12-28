# 04 数据模型与建库方案

> 权威 DDL：[schema.sql](./schema.sql)（MySQL 8.0+，单库 `lihua_next`）
> 文档状态：v1.1.0（2026-12-28 小团队体验增量；新增 3 张协作表与 Flyway V3）
> 本文说明设计规范、表职责、索引与演进策略；字段级定义以 DDL 为准。

## 1. 设计规范

| 项 | 约定 | 与旧模型差异 |
| --- | --- | --- |
| 库/字符集 | `utf8mb4` + `utf8mb4_0900_ai_ci`，InnoDB，`ROW_FORMAT=DYNAMIC` | 沿用 |
| 主键 | `bigint`，雪花（MyBatis-Plus `ASSIGN_ID`），API 序列化为字符串 | 沿用 |
| 审计字段 | `create_by`、`create_time`、`update_by`、`update_time`，由 `MetaObjectHandler` 统一填充 | 沿用并强制 |
| 逻辑删除 | `del_flag tinyint NOT NULL DEFAULT 0`，Service 统一过滤 | `char(1)` → `tinyint` |
| 状态字段 | `status tinyint NOT NULL DEFAULT 0`（0 正常 / 1 停用） | `char(1) '0'/'1'` → `tinyint` |
| 布尔语义 | 数据库 `tinyint`，接口 `boolean` | 旧接口用 `'1'/'0'` 字符串 |
| 时间 | `datetime(3)`，服务端时区 `Asia/Shanghai`，接口 ISO-8601 | `datetime` 秒精度 → 毫秒 |
| 金额/大小 | `bigint` 存字节数；不引入浮点 | 旧 `size varchar` → `bigint` |
| 外键 | **不建物理外键**，一致性由 Service 事务保证（便于分库与数据修复） | 沿用 |
| 命名 | 表 `sys_` 前缀；唯一索引 `uk_`；普通索引 `idx_`；关联表用双主键 | 沿用 |
| 唯一性语义 | 唯一索引作用于业务列全生命周期：**删除后编码/用户名不可复用**，避免历史日志与凭证指向歧义；需要复用走「恢复」而非重建 | 旧模型缺唯一约束，靠 Service 校验 |
| 大字段 | 富文本 `longtext`，配置 `json`，日志参数 `text` 且截断 | `sys_setting.json varchar` → `json` |

## 2. 实体关系

```mermaid
erDiagram
  SYS_USER ||--o{ SYS_USER_ROLE : ""
  SYS_ROLE ||--o{ SYS_USER_ROLE : ""
  SYS_ROLE ||--o{ SYS_ROLE_MENU : ""
  SYS_MENU ||--o{ SYS_ROLE_MENU : ""
  SYS_USER ||--o{ SYS_USER_DEPT : ""
  SYS_DEPT ||--o{ SYS_USER_DEPT : ""
  SYS_USER ||--o{ SYS_USER_POST : ""
  SYS_POST ||--o{ SYS_USER_POST : ""
  SYS_DEPT ||--o{ SYS_POST : "部门下岗位"
  SYS_MENU ||--o{ SYS_MENU : "parent_id"
  SYS_DEPT ||--o{ SYS_DEPT : "parent_id"
  SYS_DICT_TYPE ||--o{ SYS_DICT_DATA : "code"
  SYS_NOTICE ||--o{ SYS_NOTICE_TARGET : ""
  SYS_NOTICE ||--o{ SYS_USER_NOTICE : ""
  SYS_USER ||--o{ SYS_USER_NOTICE : ""
  SYS_USER ||--o{ SYS_VIEW_TAB : ""
  SYS_MENU ||--o{ SYS_VIEW_TAB : ""
  SYS_USER ||--o{ SYS_TODO : "assignee"
  SYS_USER ||--o{ SYS_TODO : "creator"
  SYS_FILE_FOLDER ||--o{ SYS_FILE_FOLDER : "parent_id"
  SYS_USER ||--o{ SYS_FILE_FOLDER : "owner"
  SYS_FILE_FOLDER ||--o{ SYS_FILE_ITEM : ""
  SYS_ATTACHMENT ||--o{ SYS_FILE_ITEM : "attachment_id"
  SYS_USER ||--o{ SYS_FILE_ITEM : "uploader"
```

## 3. 表清单与职责

| # | 表 | 职责 | 关键约束/索引 |
| --- | --- | --- | --- |
| 1 | `sys_user` | 账号、密码、资料、状态 | `uk_username`、`uk_email`、`uk_phone_number`；`idx_status` |
| 2 | `sys_dept` | 部门树（物化路径 `path`） | `uk_code`；`idx_parent_id`、`idx_path(191)` |
| 3 | `sys_post` | 岗位（归属部门） | `uk_code`；`idx_dept_id` |
| 4 | `sys_role` | 角色 | `uk_code`；`idx_status` |
| 5 | `sys_menu` | 目录/页面/按钮/外链 + 权限标识 | `uk_perms`（允许多 NULL）；`idx_parent_id` |
| 6 | `sys_user_role` | 用户-角色 | PK(`user_id`,`role_id`)；`idx_role_id` |
| 7 | `sys_user_dept` | 用户-部门（多部门 + 默认部门） | PK(`user_id`,`dept_id`)；`idx_dept_id` |
| 8 | `sys_user_post` | 用户-岗位 | PK(`user_id`,`post_id`)；`idx_post_id` |
| 9 | `sys_role_menu` | 角色-菜单（含按钮权限） | PK(`role_id`,`menu_id`)；`idx_menu_id` |
| 10 | `sys_dict_type` | 字典类型（普通/树形） | `uk_code` |
| 11 | `sys_dict_data` | 字典项 | `uk_type_value`(`dict_type_code`,`value`)；`idx_type_code` |
| 12 | `sys_setting` | 配置项（JSON，按 `group_code` 分组） | PK(`setting_key`) |
| 13 | `sys_notice` | 通知公告主体（支持定时发布） | `idx_status_type`、`idx_scheduled_publish`、`idx_release_time` |
| 14 | `sys_notice_target` | 公告受众（部门/角色/用户） | PK(`notice_id`,`target_type`,`target_id`) |
| 15 | `sys_user_notice` | 用户已读/星标 | PK(`user_id`,`notice_id`)；`idx_notice_id` |
| 16 | `sys_attachment` | 附件元数据（物理文件在存储层） | `idx_md5`、`idx_business_code`、`idx_create_time` |
| 17 | `sys_login_log` | 登录审计 | `idx_login_time`、`idx_username` |
| 18 | `sys_operate_log` | 操作审计（含 traceId、耗时） | `idx_create_time`、`idx_username`、`idx_trace_id` |
| 19 | `sys_view_tab` | 多标签固定/收藏 | PK(`user_id`,`menu_id`) |
| 20 | `sys_app_version` | App 版本（v1.0.5 起未启用，后续扩展） | `uk_platform_version` |
| 21 | `sys_todo` | 轻量待办（指派人/创建人/截止日/三态） | `idx_assignee_status`、`idx_creator`、`idx_due`、`idx_related` |
| 22 | `sys_file_folder` | 共享文件夹（物化路径 + 单范围继承 + 回收站） | `idx_parent_id`、`idx_path(191)`、`idx_owner_id`、`idx_scope`、`idx_del_time` |
| 23 | `sys_file_item` | 共享文件业务归属（复用 `sys_attachment` 物理存储） | `idx_folder_time`、`idx_attachment_id`、`idx_uploader_id`、`idx_del_time` |

> 定时任务管理沿用 snail-job，**不建 `sys_job` / `sys_job_log`**；公告到点发布与日志清理属于平台内部定时，无独立表。
> `sys_file_scope`（多范围）与 `sys_user_view`（跨设备筛选）为 P1 预留，**v1.1 不创建**，结构见 4.11。

## 4. 关键设计说明

### 4.1 用户与组织

- `sys_user` 不存 `dept_id`，多部门经 `sys_user_dept`，`default_dept = 1` 唯一（Service 保证同一用户仅一条）。
- 部门树用 `path` 物化路径（`/1/12/135/`），范围查询用 `path LIKE '/1/12/%'`；层级调整时同步更新子树 `path`（一次 `UPDATE ... WHERE path LIKE`）。
- 岗位必须归属部门（`dept_id NOT NULL`）；部门删除前校验「子部门 / 岗位 / 用户关联」。
- 注册类型 `register_type`：0 管理员新增、1 自助注册，用于审计来源。

### 4.2 权限模型

- 权限标识唯一事实源是 `sys_menu.perms`（`menu_type='button'`），`uk_perms` 防止重复定义；超级管理员角色 `super_admin` 在装配时取全量 `perms`，不依赖 `sys_role_menu` 的完整性。
- 权限装配查询形态（登录时一次，写缓存）：

```sql
SELECT DISTINCT m.perms
FROM sys_role_menu rm
JOIN sys_menu m ON m.id = rm.menu_id AND m.del_flag = 0 AND m.status = 0
JOIN sys_user_role ur ON ur.role_id = rm.role_id
WHERE ur.user_id = ? AND m.perms IS NOT NULL AND m.perms <> '';
```

- 菜单树与路由由同一份数据生成：页面节点 `menu_type='page'` + `router_path` + `component_path`，按钮节点只提供 `perms`，前端不渲染。
- `sys_role.data_scope` 作为数据权限占位（0 全部 / 1 本部门 / 2 本部门及以下 / 3 仅本人），本期不实现查询改写，只保留字段与枚举，避免后续加字段迁移。

### 4.3 字典

- 字典值（`value`）归代码所有，管理端只允许改 `label`/`tag_style`/`sort`；Service 层对改值操作直接拒绝（`DictEnum` 与种子对齐）。
- 字典类型 `type`：0 普通平铺、1 树形（`sys_dict_data.parent_id`）；`business_domain` 用于前端按业务域聚合展示。
- 缓存 key：`lh:dict:type:{code}` 与 `lh:dict:data:{code}`；写入后删除 L1/L2，失败进入本地重试队列。
- **运维约束**：字典采用 Redis + 进程内两级缓存，直接改库不会感知；必须调用 `POST /system/dict-types/cache/reload` 或重启服务。该约束同样适用于 `sys_setting`。

### 4.4 配置

- `sys_setting` 是 key-value + JSON：`CaptchaSetting`、`DefaultPasswordSetting`、`SignUpSetting`、`GrayModelSetting`、`SameAccountLoginSetting`、`IntervalUpdatePasswordSetting`、`RestrictAccessIpSetting`；`group_code`（`auth` / `security` / `system`）支撑 P1 设置分组页，无需再改表。
- 用户主题复用该表：`setting_key = user_theme:{userId}`，`value_json` 为主题对象 `{mode,colorPrimary}`（`mode` 为 `light|dark|system`，`colorPrimary` 为 CSS 颜色值：优先 hex，兼容旧 `rgb()`）；读取时兼容旧结构 `{dark,primaryColor}`（`dark:true→mode=dark`、`primaryColor→colorPrimary`）并在服务端归一化后返回，写入只写新结构。`GET /profile` 读取后随会话返回（`AuthProfile.theme`），前端无需再单独请求。
- 旧库主题迁移：旧系统把全量外观 JSON 存在 `sys_user.theme`（`varchar(4000)`，无独立配置行），与新结构不同，需一次性 ETL（见 4.4.1）；旧库迁移整体仍属扩展点，但该脚本可直接执行。
- 读取路径：本地 Caffeine（TTL 5 分钟）→ Redis → DB；保存后主动失效并广播（多实例经 Redis pub/sub）。
- 公开开关只暴露 `captchaEnabled`、`signUpEnabled`、`grayMode` 与验证码类型，不泄露 IP 白名单、默认密码等敏感配置。

### 4.4.1 旧主题迁移（v1.0.5 一次性 ETL）

旧系统没有独立的主题配置行，而是把整份外观 JSON 存在 `sys_user.theme`（`varchar(4000)`，由前端 `serializeThemeState` 生成）。新系统只需要 `{mode,colorPrimary}`，迁移规则如下：

| 新字段 | 旧来源 | 规则 |
| --- | --- | --- |
| `mode` | `$.themeMode` → `$.mode` → `$.isDarkTheme` | 依次取值；`auto`→`system`；都缺失时默认 `light`（旧前端序列化会剔除 `themeMode/isDarkTheme`，多数旧数据属于此情况） |
| `colorPrimary` | `$.colorPrimary` → `$.themeConfig.token.colorPrimary` → `#1677ff` | 原值保留（可能是 `rgb(22, 119, 255)`，前端 CSS 变量可直接使用） |
| 其他外观项 | `layoutType`/`borderRadius`/`groundGlass`/`siderTheme` 等 | **不迁移**，新系统无对应字段 |

- 脚本：[etl/legacy-user-theme-v1.0.5.sql](./etl/legacy-user-theme-v1.0.5.sql)，MySQL 8.0.19+，按 `setting_key` 幂等写入（`ON DUPLICATE KEY UPDATE`），可重复执行。
- 前置：把旧 `sys_user` 导入当前库并命名 `legacy_sys_user`（脚本头部给了 `CREATE TABLE ... AS SELECT` 示例），或把脚本中的表名替换为 `旧库.sys_user`。
- 执行顺序：备份 `sys_setting` → 运行预检 `SELECT` → 执行 `INSERT ... SELECT` → 校验 `migrated_total` → `COMMIT`；异常 `ROLLBACK` 或按脚本末尾 `remark` 回滚。
- 迁移后：后端读取 `user_theme:{userId}` 返回新结构，未迁移用户返回默认主题；旧键 `UserTheme:{userId}` 的兼容逻辑保留，不冲突。



- 受众模型由旧版单一 `user_scope` 升级为 `sys_notice_target`：`target_type` 0 全员（不写行）、1 部门、2 角色、3 用户；发布时展开为 `sys_user_notice` 行（或查询时按受众实时计算，二选一，建议发布时物化，避免每次查询多表 union）。
- `sys_user_notice` 主键 `(user_id, notice_id)` 天然去重；`read_flag`/`star_flag` 用 `tinyint`。
- 撤回只改 `sys_notice.status`，已读记录保留；收件箱查询始终带 `status = 1`。
- 状态机：`0 草稿 / 1 已发布 / 2 已撤回 / 3 待发布`；`0/2/3 → 1` 允许发布或重发，`1 → 2` 撤回，`0/2 → 3` 定时；已发布编辑/删除返回 `1016`（须先撤回），撤回草稿/待发布返回 `1016`；已是发布态再次发布、已撤回态再次撤回为 200 幂等空操作。撤回后重发更新 `release_time`、保留已读记录并重新推送 WS `NOTICE`。
- 定时发布：`scheduled_publish_time` + `status = 3 待发布`；平台内部调度每 60 秒执行 `UPDATE ... SET status = 1, release_time = NOW(3) WHERE status = 3 AND scheduled_publish_time <= NOW(3)`，条件更新天然幂等，多实例不会重复发布。

### 4.6 附件

- `sys_attachment` 只存元数据，物理路径由 `storage_type`（`local`/`s3`）+ `storage_path` 决定；同一 `md5` 允许多行（秒传复制行、重复上传各持文件）。
- v1.0.2 仅实现 `local`；`s3`（S3 兼容对象存储）在 P3 启用，`storage_type` 枚举与字段保留，历史数据无需迁移。
- `size bigint`、`md5 char(32)`；`is_public` 决定下载走 `path=` 还是 `key=`；`upload_id` 保留分片会话标识，便于清理临时片。
- 逻辑删除后保留行，物理删除提供独立端点（`force`），并清理存储对象；清理失败记 `error_msg` 由任务重试。

### 4.7 日志

- 操作日志与登录日志**物理删除**（页面支持批量删除/清空），不设 `del_flag`，避免日志表膨胀与「删了还在查」的困惑；日志保留策略由平台内部定时任务按 `create_time` 清理（操作/登录日志 180 天）。
- 必带 `trace_id`，与响应体 `traceId` 一致，支持从用户报障反查；`params`/`result` 入库前截断（默认 2000 字符）并脱敏。
- `region` 依赖 IP 归属地库；v1.0.2 未接入，登录/操作日志的 `region` 允许为 `NULL`，前端展示 `-`。
- 数据量大时按月 RANGE 分区：分区键必须进主键，届时主键调整为 `(id, create_time)`；本期不预先分区，保留升级路径。

### 4.8 定时能力边界

- 业务定时任务（报表、同步等）由外部 **snail-job** 调度，系统菜单只保留外链（`sys_menu.menu_type=link`），本系统不存任务定义、不提供任务管理端点。
- 平台内部定时用 Spring `TaskScheduler`，清单固定在代码：公告到点发布（每分钟）、操作/登录日志保留清理（每日）、附件过期分片清理（每日）。不建任务表，执行记录只进应用日志。
- 公告发布用条件更新保证幂等；清理任务按主键分页批量删除，避免长事务与锁表。

### 4.9 轻量待办（`sys_todo`，v1.1）

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `id` | bigint | 雪花主键 |
| `title` | varchar(200) | 必填 |
| `description` | varchar(1000) | 可空 |
| `assignee_id` | bigint | 指派人，必填；默认当前用户 |
| `creator_id` | bigint | 创建人，必填 |
| `due_date` | date | 截止日，必填 |
| `status` | tinyint | 0 待办 / 1 进行中 / 2 已完成 |
| `priority` | tinyint | 0 普通 / 1 重要 / 2 紧急 |
| `related_type` / `related_id` | varchar(20) / bigint | 可选业务关联（notice/file/member） |
| `completed_time` | datetime(3) | 完成时间，可空 |
| 审计/逻辑删除 | — | `create_by/create_time/update_by/update_time/del_flag` |

- 索引：`idx_assignee_status(assignee_id,status)`、`idx_creator(creator_id)`、`idx_due(due_date,status)`、`idx_related(related_type,related_id)`。
- `overdue` 不落库，查询时按 `due_date < CURDATE() AND status <> 2` 计算。
- 行级规则：指派人/创建人/`manage`；`scope=all` 与删除任意对象必须 `manage`。

### 4.10 共享文件域（`sys_file_folder` + `sys_file_item`，v1.1）

`sys_file_folder`：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `id` | bigint | 雪花主键 |
| `parent_id` | bigint | 0 为根 |
| `name` | varchar(60) | 同父级下不重名（服务层校验） |
| `path` | varchar(500) | 物化路径 `/1/12/`，用于子树查询 |
| `owner_id` | bigint | 创建人 |
| `scope_type` | tinyint | 0 全部 / 1 部门 / 2 角色 / 3 仅本人 |
| `scope_id` | bigint | 部门/角色 id，可空 |
| `inherit_scope` | tinyint | 1 继承父级有效范围 |
| `sort` | int | 同级排序 |
| `deleted_time` | datetime(3) | 进回收站时间，可空 |
| 审计/逻辑删除 | — | 同上 |

`sys_file_item`：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `id` | bigint | 雪花主键 |
| `folder_id` | bigint | 所属文件夹 |
| `attachment_id` | bigint | 引用 `sys_attachment.id`，不复制二进制 |
| `display_name` | varchar(255) | 展示名，可改 |
| `uploader_id` | bigint | 上传人 |
| `download_count` | int | 下载次数 |
| `last_download_time` | datetime(3) | 最近下载时间 |
| `deleted_time` | datetime(3) | 进回收站时间，可空 |
| 审计/逻辑删除 | — | 同上 |

- 索引：`sys_file_folder` 用 `idx_parent_id`、`idx_path(191)`、`idx_owner_id`、`idx_scope(scope_type,scope_id)`、`idx_del_time(del_flag,deleted_time)`；`sys_file_item` 用 `idx_folder_time(folder_id,update_time)`、`idx_attachment_id`、`idx_uploader_id`、`idx_del_time(del_flag,deleted_time)`。
- 可见范围单范围 + 继承，收窄规则见 03 文档 6.16；违反返回 1024。
- 回收站保留 30 天，靠 `del_flag + deleted_time` 标记；不提供彻底删除端点，由平台清理任务物理删除。
- 无物理外键；`folder_id`、`attachment_id`、`uploader_id` 为逻辑引用。

### 4.11 P1 预留表（v1.1 不创建）

| 表 | 结构 | 触发条件 |
| --- | --- | --- |
| `sys_file_scope` | PK(`folder_id`,`scope_type`,`scope_id`)；`idx_scope(scope_type,scope_id)`；`create_time` | 出现“一个文件给多个部门/角色”需求时启用，届时生产环境与 schema.sql 同步加表 |
| `sys_user_view` | PK(`user_id`,`view_type`,`menu_id`)；`value_json` JSON；`update_time` | 常用筛选/列设置需要跨设备同步时启用；首版本地 localStorage |

## 5. 建库脚本与版本管理

- `schema.sql` 为 **V1 基线**：建库、建表、基础种子（管理员、超级管理员角色、最小菜单树、字典、配置）。
- 结构演进改用 **Flyway**（`framework-data` 引入，`deploy/db/migration/V{n}__{desc}.sql`），替代旧仓手工维护的 `upgrade-*.sql`：
  - 启动时自动校验并执行，失败即中止启动（避免半升级状态）；
  - `V1__init.sql` 即本文 DDL，后续变更只追加新版本，不改历史脚本；
  - 生产执行前用 `flyway:info` 核对，禁止手工改已执行脚本（校验和不一致会阻断）。
- 种子数据与结构脚本分离：`V1` 保证「能登录、能进首页、能管理用户/角色/菜单」，并内置产品页面菜单与核心字典（与 03 文档权限清单一致）；`V2__seed.sql` 用于补充业务字典、演示公告/附件等示例数据。
- **v1.1 新增 `V3__team_collab.sql`**：创建 `sys_todo`、`sys_file_folder`、`sys_file_item`，并写入 `admin/member/readonly` 三个角色、3 个页面菜单、13 个按钮权限及角色菜单授权；`schema.sql` 已同步为合并基线（新库直接建全量表）。已执行 V1/V2 的环境只跑 V3。
- **v1.1 追加 `V4__menu_sort_v1_1.sql`**：仅修正种子菜单排序——`我的待办/共享文件/成员` 置为 1/2/3，`系统管理/系统监控` 置为 10/20，保证三个协作页面排在工作台之后、系统管理之前；不改表结构与其他字段，语句可重复执行。

## 6. 初始化账号

| 账号 | 密码 | 角色 | 说明 |
| --- | --- | --- | --- |
| `admin` | `123456` | `super_admin` | 首次登录强制修改密码（`password_update_time` 为空触发） |

> 生产部署必须在首次启动后立即改密；`DefaultPasswordSetting` 只用于「新增用户」时的默认值，不作为管理员初始密码来源。

## 7. 容量与演进

- 预估规模：用户 ≤ 1 万、部门 ≤ 2 千、菜单 ≤ 1 千、日志 ≤ 500 万/年、附件元数据 ≤ 100 万。单库单表足够，**不做分库分表**。
- 索引原则：等值查询列建普通索引，列表页固定按 `create_time` 倒序；不给低选择性的 `status` 单独建索引（组合索引前缀才建）。
- 扩展点：`sys_role.data_scope`（数据权限）、`sys_notice_target`（受众扩展）、`sys_attachment.storage_type`（新存储）、日志分区（按时间）。不预留 `tenant_id`，多租户不在本期范围。
- 旧库迁移：整体不在本期范围。若需导入旧数据，单独做一次性 ETL：`'0'/'1'` → `0/1`、`char` 状态 → `tinyint`、`sys_user_dept` 补齐默认部门、公告按旧 `user_scope` 回填 `sys_notice_target`；用户主题可直接使用 [etl/legacy-user-theme-v1.0.5.sql](./etl/legacy-user-theme-v1.0.5.sql)。
