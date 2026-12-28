-- ============================================================
-- V4__menu_sort_v1_1.sql
-- v1.1 菜单排序修正：我的待办 / 共享文件 / 成员 需要排在工作台之后、系统管理之前
-- 仅调整种子菜单的 sort（数据修正），不改表结构、不改其他字段；语句可重复执行
-- 说明：工作台是前端固定路由，不占 sys_menu 行，因此只需把三个页面排到系统管理之前
-- ============================================================

UPDATE `sys_menu` SET `sort` = 1 WHERE `id` = 3000 AND `sort` <> 1;
UPDATE `sys_menu` SET `sort` = 2 WHERE `id` = 3100 AND `sort` <> 2;
UPDATE `sys_menu` SET `sort` = 3 WHERE `id` = 3200 AND `sort` <> 3;
UPDATE `sys_menu` SET `sort` = 10 WHERE `id` = 1000 AND `sort` <> 10;
UPDATE `sys_menu` SET `sort` = 20 WHERE `id` = 2000 AND `sort` <> 20;
