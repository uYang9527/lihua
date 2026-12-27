-- ============================================================
-- LiHua Next 管理端 V1 建库脚本
-- 适用：MySQL 8.0.30+
-- 约定：utf8mb4 / InnoDB / 无物理外键 / 雪花主键（bigint）
-- 说明：本脚本为架构基线（V1），完整菜单与字典种子在 V2 补齐；
--       结构演进由 Flyway 管理，已执行脚本禁止修改。
-- ============================================================

SET NAMES utf8mb4;

CREATE DATABASE IF NOT EXISTS `lihua_next`
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

USE `lihua_next`;

SET FOREIGN_KEY_CHECKS = 0;

DROP TABLE IF EXISTS `sys_job_log`;
DROP TABLE IF EXISTS `sys_job`;
DROP TABLE IF EXISTS `sys_app_version`;
DROP TABLE IF EXISTS `sys_view_tab`;
DROP TABLE IF EXISTS `sys_operate_log`;
DROP TABLE IF EXISTS `sys_login_log`;
DROP TABLE IF EXISTS `sys_attachment`;
DROP TABLE IF EXISTS `sys_user_notice`;
DROP TABLE IF EXISTS `sys_notice_target`;
DROP TABLE IF EXISTS `sys_notice`;
DROP TABLE IF EXISTS `sys_setting`;
DROP TABLE IF EXISTS `sys_dict_data`;
DROP TABLE IF EXISTS `sys_dict_type`;
DROP TABLE IF EXISTS `sys_role_menu`;
DROP TABLE IF EXISTS `sys_user_post`;
DROP TABLE IF EXISTS `sys_user_dept`;
DROP TABLE IF EXISTS `sys_user_role`;
DROP TABLE IF EXISTS `sys_menu`;
DROP TABLE IF EXISTS `sys_role`;
DROP TABLE IF EXISTS `sys_post`;
DROP TABLE IF EXISTS `sys_dept`;
DROP TABLE IF EXISTS `sys_user`;

