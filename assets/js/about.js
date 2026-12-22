(function () {
    'use strict';

    const layout = document.querySelector('.about-layout');
    const sidebar = document.getElementById('sidebar1');
    const handle = document.getElementById('sidebar-handle');
    const mobileToggle = document.getElementById('about-nav-toggle');
    const overlay = document.getElementById('about-sidebar-overlay');
    const sheetGrabber = document.getElementById('about-sheet-grabber');
    const sheetClose = document.getElementById('about-sheet-close');

    if (!sidebar) {
        return;
    }

    const mq = window.matchMedia('(max-width: 991px)');
    const isMobile = () => mq.matches;

    /* ── 桌面端：折叠 / 展开把手 ── */
    function setCollapsed(collapsed) {
        sidebar.classList.toggle('collapsed', collapsed);
        if (layout) layout.classList.toggle('is-sidebar-collapsed', collapsed);
        if (handle) {
            handle.setAttribute('aria-expanded', String(!collapsed));
            handle.setAttribute('aria-label', collapsed ? '展开文章目录' : '折叠文章目录');
            handle.title = collapsed ? '展开文章目录' : '折叠文章目录';
        }
    }

    if (handle) {
        handle.addEventListener('click', function () {
            setCollapsed(!sidebar.classList.contains('collapsed'));
        });
    }

    /* ── 移动端：底部抽屉 ── */
    let focusTimer = null;

    function openSheet() {
        sidebar.classList.add('is-mobile-open');
        sidebar.removeAttribute('inert');
        sidebar.setAttribute('aria-hidden', 'false');
        if (overlay) {
            overlay.classList.add('is-open');
            overlay.setAttribute('aria-hidden', 'false');
        }
        if (mobileToggle) mobileToggle.setAttribute('aria-expanded', 'true');
        document.body.classList.add('about-sheet-open');
        clearTimeout(focusTimer);
        focusTimer = setTimeout(function () {
            if (sheetClose && sidebar.classList.contains('is-mobile-open')) {
                sheetClose.focus({ preventScroll: true });
            }
        }, 60);
    }

    function closeSheet(restoreFocus) {
        clearTimeout(focusTimer);
        if (restoreFocus && mobileToggle) mobileToggle.focus({ preventScroll: true });
        sidebar.classList.remove('is-mobile-open');
        sidebar.setAttribute('inert', '');
        sidebar.setAttribute('aria-hidden', 'true');
        if (overlay) {
            overlay.classList.remove('is-open');
            overlay.setAttribute('aria-hidden', 'true');
        }
        if (mobileToggle) mobileToggle.setAttribute('aria-expanded', 'false');
        document.body.classList.remove('about-sheet-open');
    }

    if (mobileToggle) {
        mobileToggle.addEventListener('click', function () {
            if (sidebar.classList.contains('is-mobile-open')) {
                closeSheet(true);
            } else {
                openSheet();
            }
        });
    }

    if (overlay) overlay.addEventListener('click', function () { closeSheet(true); });
    if (sheetGrabber) sheetGrabber.addEventListener('click', function () { closeSheet(true); });
    if (sheetClose) sheetClose.addEventListener('click', function () { closeSheet(true); });

    document.addEventListener('keydown', function (e) {
        if (e.key === 'Escape' && sidebar.classList.contains('is-mobile-open')) {
            closeSheet(true);
        }
    });

    /* 切换断点时同步状态，避免桌面折叠态影响移动抽屉 */
    function syncMode() {
        if (isMobile()) {
            setCollapsed(false);
            if (!sidebar.classList.contains('is-mobile-open')) {
                sidebar.setAttribute('inert', '');
                sidebar.setAttribute('aria-hidden', 'true');
            }
        } else {
            if (sidebar.classList.contains('is-mobile-open')) {
                closeSheet(false);
            }
            sidebar.removeAttribute('inert');
            sidebar.removeAttribute('aria-hidden');
        }
    }

    if (mq.addEventListener) {
        mq.addEventListener('change', syncMode);
    } else if (mq.addListener) {
        mq.addListener(syncMode);
    }

    syncMode();
})();
