-- ============================================================
-- LiHua Next v1.0.5 一次性迁移：旧主题 -> sys_setting.user_theme:{userId}
-- 源：旧库 sys_user.theme（varchar(4000)，前端 serializeThemeState 后的外观 JSON）
-- 目标：新库 sys_setting(setting_key='user_theme:{userId}', group_code='system',
--       value_json={"mode":"light|dark|system","colorPrimary":"CSS 颜色值"})
-- 适用：MySQL 8.0.19+
-- 性质：手写一次性 ETL，不放进 Flyway migration 目录，不参与自动迁移
-- ============================================================
--
-- 旧数据结构说明（依据 lihua-web/src/stores/theme.ts:13-15）：
--   serializeThemeState 会剔除 isSmallWindow/isMiniWindow/isServerLoad/themeMode/isDarkTheme，
--   实际落库字段类似：
--   {"layoutType":"side-navigation","colorPrimary":"rgb(22, 119, 255)",
--    "themeConfig":{"token":{"colorPrimary":"rgb(22, 119, 255)","borderRadius":6}}, ...}
--   因此：
--   1) mode 通常不存在，默认 light；若历史数据仍含 themeMode/isDarkTheme 则优先沿用；
--   2) colorPrimary 取 $.colorPrimary，缺失时取 $.themeConfig.token.colorPrimary；
--   3) 布局/圆角/磨砂/页签等其余外观项在新系统无对应字段，不迁移。
--
-- 执行前：
--   1) 备份新库 sys_setting（至少 user_theme:% 行）与旧库 sys_user；
--   2) 将旧表导入当前库并命名 legacy_sys_user（推荐）：
--        CREATE TABLE legacy_sys_user AS
--          SELECT id, theme, del_flag FROM __OLD_DB__.sys_user;
--      若直接跨库执行，把下方 legacy_sys_user 替换为 __OLD_DB__.sys_user；
--   3) 在事务中执行，确认 SELECT 结果后再 COMMIT。
-- ============================================================

START TRANSACTION;

-- 1) 预检：可迁移行数（主题非空、JSON 合法、未删除）
SELECT COUNT(*) AS migratable_rows
FROM legacy_sys_user
WHERE del_flag = '0'
  AND theme IS NOT NULL
  AND theme <> ''
  AND JSON_VALID(theme);

-- 2) 预览前 20 行将写入的结构
SELECT
  u.id AS user_id,
  CONCAT('user_theme:', u.id) AS setting_key,
  CASE LOWER(COALESCE(
         JSON_UNQUOTE(JSON_EXTRACT(u.theme, '$.themeMode')),
         JSON_UNQUOTE(JSON_EXTRACT(u.theme, '$.mode')),
         CASE WHEN JSON_EXTRACT(u.theme, '$.isDarkTheme') = TRUE THEN 'dark' ELSE 'light' END
       ))
    WHEN 'auto'   THEN 'system'
    WHEN 'dark'   THEN 'dark'
    WHEN 'system' THEN 'system'
    ELSE 'light'
  END AS mode,
  COALESCE(
    JSON_UNQUOTE(JSON_EXTRACT(u.theme, '$.colorPrimary')),
    JSON_UNQUOTE(JSON_EXTRACT(u.theme, '$.themeConfig.token.colorPrimary')),
    '#1677ff'
  ) AS color_primary
FROM legacy_sys_user u
WHERE u.del_flag = '0'
  AND u.theme IS NOT NULL
  AND u.theme <> ''
  AND JSON_VALID(u.theme)
ORDER BY u.id
LIMIT 20;

-- 3) 迁移（幂等：重复执行覆盖同键值，不产生重复行）
INSERT INTO sys_setting
  (setting_key, group_code, value_json, remark, create_time, update_time, del_flag)
SELECT
  CONCAT('user_theme:', u.id) AS setting_key,
  'system' AS group_code,
  JSON_OBJECT(
    'mode',
    CASE LOWER(COALESCE(
           JSON_UNQUOTE(JSON_EXTRACT(u.theme, '$.themeMode')),
           JSON_UNQUOTE(JSON_EXTRACT(u.theme, '$.mode')),
           CASE WHEN JSON_EXTRACT(u.theme, '$.isDarkTheme') = TRUE THEN 'dark' ELSE 'light' END
         ))
      WHEN 'auto'   THEN 'system'
      WHEN 'dark'   THEN 'dark'
      WHEN 'system' THEN 'system'
      ELSE 'light'
    END,
    'colorPrimary',
    COALESCE(
      JSON_UNQUOTE(JSON_EXTRACT(u.theme, '$.colorPrimary')),
      JSON_UNQUOTE(JSON_EXTRACT(u.theme, '$.themeConfig.token.colorPrimary')),
      '#1677ff'
    )
  ) AS value_json,
  'legacy theme migration v1.0.5' AS remark,
  CURRENT_TIMESTAMP(3) AS create_time,
  CURRENT_TIMESTAMP(3) AS update_time,
  0 AS del_flag
FROM legacy_sys_user u
WHERE u.del_flag = '0'
  AND u.theme IS NOT NULL
  AND u.theme <> ''
  AND JSON_VALID(u.theme)
ON DUPLICATE KEY UPDATE
  value_json = VALUES(value_json),
  group_code = 'system',
  remark = VALUES(remark),
  update_time = CURRENT_TIMESTAMP(3),
  del_flag = 0;

-- 4) 校验：迁移总数与抽样
SELECT COUNT(*) AS migrated_total
FROM sys_setting
WHERE setting_key LIKE 'user_theme:%';

SELECT setting_key, JSON_PRETTY(value_json) AS value_json, update_time
FROM sys_setting
WHERE remark = 'legacy theme migration v1.0.5'
ORDER BY setting_key
LIMIT 20;

-- 确认无误后提交；有异常执行 ROLLBACK;
COMMIT;

-- 回滚（迁移后发现问题时）：
-- DELETE FROM sys_setting
-- WHERE remark = 'legacy theme migration v1.0.5';