-- ------------------------------------------------------------
-- 1. 用户
-- ------------------------------------------------------------
CREATE TABLE `sys_user` (
  `id` bigint NOT NULL COMMENT '主键（雪花）',
  `username` varchar(30) NOT NULL COMMENT '用户名',
  `password` varchar(100) NOT NULL COMMENT 'BCrypt 密码',
  `nickname` varchar(20) NOT NULL DEFAULT '' COMMENT '昵称',
  `avatar` varchar(1000) DEFAULT NULL COMMENT '头像 JSON（type/value/backgroundColor）',
  `gender` tinyint NOT NULL DEFAULT 0 COMMENT '性别：0未知 1男 2女',
  `status` tinyint NOT NULL DEFAULT 0 COMMENT '状态：0正常 1停用',
  `email` varchar(100) DEFAULT NULL COMMENT '邮箱',
  `phone_number` varchar(20) DEFAULT NULL COMMENT '手机号',
  `register_type` tinyint NOT NULL DEFAULT 0 COMMENT '来源：0管理员新增 1自助注册',
  `password_update_time` datetime(3) DEFAULT NULL COMMENT '密码最后修改时间',
  `last_login_time` datetime(3) DEFAULT NULL COMMENT '最后登录时间',
  `remark` varchar(500) DEFAULT NULL COMMENT '备注',
  `create_by` bigint DEFAULT NULL COMMENT '创建人id',
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
  `update_by` bigint DEFAULT NULL COMMENT '更新人id',
  `update_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '更新时间',
  `del_flag` tinyint NOT NULL DEFAULT 0 COMMENT '逻辑删除：0未删除 1已删除',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_username` (`username`),
  UNIQUE KEY `uk_email` (`email`),
  UNIQUE KEY `uk_phone_number` (`phone_number`),
  KEY `idx_status` (`status`),
  KEY `idx_create_time` (`create_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci ROW_FORMAT=DYNAMIC COMMENT='用户表';

-- ------------------------------------------------------------
-- 2. 部门（path 物化路径，如 /1/12/135/）
-- ------------------------------------------------------------
CREATE TABLE `sys_dept` (
  `id` bigint NOT NULL COMMENT '主键（雪花）',
  `parent_id` bigint NOT NULL DEFAULT 0 COMMENT '父级id，顶级为0',
  `path` varchar(500) NOT NULL DEFAULT '/' COMMENT '物化路径',
  `name` varchar(60) NOT NULL COMMENT '部门名称',
  `code` varchar(100) NOT NULL COMMENT '部门编码',
  `sort` int NOT NULL DEFAULT 1 COMMENT '排序',
  `status` tinyint NOT NULL DEFAULT 0 COMMENT '状态：0正常 1停用',
  `manager` varchar(30) DEFAULT NULL COMMENT '负责人',
  `phone_number` varchar(20) DEFAULT NULL COMMENT '联系电话',
  `email` varchar(60) DEFAULT NULL COMMENT '邮箱',
  `fax` varchar(60) DEFAULT NULL COMMENT '传真',
  `remark` varchar(500) DEFAULT NULL COMMENT '备注',
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `update_by` bigint DEFAULT NULL,
  `update_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `del_flag` tinyint NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_code` (`code`),
  KEY `idx_parent_id` (`parent_id`),
  KEY `idx_path` (`path`(191))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci ROW_FORMAT=DYNAMIC COMMENT='部门表';

-- ------------------------------------------------------------
-- 3. 岗位
-- ------------------------------------------------------------
CREATE TABLE `sys_post` (
  `id` bigint NOT NULL COMMENT '主键（雪花）',
  `dept_id` bigint NOT NULL COMMENT '所属部门id',
  `dept_code` varchar(100) NOT NULL COMMENT '所属部门编码（冗余）',
  `name` varchar(60) NOT NULL COMMENT '岗位名称',
  `code` varchar(100) NOT NULL COMMENT '岗位编码',
  `sort` int NOT NULL DEFAULT 1 COMMENT '排序',
  `status` tinyint NOT NULL DEFAULT 0 COMMENT '状态：0正常 1停用',
  `manager` varchar(30) DEFAULT NULL COMMENT '负责人',
  `phone_number` varchar(20) DEFAULT NULL COMMENT '联系电话',
  `email` varchar(60) DEFAULT NULL COMMENT '邮箱',
  `fax` varchar(60) DEFAULT NULL COMMENT '传真',
  `remark` varchar(500) DEFAULT NULL,
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `update_by` bigint DEFAULT NULL,
  `update_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `del_flag` tinyint NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_code` (`code`),
  KEY `idx_dept_id` (`dept_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci ROW_FORMAT=DYNAMIC COMMENT='岗位表';

-- ------------------------------------------------------------
-- 4. 角色
-- ------------------------------------------------------------
CREATE TABLE `sys_role` (
  `id` bigint NOT NULL COMMENT '主键（雪花）',
  `name` varchar(60) NOT NULL COMMENT '角色名称',
  `code` varchar(100) NOT NULL COMMENT '角色编码',
  `status` tinyint NOT NULL DEFAULT 0 COMMENT '状态：0正常 1停用',
  `data_scope` tinyint NOT NULL DEFAULT 0 COMMENT '数据范围占位：0全部 1本部门 2本部门及以下 3仅本人',
  `remark` varchar(500) DEFAULT NULL,
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `update_by` bigint DEFAULT NULL,
  `update_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `del_flag` tinyint NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_code` (`code`),
  KEY `idx_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci ROW_FORMAT=DYNAMIC COMMENT='角色表';

-- ------------------------------------------------------------
-- 5. 菜单与权限（directory/page/button/link）
-- ------------------------------------------------------------
CREATE TABLE `sys_menu` (
  `id` bigint NOT NULL COMMENT '主键（雪花）',
  `parent_id` bigint NOT NULL DEFAULT 0 COMMENT '父级id，顶级为0',
  `label` varchar(30) NOT NULL COMMENT '菜单名称',
  `title` varchar(30) DEFAULT NULL COMMENT '悬浮标题',
  `menu_type` varchar(10) NOT NULL COMMENT '类型：directory/page/button/link',
  `router_path` varchar(100) DEFAULT NULL COMMENT '路由地址',
  `component_path` varchar(100) DEFAULT NULL COMMENT '组件路径，如 system/user/index',
  `icon` varchar(100) DEFAULT NULL COMMENT '图标',
  `visible` tinyint NOT NULL DEFAULT 0 COMMENT '显示：0显示 1隐藏',
  `status` tinyint NOT NULL DEFAULT 0 COMMENT '状态：0正常 1停用',
  `perms` varchar(100) DEFAULT NULL COMMENT '权限标识，如 system:user:create',
  `sort` int NOT NULL DEFAULT 1 COMMENT '排序',
  `cache` tinyint NOT NULL DEFAULT 0 COMMENT '页面缓存：0否 1是',
  `link_path` varchar(300) DEFAULT NULL COMMENT '外链地址',
  `link_open_type` varchar(10) DEFAULT NULL COMMENT '外链打开方式：inner/new-page',
  `route_query` varchar(500) DEFAULT NULL COMMENT '路由参数（JSON 串）',
  `view_tab` tinyint NOT NULL DEFAULT 1 COMMENT '显示多标签：0否 1是',
  `remark` varchar(500) DEFAULT NULL,
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `update_by` bigint DEFAULT NULL,
  `update_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `del_flag` tinyint NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_perms` (`perms`),
  KEY `idx_parent_id` (`parent_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci ROW_FORMAT=DYNAMIC COMMENT='菜单与权限表';

-- ------------------------------------------------------------
-- 6. 关联表
-- ------------------------------------------------------------
CREATE TABLE `sys_user_role` (
  `user_id` bigint NOT NULL,
  `role_id` bigint NOT NULL,
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`user_id`, `role_id`),
  KEY `idx_role_id` (`role_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='用户-角色';

CREATE TABLE `sys_user_dept` (
  `user_id` bigint NOT NULL,
  `dept_id` bigint NOT NULL,
  `default_dept` tinyint NOT NULL DEFAULT 0 COMMENT '默认部门：0否 1是',
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`user_id`, `dept_id`),
  KEY `idx_dept_id` (`dept_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='用户-部门';

CREATE TABLE `sys_user_post` (
  `user_id` bigint NOT NULL,
  `post_id` bigint NOT NULL,
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`user_id`, `post_id`),
  KEY `idx_post_id` (`post_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='用户-岗位';

CREATE TABLE `sys_role_menu` (
  `role_id` bigint NOT NULL,
  `menu_id` bigint NOT NULL,
  PRIMARY KEY (`role_id`, `menu_id`),
  KEY `idx_menu_id` (`menu_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='角色-菜单';

-- ------------------------------------------------------------
-- 7. 字典
-- ------------------------------------------------------------
CREATE TABLE `sys_dict_type` (
  `id` bigint NOT NULL,
  `name` varchar(30) NOT NULL COMMENT '类型名称',
  `code` varchar(30) NOT NULL COMMENT '类型编码',
  `type` tinyint NOT NULL DEFAULT 0 COMMENT '0普通 1树形',
  `business_domain` varchar(30) DEFAULT NULL COMMENT '业务域',
  `status` tinyint NOT NULL DEFAULT 0,
  `remark` varchar(200) DEFAULT NULL,
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `update_by` bigint DEFAULT NULL,
  `update_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `del_flag` tinyint NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_code` (`code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='字典类型';

CREATE TABLE `sys_dict_data` (
  `id` bigint NOT NULL,
  `parent_id` bigint NOT NULL DEFAULT 0 COMMENT '树形字典父级id',
  `dict_type_code` varchar(30) NOT NULL COMMENT '字典类型编码',
  `label` varchar(30) NOT NULL COMMENT '显示名',
  `value` varchar(30) NOT NULL COMMENT '值（代码所有，界面禁改）',
  `sort` int NOT NULL DEFAULT 1,
  `status` tinyint NOT NULL DEFAULT 0,
  `tag_style` varchar(100) DEFAULT NULL COMMENT '标签样式',
  `remark` varchar(200) DEFAULT NULL,
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `update_by` bigint DEFAULT NULL,
  `update_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `del_flag` tinyint NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_type_value` (`dict_type_code`, `value`),
  KEY `idx_type_code` (`dict_type_code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='字典数据';

-- ------------------------------------------------------------
-- 8. 系统配置
-- ------------------------------------------------------------
CREATE TABLE `sys_setting` (
  `setting_key` varchar(100) NOT NULL COMMENT '配置key',
  `value_json` json DEFAULT NULL COMMENT '配置JSON',
  `remark` varchar(200) DEFAULT NULL,
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `update_by` bigint DEFAULT NULL,
  `update_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `del_flag` tinyint NOT NULL DEFAULT 0,
  PRIMARY KEY (`setting_key`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='系统配置';

-- ------------------------------------------------------------
-- 9. 通知公告
-- ------------------------------------------------------------
CREATE TABLE `sys_notice` (
  `id` bigint NOT NULL,
  `title` varchar(100) NOT NULL,
  `type` tinyint NOT NULL DEFAULT 1 COMMENT '1通知 2公告',
  `priority` tinyint NOT NULL DEFAULT 0 COMMENT '0普通 1重要 2紧急',
  `status` tinyint NOT NULL DEFAULT 0 COMMENT '0草稿 1已发布 2已撤回',
  `scope_type` tinyint NOT NULL DEFAULT 0 COMMENT '0全员 1部门 2角色 3用户',
  `content` longtext COMMENT '富文本HTML',
  `icon` varchar(100) DEFAULT NULL,
  `release_time` datetime(3) DEFAULT NULL,
  `release_by` bigint DEFAULT NULL,
  `remark` varchar(500) DEFAULT NULL,
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `update_by` bigint DEFAULT NULL,
  `update_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `del_flag` tinyint NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  KEY `idx_status_type` (`status`, `type`),
  KEY `idx_release_time` (`release_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='通知公告';

CREATE TABLE `sys_notice_target` (
  `notice_id` bigint NOT NULL,
  `target_type` tinyint NOT NULL COMMENT '1部门 2角色 3用户',
  `target_id` bigint NOT NULL,
  PRIMARY KEY (`notice_id`, `target_type`, `target_id`),
  KEY `idx_target` (`target_type`, `target_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='公告受众';

CREATE TABLE `sys_user_notice` (
  `user_id` bigint NOT NULL,
  `notice_id` bigint NOT NULL,
  `read_flag` tinyint NOT NULL DEFAULT 0 COMMENT '0未读 1已读',
  `read_time` datetime(3) DEFAULT NULL,
  `star_flag` tinyint NOT NULL DEFAULT 0 COMMENT '0未收藏 1已收藏',
  PRIMARY KEY (`user_id`, `notice_id`),
  KEY `idx_notice_id` (`notice_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='用户公告状态';

-- ------------------------------------------------------------
-- 10. 附件（元数据，物理文件在存储层）
-- ------------------------------------------------------------
CREATE TABLE `sys_attachment` (
  `id` bigint NOT NULL,
  `storage_type` varchar(20) NOT NULL DEFAULT 'local' COMMENT 'local/s3',
  `storage_path` varchar(500) NOT NULL COMMENT '对象键或相对路径',
  `original_name` varchar(255) NOT NULL COMMENT '原始文件名',
  `extension_name` varchar(50) DEFAULT NULL,
  `content_type` varchar(200) DEFAULT NULL,
  `size` bigint NOT NULL DEFAULT 0 COMMENT '字节数',
  `md5` char(32) DEFAULT NULL COMMENT '内容MD5',
  `business_code` varchar(100) DEFAULT NULL COMMENT '业务编码',
  `business_name` varchar(100) DEFAULT NULL,
  `is_public` tinyint NOT NULL DEFAULT 0 COMMENT '0私密 1公开',
  `status` tinyint NOT NULL DEFAULT 0 COMMENT '0正常 1异常',
  `error_msg` varchar(1000) DEFAULT NULL,
  `upload_id` varchar(100) DEFAULT NULL COMMENT '分片会话id',
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `update_by` bigint DEFAULT NULL,
  `update_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `del_flag` tinyint NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  KEY `idx_md5` (`md5`),
  KEY `idx_business_code` (`business_code`),
  KEY `idx_create_time` (`create_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='附件元数据';

-- ------------------------------------------------------------
-- 11. 日志（物理删除，无 del_flag）
-- ------------------------------------------------------------
CREATE TABLE `sys_login_log` (
  `id` bigint NOT NULL,
  `username` varchar(30) DEFAULT NULL,
  `ip` varchar(45) DEFAULT NULL,
  `region` varchar(64) DEFAULT NULL,
  `browser` varchar(64) DEFAULT NULL,
  `os` varchar(64) DEFAULT NULL,
  `client_type` varchar(20) DEFAULT NULL,
  `status` tinyint NOT NULL DEFAULT 0 COMMENT '0成功 1失败',
  `msg` varchar(200) DEFAULT NULL,
  `user_agent` varchar(500) DEFAULT NULL,
  `cache_key` varchar(200) DEFAULT NULL COMMENT '会话key',
  `trace_id` varchar(32) DEFAULT NULL,
  `login_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`id`),
  KEY `idx_login_time` (`login_time`),
  KEY `idx_username_time` (`username`, `login_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='登录日志';

CREATE TABLE `sys_operate_log` (
  `id` bigint NOT NULL,
  `module` varchar(50) DEFAULT NULL COMMENT '模块',
  `description` varchar(100) DEFAULT NULL COMMENT '操作描述',
  `type_code` varchar(50) DEFAULT NULL,
  `request_method` varchar(10) DEFAULT NULL,
  `url` varchar(500) DEFAULT NULL,
  `class_name` varchar(200) DEFAULT NULL,
  `method_name` varchar(200) DEFAULT NULL,
  `ip` varchar(45) DEFAULT NULL,
  `region` varchar(64) DEFAULT NULL,
  `username` varchar(30) DEFAULT NULL,
  `create_by` bigint DEFAULT NULL,
  `create_name` varchar(60) DEFAULT NULL,
  `cost_ms` int DEFAULT NULL,
  `status` tinyint NOT NULL DEFAULT 0 COMMENT '0成功 1失败',
  `error_msg` varchar(500) DEFAULT NULL,
  `params` text COMMENT '入参（脱敏截断）',
  `result` text COMMENT '结果（截断）',
  `trace_id` varchar(32) DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`id`),
  KEY `idx_create_time` (`create_time`),
  KEY `idx_username_time` (`username`, `create_time`),
  KEY `idx_trace_id` (`trace_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='操作日志';

-- ------------------------------------------------------------
-- 12. 多标签
-- ------------------------------------------------------------
CREATE TABLE `sys_view_tab` (
  `user_id` bigint NOT NULL,
  `menu_id` bigint NOT NULL,
  `affix` tinyint NOT NULL DEFAULT 0 COMMENT '固定：0否 1是',
  `star` tinyint NOT NULL DEFAULT 0 COMMENT '收藏：0否 1是',
  `sort` int NOT NULL DEFAULT 1,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`user_id`, `menu_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='用户多标签设置';

-- ------------------------------------------------------------
-- 13. 定时任务
-- ------------------------------------------------------------
CREATE TABLE `sys_job` (
  `id` bigint NOT NULL,
  `name` varchar(60) NOT NULL COMMENT '任务名称',
  `handler` varchar(100) NOT NULL COMMENT 'JobHandler Bean 名',
  `cron` varchar(100) NOT NULL COMMENT 'cron 表达式',
  `params` varchar(2000) DEFAULT NULL COMMENT '参数JSON',
  `status` tinyint NOT NULL DEFAULT 1 COMMENT '0正常 1停用',
  `concurrent` tinyint NOT NULL DEFAULT 0 COMMENT '允许并发：0否 1是',
  `misfire_policy` tinyint NOT NULL DEFAULT 0 COMMENT '0立即补偿 1忽略',
  `retry_count` int NOT NULL DEFAULT 0,
  `last_fire_time` datetime(3) DEFAULT NULL,
  `next_fire_time` datetime(3) DEFAULT NULL,
  `last_result` tinyint DEFAULT NULL COMMENT '0成功 1失败',
  `last_cost_ms` int DEFAULT NULL,
  `version` int NOT NULL DEFAULT 0 COMMENT '乐观锁',
  `remark` varchar(500) DEFAULT NULL,
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `update_by` bigint DEFAULT NULL,
  `update_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `del_flag` tinyint NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_handler` (`handler`),
  KEY `idx_status_next_fire` (`status`, `next_fire_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='定时任务';

CREATE TABLE `sys_job_log` (
  `id` bigint NOT NULL,
  `job_id` bigint NOT NULL,
  `job_name` varchar(60) DEFAULT NULL,
  `handler` varchar(100) DEFAULT NULL,
  `start_time` datetime(3) NOT NULL,
  `end_time` datetime(3) DEFAULT NULL,
  `cost_ms` int DEFAULT NULL,
  `status` tinyint NOT NULL DEFAULT 0 COMMENT '0成功 1失败',
  `result` text,
  `error_msg` text,
  `trace_id` varchar(32) DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`id`),
  KEY `idx_job_start` (`job_id`, `start_time`),
  KEY `idx_start_time` (`start_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='任务执行日志';

-- ------------------------------------------------------------
-- 14. App 版本（P1 可选）
-- ------------------------------------------------------------
CREATE TABLE `sys_app_version` (
  `id` bigint NOT NULL,
  `version_name` varchar(20) NOT NULL,
  `version_code` int NOT NULL,
  `platform` varchar(10) NOT NULL,
  `download_url` varchar(500) NOT NULL,
  `wgt_enabled` tinyint NOT NULL DEFAULT 0,
  `wgt_download_url` varchar(500) DEFAULT NULL,
  `update_content` text,
  `status` tinyint NOT NULL DEFAULT 0 COMMENT '0草稿 1已发布 2已下线',
  `publish_time` datetime(3) DEFAULT NULL,
  `create_by` bigint DEFAULT NULL,
  `create_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `update_by` bigint DEFAULT NULL,
  `update_time` datetime(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `del_flag` tinyint NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_platform_version` (`platform`, `version_code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='App版本发布';

SET FOREIGN_KEY_CHECKS = 1;

-- ============================================================
-- 基础种子（V1 仅保证可登录、可进首页、可管理用户/角色/菜单）
-- ============================================================

-- 部门
INSERT INTO `sys_dept` (`id`, `parent_id`, `path`, `name`, `code`, `sort`, `status`) VALUES
  (1, 0, '/1/', '总部', 'headquarters', 1, 0);

-- 角色
INSERT INTO `sys_role` (`id`, `name`, `code`, `status`, `remark`) VALUES
  (1, '超级管理员', 'super_admin', 0, '拥有全部权限，权限装配时取全量 perms');

-- 用户：admin / 123456（BCrypt），首次登录强制改密
INSERT INTO `sys_user` (`id`, `username`, `password`, `nickname`, `status`, `register_type`, `remark`) VALUES
  (1, 'admin', '$2a$10$pLNwhfNEckhXuwd3nTkPKec3J9JrYgz560F.ixtdkBNX9Y0gEbJwi', '超级管理员', 0, 0, '初始管理员');

INSERT INTO `sys_user_role` (`user_id`, `role_id`) VALUES (1, 1);
INSERT INTO `sys_user_dept` (`user_id`, `dept_id`, `default_dept`) VALUES (1, 1, 1);

-- 菜单：目录 / 页面 / 按钮（perms 与 03 文档权限清单一致）
INSERT INTO `sys_menu` (`id`, `parent_id`, `label`, `menu_type`, `router_path`, `component_path`, `icon`, `visible`, `status`, `perms`, `sort`) VALUES
  (1000, 0, '系统管理', 'directory', '/system', NULL, 'SettingOutlined', 0, 0, NULL, 1),
  (1100, 1000, '用户管理', 'page', '/system/user', 'system/user/index', 'UserOutlined', 0, 0, NULL, 1),
  (1101, 1100, '用户查询', 'button', NULL, NULL, NULL, 0, 0, 'system:user:read', 1),
  (1102, 1100, '用户新增', 'button', NULL, NULL, NULL, 0, 0, 'system:user:create', 2),
  (1103, 1100, '用户编辑', 'button', NULL, NULL, NULL, 0, 0, 'system:user:update', 3),
  (1104, 1100, '用户删除', 'button', NULL, NULL, NULL, 0, 0, 'system:user:delete', 4),
  (1105, 1100, '重置密码', 'button', NULL, NULL, NULL, 0, 0, 'system:user:reset-password', 5),
  (1106, 1100, '用户导入', 'button', NULL, NULL, NULL, 0, 0, 'system:user:import', 6),
  (1107, 1100, '用户导出', 'button', NULL, NULL, NULL, 0, 0, 'system:user:export', 7),
  (1200, 1000, '角色管理', 'page', '/system/role', 'system/role/index', 'TeamOutlined', 0, 0, NULL, 2),
  (1201, 1200, '角色查询', 'button', NULL, NULL, NULL, 0, 0, 'system:role:read', 1),
  (1202, 1200, '角色新增', 'button', NULL, NULL, NULL, 0, 0, 'system:role:create', 2),
  (1203, 1200, '角色编辑', 'button', NULL, NULL, NULL, 0, 0, 'system:role:update', 3),
  (1204, 1200, '角色删除', 'button', NULL, NULL, NULL, 0, 0, 'system:role:delete', 4),
  (1205, 1200, '分配菜单', 'button', NULL, NULL, NULL, 0, 0, 'system:role:assign-menu', 5),
  (1206, 1200, '授权用户', 'button', NULL, NULL, NULL, 0, 0, 'system:role:assign-user', 6),
  (1300, 1000, '菜单管理', 'page', '/system/menu', 'system/menu/index', 'BarsOutlined', 0, 0, NULL, 3),
  (1301, 1300, '菜单查询', 'button', NULL, NULL, NULL, 0, 0, 'system:menu:read', 1),
  (1302, 1300, '菜单新增', 'button', NULL, NULL, NULL, 0, 0, 'system:menu:create', 2),
  (1303, 1300, '菜单编辑', 'button', NULL, NULL, NULL, 0, 0, 'system:menu:update', 3),
  (1304, 1300, '菜单删除', 'button', NULL, NULL, NULL, 0, 0, 'system:menu:delete', 4),
  (1400, 1000, '部门管理', 'page', '/system/dept', 'system/dept/index', 'ApartmentOutlined', 0, 0, NULL, 4),
  (1401, 1400, '部门查询', 'button', NULL, NULL, NULL, 0, 0, 'system:dept:read', 1),
  (1402, 1400, '部门新增', 'button', NULL, NULL, NULL, 0, 0, 'system:dept:create', 2),
  (1403, 1400, '部门编辑', 'button', NULL, NULL, NULL, 0, 0, 'system:dept:update', 3),
  (1404, 1400, '部门删除', 'button', NULL, NULL, NULL, 0, 0, 'system:dept:delete', 4),
  (1405, 1400, '部门导出', 'button', NULL, NULL, NULL, 0, 0, 'system:dept:export', 5),
  (1500, 1000, '岗位管理', 'page', '/system/post', 'system/post/index', 'ScheduleOutlined', 0, 0, NULL, 5),
  (1501, 1500, '岗位查询', 'button', NULL, NULL, NULL, 0, 0, 'system:post:read', 1),
  (1502, 1500, '岗位新增', 'button', NULL, NULL, NULL, 0, 0, 'system:post:create', 2),
  (1503, 1500, '岗位编辑', 'button', NULL, NULL, NULL, 0, 0, 'system:post:update', 3),
  (1504, 1500, '岗位删除', 'button', NULL, NULL, NULL, 0, 0, 'system:post:delete', 4),
  (1505, 1500, '岗位导出', 'button', NULL, NULL, NULL, 0, 0, 'system:post:export', 5),
  (1600, 1000, '字典管理', 'page', '/system/dict', 'system/dict/index', 'ReadOutlined', 0, 0, NULL, 6),
  (1601, 1600, '字典查询', 'button', NULL, NULL, NULL, 0, 0, 'system:dict:read', 1),
  (1602, 1600, '字典新增', 'button', NULL, NULL, NULL, 0, 0, 'system:dict:create', 2),
  (1603, 1600, '字典编辑', 'button', NULL, NULL, NULL, 0, 0, 'system:dict:update', 3),
  (1604, 1600, '字典删除', 'button', NULL, NULL, NULL, 0, 0, 'system:dict:delete', 4),
  (1605, 1600, '刷新缓存', 'button', NULL, NULL, NULL, 0, 0, 'system:dict:reload', 5),
  (1700, 1000, '通知公告', 'page', '/system/notice', 'system/notice/index', 'MessageOutlined', 0, 0, NULL, 7),
  (1701, 1700, '公告查询', 'button', NULL, NULL, NULL, 0, 0, 'system:notice:read', 1),
  (1702, 1700, '公告新增', 'button', NULL, NULL, NULL, 0, 0, 'system:notice:create', 2),
  (1703, 1700, '公告编辑', 'button', NULL, NULL, NULL, 0, 0, 'system:notice:update', 3),
  (1704, 1700, '公告删除', 'button', NULL, NULL, NULL, 0, 0, 'system:notice:delete', 4),
  (1705, 1700, '公告发布', 'button', NULL, NULL, NULL, 0, 0, 'system:notice:publish', 5),
  (1706, 1700, '公告撤回', 'button', NULL, NULL, NULL, 0, 0, 'system:notice:revoke', 6),
  (1800, 1000, '附件管理', 'page', '/system/attachment', 'system/attachment/index', 'ProfileOutlined', 0, 0, NULL, 8),
  (1801, 1800, '附件查询', 'button', NULL, NULL, NULL, 0, 0, 'system:attachment:read', 1),
  (1802, 1800, '附件上传', 'button', NULL, NULL, NULL, 0, 0, 'system:attachment:upload', 2),
  (1803, 1800, '附件删除', 'button', NULL, NULL, NULL, 0, 0, 'system:attachment:delete', 3),
  (1900, 1000, '日志管理', 'directory', '/system/log', NULL, 'FileSearchOutlined', 0, 0, NULL, 9),
  (1910, 1900, '登录日志', 'page', '/system/log/login', 'system/log/login/index', 'FileProtectOutlined', 0, 0, NULL, 1),
  (1911, 1900, '日志查询', 'button', NULL, NULL, NULL, 0, 0, 'system:log:read', 1),
  (1912, 1900, '日志删除', 'button', NULL, NULL, NULL, 0, 0, 'system:log:delete', 2),
  (1913, 1900, '日志导出', 'button', NULL, NULL, NULL, 0, 0, 'system:log:export', 3),
  (1920, 1900, '操作日志', 'page', '/system/log/operate', 'system/log/operate/index', 'FileSyncOutlined', 0, 0, NULL, 2),
  (1950, 1000, '系统设置', 'page', '/system/setting', 'system/setting/index', 'ControlOutlined', 0, 0, NULL, 10),
  (1951, 1950, '设置查询', 'button', NULL, NULL, NULL, 0, 0, 'system:setting:read', 1),
  (1952, 1950, '设置保存', 'button', NULL, NULL, NULL, 0, 0, 'system:setting:update', 2),
  (2000, 0, '系统监控', 'directory', '/monitor', NULL, 'FundViewOutlined', 0, 0, NULL, 2),
  (2100, 2000, '在线用户', 'page', '/monitor/logged-user', 'monitor/logged-user/index', 'UserSwitchOutlined', 0, 0, NULL, 1),
  (2101, 2100, '在线查询', 'button', NULL, NULL, NULL, 0, 0, 'monitor:logged-user:read', 1),
  (2102, 2100, '强制下线', 'button', NULL, NULL, NULL, 0, 0, 'monitor:logged-user:force-logout', 2),
  (2200, 2000, '缓存监控', 'page', '/monitor/cache', 'monitor/cache/index', 'CodepenOutlined', 0, 0, NULL, 2),
  (2201, 2200, '缓存查询', 'button', NULL, NULL, NULL, 0, 0, 'monitor:cache:read', 1),
  (2202, 2200, '缓存删除', 'button', NULL, NULL, NULL, 0, 0, 'monitor:cache:delete', 2),
  (2300, 2000, '服务监控', 'page', '/monitor/server', 'monitor/server/index', 'CloudServerOutlined', 0, 0, NULL, 3),
  (2301, 2300, '服务查询', 'button', NULL, NULL, NULL, 0, 0, 'monitor:server:read', 1),
  (2400, 2000, '定时任务', 'page', '/monitor/job', 'monitor/job/index', 'FieldTimeOutlined', 0, 0, NULL, 4),
  (2401, 2400, '任务查询', 'button', NULL, NULL, NULL, 0, 0, 'monitor:job:read', 1),
  (2402, 2400, '任务新增', 'button', NULL, NULL, NULL, 0, 0, 'monitor:job:create', 2),
  (2403, 2400, '任务编辑', 'button', NULL, NULL, NULL, 0, 0, 'monitor:job:update', 3),
  (2404, 2400, '任务删除', 'button', NULL, NULL, NULL, 0, 0, 'monitor:job:delete', 4),
  (2405, 2400, '立即执行', 'button', NULL, NULL, NULL, 0, 0, 'monitor:job:run', 5);

-- 超级管理员默认拥有全部菜单（权限装配仍以全量 perms 为准，此处保证菜单树一致）
INSERT INTO `sys_role_menu` (`role_id`, `menu_id`)
SELECT 1, `id` FROM `sys_menu`;

-- 字典类型
INSERT INTO `sys_dict_type` (`id`, `name`, `code`, `type`, `business_domain`, `status`) VALUES
  (1, '系统状态', 'sys_status', 0, 'system', 0),
  (2, '性别', 'sys_gender', 0, 'system', 0),
  (3, '是否', 'sys_whether', 0, 'system', 0),
  (4, '公告类型', 'sys_notice_type', 0, 'system', 0),
  (5, '公告优先级', 'sys_notice_priority', 0, 'system', 0),
  (6, '客户端类型', 'sys_client_type', 0, 'system', 0),
  (7, '日志状态', 'sys_log_status', 0, 'system', 0),
  (8, '任务状态', 'sys_job_status', 0, 'system', 0);

-- 字典数据
INSERT INTO `sys_dict_data` (`id`, `dict_type_code`, `label`, `value`, `sort`, `status`, `tag_style`) VALUES
  (1, 'sys_status', '正常', '0', 1, 0, 'success'),
  (2, 'sys_status', '停用', '1', 2, 0, 'default'),
  (3, 'sys_gender', '未知', '0', 1, 0, 'default'),
  (4, 'sys_gender', '男', '1', 2, 0, 'processing'),
  (5, 'sys_gender', '女', '2', 3, 0, 'magenta'),
  (6, 'sys_whether', '否', '0', 1, 0, 'default'),
  (7, 'sys_whether', '是', '1', 2, 0, 'success'),
  (8, 'sys_notice_type', '通知', '1', 1, 0, 'processing'),
  (9, 'sys_notice_type', '公告', '2', 2, 0, 'warning'),
  (10, 'sys_notice_priority', '普通', '0', 1, 0, 'default'),
  (11, 'sys_notice_priority', '重要', '1', 2, 0, 'warning'),
  (12, 'sys_notice_priority', '紧急', '2', 3, 0, 'error'),
  (13, 'sys_client_type', 'Web', 'web', 1, 0, 'default'),
  (14, 'sys_client_type', 'App', 'app', 2, 0, 'default'),
  (15, 'sys_log_status', '成功', '0', 1, 0, 'success'),
  (16, 'sys_log_status', '失败', '1', 2, 0, 'error'),
  (17, 'sys_job_status', '正常', '0', 1, 0, 'success'),
  (18, 'sys_job_status', '停用', '1', 2, 0, 'default');

-- 系统配置
INSERT INTO `sys_setting` (`setting_key`, `value_json`, `remark`) VALUES
  ('CaptchaSetting', '{"web":{"enable":false,"types":["SLIDER"]},"app":{"enable":false,"types":[]}}', '验证码开关与类型'),
  ('DefaultPasswordSetting', '{"defaultPassword":"123456"}', '新增用户默认密码'),
  ('SignUpSetting', '{"enable":false,"deptIds":[],"defaultDeptId":"","postIds":[],"roleIds":[]}', '自助注册'),
  ('GrayModelSetting', '{"enable":false}', '灰色模式'),
  ('SameAccountLoginSetting', '{"enable":false,"maximum":1}', '同账号登录限制'),
  ('IntervalUpdatePasswordSetting', '{"enable":false,"unit":"month","value":3}', '定期改密'),
  ('RestrictAccessIpSetting', '{"enable":false,"ipList":[]}', 'IP 访问限制');

-- 内置任务（默认停用，启用前确认 JobHandler 已实现）
INSERT INTO `sys_job` (`id`, `name`, `handler`, `cron`, `params`, `status`, `concurrent`, `misfire_policy`, `retry_count`, `remark`) VALUES
  (1, '清理过期日志', 'cleanExpiredLogJob', '0 0 3 * * ?', '{"operateLogDays":180,"loginLogDays":180,"jobLogDays":90}', 1, 0, 1, 3, '按保留策略清理日志');
