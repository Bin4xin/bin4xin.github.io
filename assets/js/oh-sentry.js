
    
    $(document).ready(function(){
        $("#hidden-2-click-互联网的记忆").click(function(){
            $("diva-互联网的记忆").hide();
        });
    });

    
    $(document).ready(function(){
        $("#hidden-2-click-Feed-xml").click(function(){
            $("diva-Feed-xml").hide();
        });
    });

    
    $(document).ready(function(){
        $("#hidden-2-click-Github-Action").click(function(){
            $("diva-Github-Action").hide();
        });
    });

    
    $(document).ready(function(){
        $("#hidden-2-click-Sentinel-Design").click(function(){
            $("diva-Sentinel-Design").hide();
        });
    });


 function keyThing(obj) {
    var index = -1;
    var input = document.getElementById('search-input');
    var dd = document.getElementById('s-dropdown');
    if (!dd || !input) return;

    var rc = document.getElementById('results-container');

    /* ── 下拉开合 ──
       统一走这个函数，顺带同步 input 的 aria-expanded，
       否则读屏器不知道下拉是开还是关。 */
    function setOpen(on) {
        dd.classList.toggle('open', on);
        input.setAttribute('aria-expanded', on ? 'true' : 'false');
    }

    function getItems() {
        return rc ? rc.querySelectorAll('.s-result-item') : [];
    }

    function clear() {
        var items = getItems();
        for (var i = 0; i < items.length; i++)
            items[i].classList.remove('s-result-active');
    }

    function setActive(i) {
        var items = getItems();
        if (items.length === 0) return;
        clear();
        index = i;
        items[index].classList.add('s-result-active');
        items[index].scrollIntoView({ block: 'nearest' });
    }

    /* ── 点击结果 ── */
    $(dd).on('click', '.s-result-item', function() {
        var items = getItems();
        clear();
        index = Array.prototype.indexOf.call(items, this);
        this.classList.add('s-result-active');
    });

    /* ── 聚焦 / 点击展开 ──
       ESC 收起后输入框还留着焦点，只靠 focus 事件就再也打不开了 */
    $(input).on('focus click', function() {
        if (rc && rc.children.length > 0)
            setOpen(true);
    });

    /* ── 外部点击收起 ── */
    $(document).on('click', function(e) {
        if (!dd.contains(e.target) && e.target !== input &&
            !e.target.closest('.s-go') && !e.target.closest('.sp-hot-card') &&
            !e.target.closest('.sp-lang-btn')) {
            setOpen(false);
            index = -1;
            clear();
        }
    });

    /* ── 清除按钮 ── */
    $(dd).closest('.search-scope').find('.s-clear').on('click', function() {
        input.value = '';
        setOpen(false);
        index = -1;
        clear();
        input.focus();
    });

    /* ── 搜索按钮：有结果就打开第一条，没有就重新搜一次 ── */
    $(dd).closest('.search-scope').find('.s-go').on('click', function() {
        input.focus();
        var items = getItems();
        if (items.length > 0) {
            var link = items[0].querySelector('.s-result-link');
            if (link && link.href) window.location.href = link.href;
        } else if (input.value) {
            input.dispatchEvent(new Event('input', { bubbles: true }));
        }
    });

    /* ── 键盘 ── */
    $(document).on('keydown', function(e) {
        var items = getItems();
        var len = items.length;

        /* [/] 或 ⌘K / Ctrl+K 聚焦搜索框（不在搜索框内时） */
        var isSlash = e.keyCode === 191 && document.activeElement !== input;
        var isCmdK = e.keyCode === 75 && (e.metaKey || e.ctrlKey);
        if (isSlash || isCmdK) {
            e.preventDefault();
            input.focus();
            return;
        }

        /* 以下仅在搜索框聚焦时响应 */
        if (document.activeElement !== input) return;

        /* ↓ */
        if (e.keyCode === 40) {
            e.preventDefault();
            if (len === 0) return;
            if (!dd.classList.contains('open')) setOpen(true);
            setActive(index + 1 >= len ? 0 : index + 1);
            return;
        }

        /* ↑ */
        if (e.keyCode === 38) {
            e.preventDefault();
            if (len === 0) return;
            setActive(index - 1 < 0 ? len - 1 : index - 1);
            return;
        }

        /* Enter：优先打开选中项，没有选中项就打开第一条（和蓝色搜索按钮一致） */
        if (e.keyCode === 13) {
            e.preventDefault();
            var target = (index >= 0 && index < len) ? items[index]
                       : (len > 0 ? items[0] : null);
            if (target) {
                var link = target.querySelector('.s-result-link');
                if (link && link.href) window.location.href = link.href;
            }
            return;
        }

        /* ESC */
        if (e.keyCode === 27) {
            setOpen(false);
            index = -1;
            clear();
            return;
        }
    });

    /* ── 输入重置 ── */
    $(input).on('input', function() {
        index = -1;
        clear();
    });

    /* ── 结果变化 ── */
    if (rc) {
        new MutationObserver(function() {
            index = -1;
            clear();
            if (rc.children.length > 0 && input === document.activeElement)
                setOpen(true);
            else if (rc.children.length === 0)
                setOpen(false);
        }).observe(rc, { childList: true });
    }
}

/* ── 初始化 ── */
var prefersDarkMode = window.matchMedia('(prefers-color-scheme: dark)').matches;
keyThing({
    cssKey: 'backgroundColor',
    cssValue: prefersDarkMode ? '#161b22' : '#f6f8fa'
});