-- ============================================================
-- V3__team_collab.sql
-- v1.1.0 小团队体验：轻量待办 + 共享文件 + 角色模板种子
-- 适用：已执行 V1__init.sql / V2__seed.sql 的环境；新库由 Flyway 顺序执行
-- 说明：只新增表、菜单、角色与授权；不修改任何既有表结构或 v1.0.5 权限
-- 节点：本脚本新增 16 个菜单节点（3 页面 + 13 按钮），与 V1 的 69 合计 85；权限合计 64（51 + 13）
-- ============================================================

CREATE TABLE `sys_todo` (
  `id` bigint NOT NULL COMMENT '主键（雪花）',
  `title` varchar(200) NOT NULL COMMENT '标题',
  `description` varchar(1000) DEFAULT NULL COMMENT '描述',
  `assignee_id` bigint NOT NULL COMMENT '指派人',
  `creator_id` bigint NOT NULL COMMENT '创建人',
  `due_date` date NOT NULL COMMENT '截止日',
  `status` tinyint NOT NULL DEFAULT 0 COMMENT '0待办 1进行中 2已完成',
  `priority` tinyint NOT NULL DEFAULT 0 COMMENT '0普通 1重要 2紧急',
  `related_type` varchar(20) DEFAULT NULL COMMENT '关联类型 notice/file/member',
  `related_id` bigint DEFAULT NULL COMMENT '关联业务id',
  `completed_time` datetime(3) DEFAULT NULL COMMENT '完成时间',
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `update_by` bigint DEFAULT NULL,
  `update_time` datetime(3) DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP(3),
  `del_flag` tinyint NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  KEY `idx_assignee_status` (`assignee_id`, `status`),
  KEY `idx_creator` (`creator_id`),
  KEY `idx_due` (`due_date`, `status`),
  KEY `idx_related` (`related_type`, `related_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='轻量待办';

CREATE TABLE `sys_file_folder` (
  `id` bigint NOT NULL COMMENT '主键（雪花）',
  `parent_id` bigint NOT NULL DEFAULT 0 COMMENT '父级id，根为0',
  `name` varchar(60) NOT NULL COMMENT '文件夹名称',
  `path` varchar(500) NOT NULL COMMENT '物化路径 /1/12/',
  `owner_id` bigint NOT NULL COMMENT '创建人',
  `scope_type` tinyint NOT NULL DEFAULT 0 COMMENT '0全部 1部门 2角色 3仅本人',
  `scope_id` bigint DEFAULT NULL COMMENT '部门/角色id',
  `inherit_scope` tinyint NOT NULL DEFAULT 1 COMMENT '1继承父级有效范围',
  `sort` int NOT NULL DEFAULT 1 COMMENT '同级排序',
  `deleted_time` datetime(3) DEFAULT NULL COMMENT '进回收站时间',
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `update_by` bigint DEFAULT NULL,
  `update_time` datetime(3) DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP(3),
  `del_flag` tinyint NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  KEY `idx_parent_id` (`parent_id`),
  KEY `idx_path` (`path`(191)),
  KEY `idx_owner_id` (`owner_id`),
  KEY `idx_scope` (`scope_type`, `scope_id`),
  KEY `idx_del_time` (`del_flag`, `deleted_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='共享文件夹';

CREATE TABLE `sys_file_item` (
  `id` bigint NOT NULL COMMENT '主键（雪花）',
  `folder_id` bigint NOT NULL COMMENT '所属文件夹',
  `attachment_id` bigint NOT NULL COMMENT '引用 sys_attachment.id',
  `display_name` varchar(255) NOT NULL COMMENT '展示名',
  `uploader_id` bigint NOT NULL COMMENT '上传人',
  `download_count` int NOT NULL DEFAULT 0 COMMENT '下载次数',
  `last_download_time` datetime(3) DEFAULT NULL COMMENT '最近下载时间',
  `deleted_time` datetime(3) DEFAULT NULL COMMENT '进回收站时间',
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `update_by` bigint DEFAULT NULL,
  `update_time` datetime(3) DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP(3),
  `del_flag` tinyint NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  KEY `idx_folder_time` (`folder_id`, `update_time`),
  KEY `idx_attachment_id` (`attachment_id`),
  KEY `idx_uploader_id` (`uploader_id`),
  KEY `idx_del_time` (`del_flag`, `deleted_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='共享文件业务归属';

-- 角色模板种子：使用固定 id 9001–9003；若 code 已存在则保留既有角色，授权按 code 解析
INSERT IGNORE INTO `sys_role` (`id`, `name`, `code`, `status`, `remark`) VALUES
  (9001, '管理员', 'admin', 0, 'v1.1 角色模板：除超级管理员外的管理角色'),
  (9002, '普通成员', 'member', 0, 'v1.1 角色模板：待办、共享文件、成员卡片、公告'),
  (9003, '只读', 'readonly', 0, 'v1.1 角色模板：只读待办/文件/成员/公告');

-- 页面与按钮（3 个页面 + 13 个按钮）
INSERT INTO `sys_menu` (`id`, `parent_id`, `label`, `menu_type`, `router_path`, `component_path`, `icon`, `visible`, `status`, `perms`, `sort`) VALUES
  (3000, 0, '我的待办', 'page', '/todos', 'todo/index', 'CheckSquareOutlined', 0, 0, NULL, 3),
  (3001, 3000, '查询待办', 'button', NULL, NULL, NULL, 0, 0, 'system:todo:read', 1),
  (3002, 3000, '新建待办', 'button', NULL, NULL, NULL, 0, 0, 'system:todo:create', 2),
  (3003, 3000, '编辑待办', 'button', NULL, NULL, NULL, 0, 0, 'system:todo:update', 3),
  (3004, 3000, '删除待办', 'button', NULL, NULL, NULL, 0, 0, 'system:todo:delete', 4),
  (3005, 3000, '指派他人', 'button', NULL, NULL, NULL, 0, 0, 'system:todo:assign', 5),
  (3006, 3000, '管理全部待办', 'button', NULL, NULL, NULL, 0, 0, 'system:todo:manage', 6),
  (3100, 0, '共享文件', 'page', '/files', 'file/index', 'FolderOpenOutlined', 0, 0, NULL, 4),
  (3101, 3100, '查询文件', 'button', NULL, NULL, NULL, 0, 0, 'system:file:read', 1),
  (3102, 3100, '上传文件/新建文件夹', 'button', NULL, NULL, NULL, 0, 0, 'system:file:upload', 2),
  (3103, 3100, '编辑/移动', 'button', NULL, NULL, NULL, 0, 0, 'system:file:update', 3),
  (3104, 3100, '删除/恢复', 'button', NULL, NULL, NULL, 0, 0, 'system:file:delete', 4),
  (3105, 3100, '管理全部文件', 'button', NULL, NULL, NULL, 0, 0, 'system:file:manage', 5),
  (3200, 0, '成员', 'page', '/members', 'directory/index', 'TeamOutlined', 0, 0, NULL, 5),
  (3201, 3200, '查看成员', 'button', NULL, NULL, NULL, 0, 0, 'system:directory:read', 1),
  (3202, 3200, '查看完整手机号/导出', 'button', NULL, NULL, NULL, 0, 0, 'system:directory:contact', 2);

-- 角色模板默认菜单授权：按 code 解析，避免硬编码角色 id
INSERT IGNORE INTO `sys_role_menu` (`role_id`, `menu_id`)
SELECT r.`id`, m.`id` FROM `sys_role` r JOIN `sys_menu` m ON 1=1
WHERE r.`code` = 'admin';

INSERT IGNORE INTO `sys_role_menu` (`role_id`, `menu_id`)
SELECT r.`id`, m.`id` FROM `sys_role` r JOIN `sys_menu` m ON 1=1
WHERE r.`code` = 'member'
  AND (m.`id` = 1000
       OR m.`router_path` IN ('/todos', '/files', '/members', '/system/notice')
       OR m.`perms` IN ('system:todo:read', 'system:todo:create', 'system:todo:update', 'system:todo:assign',
                        'system:file:read', 'system:file:upload', 'system:directory:read', 'system:notice:read'));

INSERT IGNORE INTO `sys_role_menu` (`role_id`, `menu_id`)
SELECT r.`id`, m.`id` FROM `sys_role` r JOIN `sys_menu` m ON 1=1
WHERE r.`code` = 'readonly'
  AND (m.`id` = 1000
       OR m.`router_path` IN ('/todos', '/files', '/members', '/system/notice')
       OR m.`perms` IN ('system:todo:read', 'system:file:read', 'system:directory:read', 'system:notice:read'));
