/* ==========================================================================
   Lihua Admin 原型 · 交互脚本（纯前端演示，无真实请求）
   功能：图标注入、主题切换、侧边栏折叠、页签关闭、复选/开关联动、
        抽屉开合、树展开、权限树父子联动、页面标注面板
   ========================================================================== */
(function () {
    'use strict';

    /* ---------------- 图标库（Feather 风格，stroke 24×24） ---------------- */
    var ICONS = {
        dashboard: '<rect x="3" y="3" width="7.5" height="7.5" rx="1.5"/><rect x="13.5" y="3" width="7.5" height="7.5" rx="1.5"/><rect x="3" y="13.5" width="7.5" height="7.5" rx="1.5"/><rect x="13.5" y="13.5" width="7.5" height="7.5" rx="1.5"/>',
        user: '<circle cx="12" cy="8" r="3.4"/><path d="M4.8 20c0-3.3 3.2-5.6 7.2-5.6S19.2 16.7 19.2 20"/>',
        users: '<circle cx="9" cy="8" r="3.2"/><path d="M2.6 20c0-3.1 2.9-5.2 6.4-5.2s6.4 2.1 6.4 5.2"/><path d="M16.8 5.2a3.2 3.2 0 0 1 0 5.8"/><path d="M18.4 15.4c2.2.7 3.6 2.3 3.6 4.6"/>',
        menu: '<line x1="4" y1="6.5" x2="20" y2="6.5"/><line x1="4" y1="12" x2="20" y2="12"/><line x1="4" y1="17.5" x2="13" y2="17.5"/>',
        dept: '<rect x="3.5" y="3" width="7" height="5.5" rx="1.2"/><rect x="13.5" y="3" width="7" height="5.5" rx="1.2"/><rect x="8.5" y="15.5" width="7" height="5.5" rx="1.2"/><path d="M7 8.5v3.2h10V8.5"/><path d="M12 11.7v3.8"/>',
        post: '<rect x="2.5" y="5" width="19" height="14" rx="2"/><circle cx="8" cy="11" r="2"/><path d="M5.2 16.2c.6-1.7 1.6-2.4 2.8-2.4s2.2.7 2.8 2.4"/><line x1="13.5" y1="10" x2="18.5" y2="10"/><line x1="13.5" y1="13.8" x2="18.5" y2="13.8"/>',
        dict: '<path d="M4 5.6A2.6 2.6 0 0 1 6.6 3H20v15H6.6A2.6 2.6 0 0 0 4 20.6"/><line x1="4" y1="5.6" x2="4" y2="20.6"/><line x1="8" y1="7" x2="16" y2="7"/>',
        clip: '<path d="M20.6 11.6l-8.4 8.4a5.3 5.3 0 0 1-7.5-7.5l8.8-8.8a3.5 3.5 0 1 1 5 5l-8.8 8.8a1.75 1.75 0 0 1-2.5-2.5l7.8-7.8"/>',
        bell: '<path d="M18 8.4a6 6 0 1 0-12 0c0 5.6-2.2 7.1-2.2 7.1h16.4S18 14 18 8.4"/><path d="M10.2 19.2a2.1 2.1 0 0 0 3.6 0"/>',
        file: '<path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z"/><polyline points="14 3 14 8 19 8"/><line x1="9" y1="13" x2="15" y2="13"/><line x1="9" y1="16.8" x2="13" y2="16.8"/>',
        monitor: '<polyline points="2.5 12 6 12 8.6 5.8 13 18.2 15.4 12 21.5 12"/>',
        server: '<rect x="3" y="3.6" width="18" height="7" rx="1.8"/><rect x="3" y="13.4" width="18" height="7" rx="1.8"/><line x1="7" y1="7.1" x2="7.1" y2="7.1"/><line x1="7" y1="16.9" x2="7.1" y2="16.9"/>',
        database: '<ellipse cx="12" cy="5.6" rx="7.5" ry="2.8"/><path d="M4.5 5.6v6c0 1.6 3.4 2.8 7.5 2.8s7.5-1.2 7.5-2.8v-6"/><path d="M4.5 11.6v6c0 1.6 3.4 2.8 7.5 2.8s7.5-1.2 7.5-2.8v-6"/>',
        clock: '<circle cx="12" cy="12" r="8.6"/><polyline points="12 7.2 12 12 15.6 14"/>',
        settings: '<circle cx="12" cy="12" r="3"/><path d="M19.4 14.9a1.7 1.7 0 0 0 .34 1.87l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.7 1.7 0 0 0-1.87-.34 1.7 1.7 0 0 0-1.03 1.56V21a2 2 0 1 1-4 0v-.11a1.7 1.7 0 0 0-1.11-1.56 1.7 1.7 0 0 0-1.87.34l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06a1.7 1.7 0 0 0 .34-1.87 1.7 1.7 0 0 0-1.56-1.03H3a2 2 0 1 1 0-4h.11A1.7 1.7 0 0 0 4.67 8.8a1.7 1.7 0 0 0-.34-1.87l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06a1.7 1.7 0 0 0 1.87.34H9a1.7 1.7 0 0 0 1-1.56V3a2 2 0 1 1 4 0v.11a1.7 1.7 0 0 0 1.03 1.56 1.7 1.7 0 0 0 1.87-.34l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06a1.7 1.7 0 0 0-.34 1.87V9a1.7 1.7 0 0 0 1.56 1H21a2 2 0 1 1 0 4h-.11a1.7 1.7 0 0 0-1.49 1.03z"/>',
        search: '<circle cx="11" cy="11" r="7"/><line x1="20" y1="20" x2="16.2" y2="16.2"/>',
        refresh: '<path d="M20.4 12a8.4 8.4 0 1 1-2.6-6.1"/><polyline points="20.6 4 20.6 9 15.6 9"/>',
        columns: '<line x1="4" y1="7" x2="11" y2="7"/><circle cx="14" cy="7" r="2.2"/><line x1="16.2" y1="7" x2="20" y2="7"/><line x1="4" y1="17" x2="7.8" y2="17"/><circle cx="10" cy="17" r="2.2"/><line x1="12.2" y1="17" x2="20" y2="17"/>',
        download: '<path d="M12 3.5v11"/><polyline points="7.6 10.4 12 14.8 16.4 10.4"/><path d="M4 19.5h16"/>',
        upload: '<path d="M12 20V9"/><polyline points="7.6 13 12 8.6 16.4 13"/><path d="M4 4.5h16"/>',
        plus: '<line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/>',
        trash: '<polyline points="4 6.5 20 6.5"/><path d="M9 6.5V4h6v2.5"/><path d="M6 6.5l1 13h10l1-13"/><line x1="10" y1="10.5" x2="10" y2="16"/><line x1="14" y1="10.5" x2="14" y2="16"/>',
        edit: '<path d="M4 20l4.2-1L20 7.2 16.8 4 5 15.8z"/><line x1="13.8" y1="7" x2="17" y2="10.2"/>',
        close: '<line x1="6" y1="6" x2="18" y2="18"/><line x1="18" y1="6" x2="6" y2="18"/>',
        right: '<polyline points="9 5 16 12 9 19"/>',
        down: '<polyline points="5 9 12 16 19 9"/>',
        left: '<polyline points="15 5 8 12 15 19"/>',
        check: '<polyline points="4.5 12.5 9.5 17.5 20 6.5"/>',
        fullscreen: '<path d="M4 9V4h5"/><path d="M20 9V4h-5"/><path d="M4 15v5h5"/><path d="M20 15v5h-5"/>',
        moon: '<path d="M20.5 14.6A8.6 8.6 0 1 1 9.4 3.5a6.7 6.7 0 0 0 11.1 11.1z"/>',
        sun: '<circle cx="12" cy="12" r="4"/><line x1="12" y1="2.5" x2="12" y2="4.5"/><line x1="12" y1="19.5" x2="12" y2="21.5"/><line x1="2.5" y1="12" x2="4.5" y2="12"/><line x1="19.5" y1="12" x2="21.5" y2="12"/><line x1="5" y1="5" x2="6.4" y2="6.4"/><line x1="17.6" y1="17.6" x2="19" y2="19"/><line x1="5" y1="19" x2="6.4" y2="17.6"/><line x1="17.6" y1="6.4" x2="19" y2="5"/>',
        more: '<circle cx="5.5" cy="12" r="1.3" fill="currentColor" stroke="none"/><circle cx="12" cy="12" r="1.3" fill="currentColor" stroke="none"/><circle cx="18.5" cy="12" r="1.3" fill="currentColor" stroke="none"/>',
        lock: '<rect x="4" y="10" width="16" height="11" rx="2"/><path d="M8 10V7a4 4 0 1 1 8 0v3"/><line x1="12" y1="14.8" x2="12" y2="16.8"/>',
        logout: '<path d="M15 4h3.5a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H15"/><polyline points="10 8 14 12 10 16"/><line x1="14" y1="12" x2="3.5" y2="12"/>',
        sync: '<path d="M6.8 18.5A4.2 4.2 0 0 1 6 10.2a5.6 5.6 0 0 1 10.8 1.2 3.6 3.6 0 0 1 .4 7.1"/><polyline points="9.6 15.4 12 12.8 14.4 15.4"/>',
        filter: '<path d="M3.5 5h17l-6.8 8v5.6L9.3 20.5V13z"/>',
        eye: '<path d="M2.2 12S6 6.2 12 6.2 21.8 12 21.8 12 18 17.8 12 17.8 2.2 12 2.2 12z"/><circle cx="12" cy="12" r="2.6"/>',
        key: '<circle cx="8" cy="15.4" r="4.2"/><path d="M11.2 12.4L20 3.6"/><path d="M16.4 4l3.6 3.6"/><path d="M14.4 6l3.6 3.6"/>',
        star: '<polygon points="12 3.6 14.7 9 20.7 9.9 16.4 14.1 17.4 20 12 17.1 6.6 20 7.6 14.1 3.3 9.9 9.3 9"/>',
        info: '<circle cx="12" cy="12" r="9"/><line x1="12" y1="11" x2="12" y2="16.6"/><circle cx="12" cy="7.9" r=".9" fill="currentColor" stroke="none"/>',
        alert: '<path d="M12 3.2l9.3 16.6H2.7z"/><line x1="12" y1="9" x2="12" y2="14.2"/><circle cx="12" cy="17" r=".8" fill="currentColor" stroke="none"/>',
        panel: '<rect x="3" y="4" width="18" height="16" rx="2"/><line x1="9.2" y1="4" x2="9.2" y2="20"/>',
        external: '<path d="M14 4h6v6"/><polyline points="20 4 11 13"/><path d="M18 14.5V19a1.5 1.5 0 0 1-1.5 1.5H5A1.5 1.5 0 0 1 3.5 19V7.5A1.5 1.5 0 0 1 5 6h4.5"/>',
        calendar: '<rect x="3" y="5" width="18" height="16" rx="2"/><line x1="8" y1="3" x2="8" y2="7"/><line x1="16" y1="3" x2="16" y2="7"/><line x1="3" y1="10" x2="21" y2="10"/>',
        save: '<path d="M19 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11l5 5v11a2 2 0 0 1-2 2z"/><polyline points="7 21 7 13.5 17 13.5 17 21"/><polyline points="7 3 7 8 15 8"/>',
        send: '<path d="M21 3L10.6 13.4"/><path d="M21 3l-6.4 18-4-8-8-4z"/>',
        tag: '<path d="M20.6 13.4l-7.1 7.1a1.7 1.7 0 0 1-2.4 0L3.4 12.8V3.4h9.4l7.8 7.6a1.7 1.7 0 0 1 0 2.4z"/><circle cx="7.6" cy="7.6" r="1"/>',
        inbox: '<polyline points="4 13 7.2 5 16.8 5 20 13"/><path d="M4 13h4l1.2 3h5.6L16 13h4v6.5a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 19.5z"/>',
        shield: '<path d="M12 3l8 3v6c0 5-3.4 8.3-8 9.6-4.6-1.3-8-4.6-8-9.6V6z"/><polyline points="8.8 12 11.2 14.4 15.4 10"/>',
        userplus: '<circle cx="9.5" cy="8" r="3.2"/><path d="M3.4 20c0-3.1 2.7-5.2 6.1-5.2s6.1 2.1 6.1 5.2"/><line x1="18.6" y1="8.4" x2="18.6" y2="14.4"/><line x1="15.6" y1="11.4" x2="21.6" y2="11.4"/>',
        history: '<circle cx="12" cy="12" r="8.6"/><polyline points="12 7.2 12 12 15.6 14"/><path d="M3.6 10.5h3.2"/>',
        gauge: '<path d="M3.6 17.4a8.6 8.6 0 1 1 16.8 0"/><line x1="12" y1="12.6" x2="15.6" y2="9"/><circle cx="12" cy="12.6" r="1.2" fill="currentColor" stroke="none"/>',
        book: '<path d="M4 5.6A2.6 2.6 0 0 1 6.6 3H20v15H6.6A2.6 2.6 0 0 0 4 20.6"/>',
        sparkle: '<path d="M12 3.5l1.8 5.2 5.2 1.8-5.2 1.8L12 17.5l-1.8-5.2L5 10.5l5.2-1.8z"/>'
    };

    function hydrateIcons(root) {
        (root || document).querySelectorAll('[data-icon]').forEach(function (el) {
            var name = el.getAttribute('data-icon');
            var path = ICONS[name];
            if (!path) return;
            el.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true">' + path + '</svg>';
        });
    }

    /* ---------------- 主题 ---------------- */
    var THEME_KEY = 'lihua-proto-theme';

    function applyTheme(theme) {
        document.documentElement.setAttribute('data-theme', theme);
        document.querySelectorAll('[data-theme-toggle]').forEach(function (btn) {
            var ico = btn.querySelector('[data-icon]');
            if (ico) { ico.setAttribute('data-icon', theme === 'dark' ? 'sun' : 'moon'); }
            btn.setAttribute('title', theme === 'dark' ? '切换到亮色' : '切换到暗色');
            if (ico) hydrateIcons(btn);
        });
    }

    function initTheme() {
        var saved = localStorage.getItem(THEME_KEY);
        var theme = saved || (window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light');
        applyTheme(theme);
        document.querySelectorAll('[data-theme-toggle]').forEach(function (btn) {
            btn.addEventListener('click', function () {
                var next = document.documentElement.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
                localStorage.setItem(THEME_KEY, next);
                applyTheme(next);
            });
        });
    }

    /* ---------------- 侧边栏折叠 ---------------- */
    function initCollapse() {
        var app = document.querySelector('.app');
        if (!app) return;
        var collapsed = localStorage.getItem('lihua-proto-collapsed') === '1';
        if (collapsed) app.classList.add('collapsed');
        document.querySelectorAll('[data-collapse]').forEach(function (btn) {
            btn.addEventListener('click', function () {
                app.classList.toggle('collapsed');
                localStorage.setItem('lihua-proto-collapsed', app.classList.contains('collapsed') ? '1' : '0');
            });
        });
    }

    /* ---------------- 查询区折叠 ---------------- */
    function initSearchCollapse() {
        document.querySelectorAll('[data-search-toggle]').forEach(function (btn) {
            var form = document.querySelector(btn.getAttribute('data-search-toggle'));
            if (!form) return;
            form.classList.add('collapsed');
            btn.addEventListener('click', function () {
                form.classList.toggle('collapsed');
                var open = !form.classList.contains('collapsed');
                btn.innerHTML = open ? '收起筛选 ' : '展开筛选 ';
                var svg = document.createElement('span');
                svg.setAttribute('data-icon', open ? 'down' : 'right');
                svg.style.cssText = 'display:inline-flex;vertical-align:-2px';
                btn.appendChild(svg);
                hydrateIcons(btn);
            });
            // 初始化按钮文案
            btn.innerHTML = '展开筛选 ';
            var span = document.createElement('span');
            span.setAttribute('data-icon', 'right');
            span.style.cssText = 'display:inline-flex;vertical-align:-2px';
            btn.appendChild(span);
            hydrateIcons(btn);
        });
    }

    /* ---------------- 复选、开关、单选 ---------------- */
    function initControls() {
        document.addEventListener('click', function (e) {
            var cb = e.target.closest('.cb');
            if (cb && !cb.classList.contains('disabled')) {
                cb.classList.toggle('checked');
                cb.classList.remove('indeterminate');
                var row = cb.closest('tr');
                if (row) row.classList.toggle('selected', cb.classList.contains('checked'));
                syncSelectAll(cb);
            }
            var sw = e.target.closest('.switch');
            if (sw && !sw.classList.contains('disabled')) {
                sw.classList.toggle('on');
                var hint = sw.parentElement && sw.parentElement.querySelector('.switch-label');
                if (hint) hint.textContent = sw.classList.contains('on') ? '正常' : '停用';
            }
            var rd = e.target.closest('.radio');
            if (rd && rd.dataset.group) {
                document.querySelectorAll('.radio[data-group="' + rd.dataset.group + '"]').forEach(function (r) { r.classList.remove('on'); });
                rd.classList.add('on');
            }
        });

        function syncSelectAll(cb) {
            var table = cb.closest('table');
            if (!table) return;
            var all = table.querySelector('.cb.select-all');
            if (!all) return;
            var boxes = Array.prototype.slice.call(table.querySelectorAll('tbody .cb'));
            var checked = boxes.filter(function (b) { return b.classList.contains('checked'); }).length;
            all.classList.toggle('checked', checked === boxes.length && boxes.length > 0);
            all.classList.toggle('indeterminate', checked > 0 && checked < boxes.length);
            var tip = document.querySelector('[data-selected-tip]');
            if (tip) {
                tip.innerHTML = checked > 0 ? '已选择 <b>' + checked + '</b> 项' : '';
            }
        }

        document.querySelectorAll('.cb.select-all').forEach(function (all) {
            all.addEventListener('click', function (e) {
                e.stopPropagation();
                var table = all.closest('table');
                if (!table) return;
                var on = !all.classList.contains('checked');
                all.classList.toggle('checked', on);
                all.classList.remove('indeterminate');
                table.querySelectorAll('tbody .cb').forEach(function (b) {
                    b.classList.toggle('checked', on);
                    var tr = b.closest('tr');
                    if (tr) tr.classList.toggle('selected', on);
                });
                var tip = document.querySelector('[data-selected-tip]');
                if (tip) {
                    var n = table.querySelectorAll('tbody .cb').length;
                    tip.innerHTML = on ? '已选择 <b>' + n + '</b> 项' : '';
                }
            });
        });
    }

    /* ---------------- 页签关闭 ---------------- */
    function initTabs() {
        document.addEventListener('click', function (e) {
            var x = e.target.closest('.tab .x');
            if (!x) return;
            e.preventDefault();
            var tab = x.closest('.tab');
            if (tab && !tab.classList.contains('pinned')) tab.remove();
        });
    }

    /* ---------------- 抽屉 / 遮罩 ---------------- */
    function initOverlays() {
        document.querySelectorAll('[data-open]').forEach(function (btn) {
            btn.addEventListener('click', function (e) {
                e.preventDefault();
                openOverlay(btn.getAttribute('data-open'));
            });
        });
        document.querySelectorAll('[data-close]').forEach(function (btn) {
            btn.addEventListener('click', function (e) {
                e.preventDefault();
                closeOverlay(btn.getAttribute('data-close'));
            });
        });
        var mask = document.querySelector('.mask');
        if (mask) {
            mask.addEventListener('click', function () {
                document.querySelectorAll('.drawer.show, .modal.show').forEach(function (d) { d.classList.remove('show'); });
                mask.classList.remove('show');
            });
        }
    }

    window.openOverlay = function (id) {
        var el = document.getElementById(id);
        if (!el) return;
        var mask = document.querySelector('.mask');
        if (mask) mask.classList.add('show');
        el.classList.add('show');
    };

    window.closeOverlay = function (id) {
        var el = document.getElementById(id);
        if (el) el.classList.remove('show');
        var mask = document.querySelector('.mask');
        if (mask) mask.classList.remove('show');
    };

    /* ---------------- 树：展开 / 单选 / 权限联动 ---------------- */
    function initTrees() {
        document.addEventListener('click', function (e) {
            var caret = e.target.closest('.tree-node .caret');
            if (caret) {
                e.stopPropagation();
                caret.classList.toggle('open');
                var node = caret.closest('.tree-node');
                var children = node.nextElementSibling;
                if (children && children.classList.contains('tree-children')) children.classList.toggle('hidden');
                return;
            }
            var node = e.target.closest('.tree-node');
            if (node && !e.target.closest('.cb')) {
                var tree = node.closest('.tree');
                if (tree && tree.dataset.select === 'single') {
                    tree.querySelectorAll('.tree-node.active').forEach(function (n) { n.classList.remove('active'); });
                    node.classList.add('active');
                }
            }
            // 权限树：勾选父节点联动子节点
            var pc = e.target.closest('.tree .cb');
            if (pc && pc.closest('.tree').dataset.check === 'cascade') {
                var li = pc.closest('.tree-node');
                var box = li.nextElementSibling;
                if (box && box.classList.contains('tree-children')) {
                    box.querySelectorAll('.cb').forEach(function (c) {
                        c.classList.toggle('checked', pc.classList.contains('checked'));
                        c.classList.remove('indeterminate');
                    });
                }
                updatePermCount(pc.closest('.tree'));
            }
        });
    }

    function updatePermCount(tree) {
        var counter = document.querySelector('[data-perm-count]');
        if (!counter) return;
        counter.textContent = tree.querySelectorAll('.cb.checked').length;
    }

    /* ---------------- 提示 toast（未覆盖页面的占位交互） ---------------- */
    function initPlaceholderLinks() {
        document.addEventListener('click', function (e) {
            var link = e.target.closest('[data-demo-only]');
            if (!link) return;
            e.preventDefault();
            toast('该页面不在本次原型范围内，完整清单见《信息架构与页面清单》');
        });
    }

    function toast(msg) {
        var el = document.createElement('div');
        el.textContent = msg;
        el.style.cssText = 'position:fixed;left:50%;top:24px;transform:translateX(-50%);z-index:2000;' +
            'padding:9px 16px;border-radius:6px;background:#001529;color:#fff;font-size:13px;' +
            'box-shadow:0 6px 16px rgba(0,0,0,.2);opacity:0;transition:opacity .2s';
        document.body.appendChild(el);
        requestAnimationFrame(function () { el.style.opacity = '1'; });
        setTimeout(function () {
            el.style.opacity = '0';
            setTimeout(function () { el.remove(); }, 240);
        }, 2200);
    }
    window.protoToast = toast;

    /* ---------------- 页面标注面板 ---------------- */
    function initAnnotation() {
        var dataEl = document.getElementById('anno-data');
        if (!dataEl) return;
        var data;
        try { data = JSON.parse(dataEl.textContent); } catch (err) { return; }

        var html = '<button class="anno-close icon-btn" data-anno-close title="关闭标注"><i data-icon="close"></i></button>' +
            '<h2>' + data.title + '</h2>' +
            '<div class="meta">' + (data.tags || []).map(function (t) { return '<span class="pill">' + t + '</span>'; }).join('') + '</div>';

        (data.sections || []).forEach(function (sec) {
            html += '<div class="sec"><h4>' + sec.h + '</h4>';
            if (sec.items) {
                html += '<ul>' + sec.items.map(function (i) { return '<li>' + i + '</li>'; }).join('') + '</ul>';
            }
            if (sec.api) {
                html += '<div class="api">' + sec.api.map(function (a) {
                    return '<div><b>' + a[0] + '</b> ' + a[1] + (a[2] ? '<br><span class="muted small">' + a[2] + '</span>' : '') + '</div>';
                }).join('') + '</div>';
            }
            html += '</div>';
        });

        var panel = document.createElement('aside');
        panel.className = 'anno-panel';
        panel.id = 'anno-panel';
        panel.innerHTML = html;
        document.body.appendChild(panel);

        var fab = document.createElement('button');
        fab.className = 'anno-fab';
        fab.innerHTML = '<i data-icon="info"></i>查看标注';
        document.body.appendChild(fab);

        var mask = document.createElement('div');
        mask.className = 'mask';
        mask.style.cssText = 'z-index:1000;background:rgba(0,0,0,.2)';
        document.body.appendChild(mask);

        function close() { panel.classList.remove('show'); mask.classList.remove('show'); fab.style.display = 'inline-flex'; }
        function open() { panel.classList.add('show'); mask.classList.add('show'); fab.style.display = 'none'; }

        fab.addEventListener('click', open);
        mask.addEventListener('click', close);
        panel.querySelector('[data-anno-close]').addEventListener('click', close);
        document.addEventListener('keydown', function (e) { if (e.key === 'Escape') close(); });

        hydrateIcons(panel);
        hydrateIcons(fab);
    }

    /* ---------------- 启动 ---------------- */
    function boot() {
        hydrateIcons(document);
        initTheme();
        initCollapse();
        initSearchCollapse();
        initControls();
        initTabs();
        initOverlays();
        initTrees();
        initPlaceholderLinks();
        initAnnotation();
    }

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', boot);
    } else {
        boot();
    }
})();
