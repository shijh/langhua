<#ftl encoding="UTF-8">
<#setting url_escaping_charset="UTF-8">
<#import "pager.ftl" as pg>
<#--
  Purchase receipts: one purchase (a Taobao order, a supplier invoice) with the lots it brought in
  and the freight paid for it. The freight stays a period cost, so the part price is the price
  really paid for the part.
  Data: receiptList.receipts and its totals, receiptDetail.receipt / lines / freeLots and the
        refunded / closed shop orders of refundedList
-->
<#assign rl = (receiptList)!{}>
<#assign receipts = (rl.receipts)![]>
<#assign linesByReceipt = (rl.linesByReceipt)!{}>
<#assign rd = (receiptDetail)!{}>
<#assign receipt = (rd.receipt)!{}>
<#assign lines = (rd.lines)![]>
<#assign freeLots = (rd.freeLots)![]>
<#assign refundedOrders = (refundedList.refundedOrders)![]>
<#assign errList = (errorMessageList)![]>

<h1>采购到货单</h1>

<#if (parameters.updatedCount)??>
    <p class="ok">本次导入更新了 ${parameters.updatedCount} 行原有明细（数量与金额按这次的数字）。</p>
</#if>

<#if errList?has_content>
    <p class="error"><#list errList as msg>${msg}<#if msg_has_next><br/></#if></#list></p>
</#if>

<p id="listHint" class="hint">展开某张单就能直接改数量与单价，点「保存」立刻生效，页面不刷新；
    要作废整张单就点单号进详情（右上有个「作废这张到货单」，单据留痕、批次与库存不动）。</p>
<div id="receiptListBlock">
<h2>采购支出（本页列出的单据）</h2>
<table id="receiptSummary" data-allocation="MFG_ALLOC_NONE">
    <tr><th>货款合计</th><th>运费（期间费用）</th><th>优惠（红包 / 满减）</th><th>采购支出合计</th><th>运费占货款</th></tr>
    <tr>
        <td class="num">${((rl.goodsTotal)!0)?string("0.00")}</td>
        <td class="num">${((rl.freightTotal)!0)?string("0.00")}</td>
        <td class="num">${((rl.discountTotal)!0)?string("0.00")}</td>
        <td class="num"><b>${((rl.spendTotal)!0)?string("0.00")}</b></td>
        <td class="num"><#if ((rl.freightTotal)!0) gt 0>${((rl.freightShare)!0)?string("0.0")}%<#else><span class="hint">—</span></#if></td>
    </tr>
</table>
<p class="hint">运费记在<strong>整张单</strong>上，按期间费用处理，<strong>不摊进料价</strong>：一个淘宝单里混着买电阻和芯片时，
按数量平均会把小件单价抬得很高、大件几乎不承担运费；按金额平均又会让贵料的成本跟着运费走。
要看“含运成本”就用上面的比例（运费占货款 ${((rl.freightShare)!0)?string("0.0")}%）整体估算，料价本身仍用实付单价。</p>

<h2>到货单（${(rl.totalCount)!0} 张）</h2>
<#assign showVoid = ((parameters.includeVoid)!'') == 'Y'>
<form method="get" action="/mfg/control/receipts">
    搜索 <input type="text" name="search" size="24" value="${(rl.search)!''}" placeholder="单号 / 供应商 / 店铺订单号"/>
    <input type="submit" value="查询"/>
    <input type="hidden" name="includeVoid" value="<#if showVoid>Y<#else>N</#if>"/>
</form>
<p class="hint">作废的单不算钱也不占批次，默认不列出来：
    <#if showVoid><a href="/mfg/control/receipts?search=${((rl.search)!'')?url}">只看有效的</a>（现在</#if><#if !showVoid><a href="/mfg/control/receipts?search=${((rl.search)!'')?url}&amp;includeVoid=Y">连已作废的一起看</a></#if><#if showVoid>已把作废的也列出来）</#if>。
</p>
<#if receipts?has_content>
    <table id="receiptTable">
        <tr><th>单号</th><th>供应商</th><th>店铺订单号</th><th>到货日</th>
            <th class="num">行数</th><th class="num">货款</th><th class="num">运费</th><th class="num">优惠</th><th class="num">合计</th><th>状态</th></tr>
        <#list receipts as r>
            <#assign voided = ((r.statusId)!'') == 'MFG_RCPT_VOID'>
            <tr data-receipt="${r.receiptId}" data-receipt-status="${(r.statusId)!'MFG_RCPT_ACTIVE'}">
                <td><a href="/mfg/control/receipts?receiptId=${r.receiptId}#receiptDetail">${r.receiptId}</a></td>
                <td>${r.supplierName!}</td>
                <td>${r.supplierOrderNo!}</td>
                <td><#if r.receiptDate??>${r.receiptDate?string("yyyy-MM-dd")}</#if></td>
                <#assign detail = (linesByReceipt[r.receiptId])![]>                <td class="num"><#if detail?has_content><a href="#" class="toggle"
                        data-toggle-receipt="${r.receiptId}" data-expanded="N"
                        title="展开这张单的明细">${(r.lineCount)!0} ▸</a><#else>${(r.lineCount)!0}</#if></td>
                <td class="num">${((r.goodsTotal)!0)?string("0.00")}</td>
                <td class="num">${((r.freightTotal)!0)?string("0.00")}</td>
                <td class="num">${((r.discountTotal)!0)?string("0.00")}</td>
                <td class="num">${((r.spendTotal)!0)?string("0.00")}</td>
                <td<#if voided> class="error"</#if>><#if voided>已作废<#else>有效</#if></td>
            </tr>
            <#if detail?has_content>
                <tr class="receiptLines" data-receipt-lines="${r.receiptId}" hidden>
                    <td colspan="10">
                        <table class="inner">
                            <tr><th>行号</th><th>批次</th><th>料号</th><th>名称</th>
                                <th class="num">数量</th><th class="num">单价</th><th class="num">货款</th><th></th></tr>
                            <#list detail as l>
                                <#assign lineForm = "receiptLine_" + r.receiptId + "_" + (l.lineSeq)!0>
                                <#assign deleteForm = "receiptLineDel_" + r.receiptId + "_" + (l.lineSeq)!0>
                                <tr data-receipt-line-seq="${(l.lineSeq)!0}">
                                    <td class="num">${(l.lineSeq)!0}</td>
                                    <td><a href="/mfg/control/materials?search=${((l.lotId)!'')?url}">${l.lotId!}</a></td>
                                    <td>${l.componentCode!}</td>
                                    <td>${l.componentName!}<#if (l.scanShotId)?has_content>
                                        <img class="shot" data-line-shot="${l.scanShotId}" alt="订单截图里的商品图"
                                             src="/mfg/control/attachment?ownerTypeId=MFG_ATT_ORDER_SCAN&amp;ownerId=${l.scanShotId?url}&amp;thumb=1"/></#if></td>
                                    <td class="num"><input class="narrow" type="text" name="qty"
                                            form="${lineForm}" value="${(l.qty)!0}"/><#-- 只有按克计量的料才有「称」（Step 320）：个 / 盘 / 米 的料数就行，不称 --><#if (l.weighs)!false><button
                                            type="button" class="secondary" data-weigh="${lineForm}" data-part="${l.componentCode!}"
                                            title="用蓝牙称重：读数稳定 1.5 秒后把克数填进这一格">称</button></#if></td>
                                    <td class="num"><input class="narrow" type="text" name="unitPrice"
                                            form="${lineForm}" value="${((l.unitPrice)!0)?string("0.0000")}"/></td>
                                    <td class="num" data-goods-amount="${((l.goodsAmount)!0)?string("0.00")}">${((l.goodsAmount)!0)?string("0.00")}</td>
                                    <td class="num"><button type="submit" form="${lineForm}"
                                            title="保存这一行的数量与单价">保存</button>
                                        <button type="submit" form="${deleteForm}" class="secondary"
                                            title="把这一行从这张单上删掉"
                                            onclick="return confirm('删除第 ${(l.lineSeq)!0} 行？只从这张到货单上删掉，批次和库存不动（要冲库存请到「库存 → 流水」按报废处理）')">删除</button></td>
                                </tr>
                            </#list>
                        </table>
                    </td>
                </tr>
            </#if>
        </#list>
    </table>
    <p class="hint" id="weighHint" data-weigh-hint="1">
        <span id="weighText">按重量计量的料，可以点行里的「称」用蓝牙秤读重量：读数稳定 1.5 秒后才采用，
        填进这一行的数量（草稿，点「保存」才写进单据）。需要 Chrome / Edge，地址是
        <code>http://localhost:端口</code>。</span>
        <#-- 名字过滤没命中时（秤没上电、或改名了）才显示：让用户自己挑，不要把人挡死 -->
        <button type="button" class="secondary" id="weighAll" data-weigh-all="1" hidden>列出全部蓝牙设备</button>
    </p>
    <#-- 称重（Step 315）：按重量计量的料，点行里的「称」连蓝牙秤，读数稳定 1.5 秒后把克数填进这一行。
         按钮是服务端渲染的、列表块还会被 fetch 换掉，所以监听挂在 document 上；脚本放在这里
         （列表一渲染就带上），不要放到页尾那段只有详情页才渲染的脚本后面。 -->
    <#-- 静态 js 要带版本号：浏览器会缓存它，改了文件不加 v 就还是跑旧脚本（改一次加一） -->
    <script src="/mfg/js/bleprobe.js?v=3"></script>
    <script src="/mfg/js/scale.js?v=3"></script>
    <script>
    (function () {
        var scale = window.mfgScale;
        if (!scale) { return; }
        /* 按钮的接线（含“名字没命中时列出全部设备”的退路）都在 js/scale.js 里，见 weighButtons() */
        scale.weighButtons({ hint: 'weighHint', text: 'weighText', all: 'weighAll',
            done: '点这一行的「保存」才写进单据' });
    }());
    </script>
    <#-- the forms the cells of a line are bound to; a form may not sit inside a table -->
    <#list receipts as r>
        <#list (linesByReceipt[r.receiptId])![] as l>
            <form id="receiptLine_${r.receiptId}_${(l.lineSeq)!0}" method="post"
                    action="/mfg/control/receiptLineSave" data-receipt-line="${r.receiptId}">
                <input type="hidden" name="receiptId" value="${r.receiptId}"/>
                <input type="hidden" name="lineSeq" value="${(l.lineSeq)!0}"/>
            </form>
            <form id="receiptLineDel_${r.receiptId}_${(l.lineSeq)!0}" method="post"
                    action="/mfg/control/receiptLineSave">
                <input type="hidden" name="receiptId" value="${r.receiptId}"/>
                <input type="hidden" name="lineSeq" value="${(l.lineSeq)!0}"/>
                <input type="hidden" name="delete" value="Y"/>
            </form>
        </#list>
    </#list>
<#else>
    <p class="hint">还没有采购到货单。建一张单，把这次买到的批次挂上去，运费的账就有地方记了。</p>
</#if>
<#assign pagerQuery = ''><#if (rl.search)?has_content><#assign pagerQuery = 'search=' + rl.search?url></#if>
<@pg.pager action="/mfg/control/receipts" query=pagerQuery
    page=(rl.page)!1 pageCount=(rl.pageCount)!1 total=(rl.totalCount)!0 unit="张" pageSize=(rl.pageSize)!20/>
</div>

<script>
/* the lines of a receipt open under its row, and a line can be corrected in place: the list block
   is fetched again after a save, so every total follows without a full page load (Step 76) */
(function () {
    function openLines(ids) {
        ids.forEach(function (id) {
            var row = document.querySelector('[data-receipt-lines="' + id + '"]');
            var link = document.querySelector('[data-toggle-receipt="' + id + '"]');
            if (row) { row.hidden = false; }
            if (link) {
                link.setAttribute('data-expanded', 'Y');
                link.textContent = link.textContent.replace(/[▸▾]/g, '▾');
            }
        });
    }
    function hint(text, kind) {
        var line = document.getElementById('listHint');
        if (line) {
            line.className = kind;
            line.textContent = text;
        }
    }
    document.addEventListener('click', function (event) {
        var link = event.target.closest ? event.target.closest('[data-toggle-receipt]') : null;
        if (!link) {
            return;
        }
        event.preventDefault();
        var id = link.getAttribute('data-toggle-receipt');
        var row = document.querySelector('[data-receipt-lines="' + id + '"]');
        if (!row) {
            return;
        }
        var opened = !row.hidden;
        row.hidden = opened;
        link.setAttribute('data-expanded', opened ? 'N' : 'Y');
        link.textContent = link.textContent.replace(/[▸▾]/g, opened ? '▸' : '▾');
    });
    document.addEventListener('submit', function (event) {
        var form = event.target;
        if (!form.hasAttribute || !form.hasAttribute('data-receipt-line')) {
            return;
        }
        event.preventDefault();
        hint('正在保存…', 'hint');
        fetch('/mfg/control/receiptLineJson', {
            method: 'POST',
            body: new URLSearchParams(new FormData(form)),
            credentials: 'same-origin',
            headers: { 'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8' }
        })
            .then(function (answer) { return answer.json(); })
            .then(function (data) {
                if (!data.ok) {
                    hint(data.message || '保存失败', 'error');
                    return;
                }
                var open = [];
                Array.prototype.forEach.call(document.querySelectorAll('[data-receipt-lines]'), function (row) {
                    if (!row.hidden) { open.push(row.getAttribute('data-receipt-lines')); }
                });
                fetch(location.href, { credentials: 'same-origin' })
                    .then(function (answer) { return answer.text(); })
                    .then(function (html) {
                        var fresh = new DOMParser().parseFromString(html, 'text/html')
                            .getElementById('receiptListBlock');
                        var block = document.getElementById('receiptListBlock');
                        if (!fresh || !block) {
                            location.reload();
                            return;
                        }
                        block.innerHTML = fresh.innerHTML;
                        openLines(open);
                        hint(data.message || '已保存', 'ok');
                    });
            })
            .catch(function () {
                /* the script route did not answer: send the plain form so nothing is lost */
                form.submit();
            });
    });

    /* an order that is already in must not be booked a second time without a word: the page asks
       before the same parts are overwritten (Step 77); a refunded order is kept out of the stock
       altogether (Step 84). The form sits BELOW this script, so the wiring waits for the document -
       looking it up here always found nothing. */
    function wireOrderForm() {
        var orderForm = document.getElementById('orderForm');
        if (!orderForm || !window.fetch || !window.FormData) {
            return;
        }
        orderForm.addEventListener('submit', function (event) {
            var orderNo = document.getElementById('orderNoField');
            var linesField = document.getElementById('linesField');
            if (!orderNo || !linesField || !orderNo.value.trim() || !linesField.value.trim()) {
                return;
            }
            event.preventDefault();
            var codes = linesField.value.split(/\r?\n/).map(function (row) {
                var cells = row.split(/\t|,/);
                return cells.length >= 4 ? cells[0].trim() : '';
            }).filter(function (code) {
                return code.length > 0;
            });
            fetch('/mfg/control/orderPeek?supplierOrderNo=' + encodeURIComponent(orderNo.value.trim()),
                { credentials: 'same-origin' })
                .then(function (answer) { return answer.json(); })
                .then(function (data) {
                    var already = (data.lines || []).filter(function (line) {
                        return codes.indexOf(line.componentCode) >= 0;
                    });
                    if (!already.length) {
                        orderForm.submit();
                        return;
                    }
                    var text = '这张单（' + orderNo.value.trim() + '）已经在库里了，其中有 '
                        + already.length + ' 个同样的料号：\n';
                    already.forEach(function (line) {
                        text += '  ' + line.componentCode + '：现有数量 ' + line.qty
                            + '，货款 ' + line.goodsAmount + '\n';
                    });
                    text += '\n要用这次明细里的数量与金额覆盖原有数据吗？（点“取消”就什么都不改）';
                    if (window.confirm(text)) {
                        document.getElementById('overwriteField').value = 'Y';
                        orderForm.submit();
                    } else {
                        hint('没有改动。核对数字后再点“建单并入库”，届时选“确定”即可覆盖原有明细。', 'hint');
                    }
                })
                .catch(function () {
                    orderForm.submit();
                });
        });
    }
    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', wireOrderForm);
    } else {
        wireOrderForm();
    }
}());
</script>

<fieldset id="orderBlock">
    <legend>从淘宝 / 1688 / 京东 / 立创 订单建单并入库（一行一个料，人工核对后提交）</legend>
    <p id="scanTools">
        截图识别
        <input type="file" id="orderImage" name="image" accept="image/png,image/jpeg"/>
        <button type="button" id="scanOrder" data-once="Y">识别并核对</button>
        <span id="scanHint" class="hint">选文件后点按钮，或者直接 <kbd>Ctrl+V</kbd> 粘贴截图（也可以把图拖进来）；
            整页的订单列表<b>不用缩</b>，长图会分段识别；
            识别结果先列在下面那张核对表里，确认后再点「导入这些单」。</span>
    </p>
    <div id="scanOrders" hidden="hidden">
        <p id="batchHint" class="hint"></p>
        <table class="inner" id="scanOrderTable">
            <tr>
                <th class="num"><input type="checkbox" id="pickAllOrders" checked="checked"
                    title="全选 / 全不选；已退款、交易关闭的单不参与"/></th>
                <th class="num">#</th>
                <th>图</th>
                <th>订单号</th><th>店铺</th><th>下单</th><th class="num">运费</th><th class="num">优惠</th>
                <th class="num">明细</th><th class="num">货款</th><th class="num">实付</th><th>状态</th>
            </tr>
            <tbody id="scanOrderRows"></tbody>
        </table>
        <p>
            <button type="button" id="importOrders" data-once="Y">导入这些单</button>
            <span class="hint"><b>只有打了勾的单才导入</b>：私人物品（面条、调料这类）把勾去掉即可，
                表头的勾是全选 / 全不选；一张截图里有几张单就建几张到货单（只有一张也一样）；
                已退款的单不入库，已经入过库的明细会跳过（不会重复）。哪一行读错了：点开「1 ▸」
                把明细、运费、实付改对，再点「保存这一行」，导入用的是改过的内容。</span>
        </p>
    </div>
    <p class="hint">识别不了、或者手里没有截图时，下面手工填也一样：一行一个料，提交后才写库。</p>
    <form method="post" action="/mfg/control/receiptFromOrder" id="orderForm">
        <input type="hidden" name="overwrite" id="overwriteField" value="N"/>
        <input type="hidden" name="refunded" id="refundField" value="N"/>
        <p>
            订单号 <input type="text" id="orderNoField" name="supplierOrderNo" size="22" placeholder="淘宝 / 1688 / 京东 / 立创 订单号"/>
            店铺 <input type="text" id="shopField" name="supplierName" size="18" placeholder="天猫 risym旗舰店"/>
            到货日 <input type="date" id="dateField" name="receiptDate" title="收货那天，不是下单日；留空就是今天"/>
            运费 <input class="narrow" type="text" id="freightField" name="freightAmount" value="0" title="整单运费；截图上写“含运费 ¥0.00”就填 0"/>
        </p>
        <p>
            <textarea id="linesField" name="lines" rows="4" cols="80" placeholder="料号,名称,数量,实付金额&#10;CAP-104-50V,瓷片电容器 104 0.1uF 100NF 50V,100,2.91">料号,名称,数量,实付金额
</textarea>
        </p>
        <p>
            <input type="submit" value="建单并入库"/>
            <span id="orderHint" class="hint">数量按<strong>个</strong>填（截图“拍1件=100个”就是 100），金额填这一行的<strong>实付</strong>；
                单价由 金额 ÷ 数量 自动算（0.0291 这种不会被舍成 0.03）。同一订单号再提交一次不会重复入库。
                <strong>料号原样保存</strong>（最长 100 个字符，像 <code>QFN16-0.65-QFN20-0.4-2.54</code> 这种也放得下）。</span>
        </p>
    </form>
    <script>
    /* recognition is a help: it lists what it read, the person still checks and imports */
    (function () {
        var button = document.getElementById('scanOrder');
        var file = document.getElementById('orderImage');
        var hint = document.getElementById('scanHint');
        var block = document.getElementById('orderBlock');
        var tools = document.getElementById('scanTools');
        if (!button || !file || !hint || !window.fetch || !window.FormData) {
            return;
        }
        /* the screenshot may come from the picker, from Ctrl+V or from a drop; all three end up
           as the file of the input, which the button then sends as before */
        var chosen = null;
        function take(fileLike, source) {
            if (!fileLike || !/^image\//.test(fileLike.type)) {
                return false;
            }
            chosen = fileLike;
            /* a bare Enter now starts this reading, wherever the focus is (js/enter.js, Step 186) */
            if (window.mfgAskEnter) { window.mfgAskEnter('scan', button, recognize); }
            /* what is below was read from the previous picture: it goes away, or a person takes it for
               this one and imports the wrong screenshot (Step 179p) */
            forget();
            try {
                var carrier = new DataTransfer();
                carrier.items.add(fileLike);
                file.files = carrier.files;
            } catch (e) {
                // an older browser refuses a scripted FileList, the button uses `chosen` anyway
            }
            hint.className = 'ok';
            hint.textContent = source + '：' + (fileLike.name || '截图')
                + '，点「识别并核对」（或者直接按回车）';
            return true;
        }
        function pasted(event) {
            var items = (event.clipboardData && event.clipboardData.items) || [];
            for (var i = 0; i < items.length; i++) {
                if (items[i].kind === 'file' && /^image\//.test(items[i].type)) {
                    return items[i].getAsFile();
                }
            }
            return null;
        }
        /* a paste that carries text belongs to the box the person is typing in, only an image
           alone is taken as the screenshot */
        function carriesText(event) {
            var data = event.clipboardData;
            return !!(data && data.getData && data.types
                && Array.prototype.indexOf.call(data.types, 'text/plain') >= 0
                && data.getData('text/plain'));
        }
        document.addEventListener('paste', function (event) {
            var image = pasted(event);
            if (!image || carriesText(event)) {
                return;
            }
            event.preventDefault();
            if (!take(image, '已粘贴截图')) {
                return;
            }
            /* aim at the box-and-button row, never the middle of the block: once it carries a long
               checklist the block is taller than the screen and centering hides the button
               (Step 115) */
            if (window.jumpUnderNav) { window.jumpUnderNav(tools || block); }
            else if (block && block.scrollIntoView) { block.scrollIntoView(); }
            /* the button takes the focus, so the next Enter starts the reading wherever the person
               was typing when the picture was pasted (Step 185) */
            focusButton();
        });
        file.addEventListener('change', function () {
            if (file.files && file.files.length) { take(file.files[0], '已选文件'); }
        });
        if (block) {
            block.addEventListener('dragover', function (event) {
                event.preventDefault();
                block.classList.add('drop');
            });
            block.addEventListener('dragleave', function () { block.classList.remove('drop'); });
            block.addEventListener('drop', function (event) {
                event.preventDefault();
                block.classList.remove('drop');
                var dropped = event.dataTransfer && event.dataTransfer.files;
                if (dropped && dropped.length && take(dropped[0], '已拖入截图')) { focusButton(); }
            });
        }
        /* the button of the reading takes the focus, so Enter starts it natively; scrolling is left to
           jumpUnderNav above, otherwise the box jumps up over the navbar */
        function focusButton() {
            try {
                button.focus({ preventScroll: true });
            } catch (e) {
                try { button.focus(); } catch (again) { /* an old browser: js/enter.js does the key */ }
            }
        }
        button.addEventListener('click', recognize);
        function recognize() {
            var image = chosen || (file.files && file.files[0]);
            if (!image) {
                hint.className = 'error';
                hint.textContent = '先选一张截图、Ctrl+V 粘贴，或把图拖进来';
                return;
            }
            /* the picture is being read now: Enter must not send it a second time (js/enter.js) */
            if (window.mfgEnterDone) { window.mfgEnterDone('scan'); }
            var body = new FormData();
            body.append('image', image);
            /* the list on screen belongs to the previous read: it goes away while this one runs, so
               nothing old can be imported by mistake (Step 179p) */
            forget();
            hint.className = 'hint';
            hint.textContent = '正在识别…';
            /* recognition takes a few seconds, so the button stays dimmed (and unclickable) until
               the answer is in: once.js only covers the double click itself */
            var release = function () { button.className = button.className.replace(/\s*\bbusy\b/g, ''); };
            button.className = (button.className + ' busy').replace(/^\s+/, '');
            /* the seconds are shown while waiting, and the request is given up after a while: the
               server stops at 120 seconds of its own, so a service that never answers must not leave
               this page staring at "正在识别…" (it happened, and there was no way to tell whether
               anything was going on) */
            var started = new Date().getTime();
            var seconds = 0;
            var ticker = window.setInterval(function () {
                seconds = Math.round((new Date().getTime() - started) / 1000);
                hint.textContent = '正在识别… 已等 ' + seconds + ' 秒（长图一般 10～25 秒，超过 2 分钟会自动放弃）';
            }, 1000);
            var stopTimer = function () { window.clearInterval(ticker); };
            var givingUp = null;
            var abort = ('AbortController' in window) ? new AbortController() : null;
            if (abort) {
                givingUp = window.setTimeout(function () { abort.abort(); }, 135000);
            }
            fetch('/mfg/control/orderImage', {
                method: 'POST',
                body: body,
                credentials: 'same-origin',
                signal: abort ? abort.signal : undefined
            })
                .then(jsonOrLogin)
                .then(function (data) {
                    stopTimer();
                    if (givingUp) { window.clearTimeout(givingUp); }
                    if (!data.ok) {
                        hint.className = 'error';
                        hint.textContent = data.message || '识别失败';
                        /* the service already retried once; the person's second click is the next try */
                        button.textContent = '再试一次';
                        return;
                    }
                    button.textContent = '识别并核对';
                    /* the screenshot is kept on the server under this id: the receipts made from
                       these numbers point back at the picture they came from */
                    window.orderScanId = data.scanId || null;
                    /* one order is just a list of one: the table is always what comes back, so there
                       is only one way to go on (Step 90) */
                    if (data.orders && data.orders.length) {
                        showOrders(data.orders);
                        hint.className = 'ok';
                        hint.textContent = data.message || ('识别到 ' + data.orders.length + ' 张单');
                        return;
                    }
                    hint.className = 'error';
                    hint.textContent = data.message || '没有读出订单，再点一次，或者手工填';
                })
                .catch(function (problem) {
                    stopTimer();
                    if (givingUp) { window.clearTimeout(givingUp); }
                    if (problem && problem.message === 'login') {
                        /* the page is already on its way to the login page */
                        return;
                    }
                    hint.className = 'error';
                    if (problem && problem.name === 'AbortError') {
                        hint.textContent = '等了 ' + seconds + ' 秒还没有结果，已经放弃这一次：'
                            + '再点一次「再试一次」；一直这样就把截图裁成两张分开识别';
                    } else {
                        hint.textContent = '识别请求失败，再点一次，或者手工填';
                    }
                    button.textContent = '再试一次';
                })
                .then(release, release);
        }

        /* After a restart of the server the session is gone and the endpoint answers with the login
           page instead of JSON: jsonOrLogin (js/session.js) sends the person to the login page, and
           the promise is rejected with 'login' so no red "再点一次" message appears here. */

        /* a screenshot of the order list holds several orders: they are shown first, then booked in
           with one click (Step 86) */
        var orders = [];
        var ordersBox = document.getElementById('scanOrders');
        var orderRows = document.getElementById('scanOrderRows');
        var batchHint = document.getElementById('batchHint');
        var importButton = document.getElementById('importOrders');
        var pickAll = document.getElementById('pickAllOrders');

        /* Empties what the previous read produced: the checklist, its summary line, the button state
           and the id of the screenshot those numbers point back at. Used when another picture is taken
           and when a new read starts, so the table on screen always belongs to the picture above it
           (Step 179p). The hint of the scan itself is left alone: the caller writes it. */
        function forget() {
            orders = [];
            if (orderRows) {
                while (orderRows.firstChild) {
                    orderRows.removeChild(orderRows.firstChild);
                }
            }
            if (ordersBox) {
                ordersBox.hidden = true;
            }
            if (importButton) {
                importButton.hidden = false;
                importButton.textContent = '导入这张单';
            }
            if (pickAll) {
                pickAll.checked = true;
                pickAll.indeterminate = false;
            }
            if (batchHint) {
                batchHint.className = 'hint';
                batchHint.textContent = '';
            }
            /* the next import must not point its receipts back at the previous screenshot */
            window.orderScanId = null;
        }

        function linesOf(order) {
            return (order.lines || '').split(/\r?\n/).filter(function (row) {
                return row.trim().length > 0;
            });
        }
        /* the pictures of one order: one beside each article when the page printed them that way (a
           block that bought two different things), otherwise the single picture of the block */
        function shotsOf(order) {
            var list = (order.shots || order.shot || '').split(',');
            return list.filter(function (id) {
                return id.trim().length > 0;
            });
        }
        /* the picture one article line will keep - the same rule the import follows: line k takes
           picture k, and a block with one picture gives it to every line of that block */
        function shotOfLine(order, index) {
            var list = shotsOf(order);
            if (index < list.length) { return list[index]; }
            return list.length === 1 ? list[0] : '';
        }
        function pictureOf(id, title) {
            var img = document.createElement('img');
            img.className = 'shot';
            img.title = title;
            img.setAttribute('data-scan-line-shot', id);
            img.src = '/mfg/control/attachment?ownerTypeId=MFG_ATT_ORDER_SCAN&ownerId='
                + encodeURIComponent(id) + '&thumb=1';
            return img;
        }
        /* the articles of one order, opened under its row: what exactly will be written, and the
           box to correct it - a block that came back with the articles of the block above it is fixed
           here instead of being typed again (Step 138) */
        function linesRowOf(order, key) {
            var rows = linesOf(order);
            var holder = document.createElement('tr');
            holder.setAttribute('data-lines', key);
            var cellHolder = document.createElement('td');
            cellHolder.colSpan = 12;
            var table = document.createElement('table');
            table.className = 'inner';
            var head = document.createElement('tr');
            ['图', '料号', '名称', '数量', '金额', '子单号'].forEach(function (title, index) {
                var th = document.createElement('th');
                th.textContent = title;
                // the two money columns are numbers; the parcel number is not
                if (index === 3 || index === 4) { th.className = 'num'; }
                head.appendChild(th);
            });
            table.appendChild(head);
            rows.forEach(function (line, lineIndex) {
                var cells = line.split(/\t|,/);
                var tr = document.createElement('tr');
                tr.setAttribute('data-scan-line', 'Y');
                /* the picture this very line will keep: the person compares it with the row beside it
                   and sees at once that a picture sits against the wrong article (Step 179m) */
                var picture = document.createElement('td');
                var lineShot = shotOfLine(order, lineIndex);
                if (lineShot) {
                    picture.appendChild(pictureOf(lineShot, '这一行的商品图'));
                }
                tr.appendChild(picture);
                var code = document.createElement('td');
                code.textContent = cells[0] || '';
                tr.appendChild(code);
                var name = document.createElement('td');
                name.textContent = cells.length >= 4 ? cells.slice(1, cells.length - 2).join(',') : '';
                tr.appendChild(name);
                var qty = document.createElement('td');
                qty.className = 'num';
                qty.textContent = cells.length >= 4 ? cells[cells.length - 2] : '';
                tr.appendChild(qty);
                var amount = document.createElement('td');
                amount.className = 'num';
                amount.textContent = cells.length >= 4 ? cells[cells.length - 1] : line;
                tr.appendChild(amount);
                /* the parcel this row came from: a 京东 order split for delivery prints one 子单号 per
                   parcel, and the row is what has to be matched with the box */
                var parcel = document.createElement('td');
                parcel.className = 'subno';
                parcel.textContent = parcelOf(order, lineIndex);
                if (parcel.textContent) {
                    parcel.setAttribute('data-scan-line-sub', parcel.textContent);
                }
                tr.appendChild(parcel);
                table.appendChild(tr);
            });
            cellHolder.appendChild(table);
            var editor = document.createElement('p');
            var linesBox = document.createElement('textarea');
            linesBox.rows = Math.max(3, rows.length + 1);
            linesBox.cols = 78;
            linesBox.value = order.lines || '';
            linesBox.setAttribute('data-scan-lines', key);
            linesBox.title = '一行一个料：料号,名称,数量,金额（Tab 或逗号分隔）';
            editor.appendChild(linesBox);
            var head = document.createElement('p');
            head.appendChild(document.createTextNode('单号 '));
            head.appendChild(inputOf(key, 'no', order.orderNo || '', 22));
            head.appendChild(document.createTextNode(' 店铺 '));
            head.appendChild(inputOf(key, 'shop', order.shop || '', 16));
            /* the day the order was placed: the arrival day is worked out from it (three days later),
               so a mis-read date can be corrected here instead of typing the whole order again */
            head.appendChild(document.createTextNode(' 下单日 '));
            head.appendChild(inputOf(key, 'day', order.orderDate || '', 10));
            head.appendChild(document.createTextNode(' 运费 '));
            head.appendChild(inputOf(key, 'freight', order.freight || '0', 5));
            head.appendChild(document.createTextNode(' 实付 '));
            head.appendChild(inputOf(key, 'paid', order.paidTotal || '', 7));
            var save = document.createElement('button');
            save.type = 'button';
            save.textContent = '保存这一行';
            save.setAttribute('data-scan-save', key);
            head.appendChild(save);
            var drop = document.createElement('button');
            drop.type = 'button';
            drop.className = 'secondary';
            drop.textContent = '删掉这一行（不入库）';
            drop.setAttribute('data-scan-drop', key);
            head.appendChild(drop);
            var saved = document.createElement('span');
            saved.className = 'hint';
            saved.setAttribute('data-scan-saved', key);
            head.appendChild(saved);
            editor.appendChild(head);
            cellHolder.appendChild(editor);
            holder.appendChild(cellHolder);
            return holder;
        }
        /* the parcel one article row was printed under, when the shop split the order for delivery */
        function parcelOf(order, index) {
            var list = (order.lineSubOrders || '').split(',');
            return index < list.length ? list[index].trim() : '';
        }
        function inputOf(key, what, value, size) {
            var input = document.createElement('input');
            input.type = 'text';
            input.size = size;
            input.value = value;
            input.setAttribute('data-scan-' + what, key);
            return input;
        }
        /* the row edited by hand: what it says is what the import writes */
        function saveRow(key) {
            var index = indexOfRow(key);
            if (index < 0) { return; }
            var order = orders[index];
            var box = orderRows.querySelector('[data-scan-lines="' + key + '"]');
            var number = orderRows.querySelector('[data-scan-no="' + key + '"]');
            var shop = orderRows.querySelector('[data-scan-shop="' + key + '"]');
            var day = orderRows.querySelector('[data-scan-day="' + key + '"]');
            var freight = orderRows.querySelector('[data-scan-freight="' + key + '"]');
            var paid = orderRows.querySelector('[data-scan-paid="' + key + '"]');
            if (box) { order.lines = box.value.replace(/\r/g, ''); }
            if (number && number.value.trim()) { order.orderNo = number.value.trim(); }
            if (shop) { order.shop = shop.value.trim(); }
            if (day) { order.orderDate = day.value.trim(); }
            if (freight) { order.freight = freight.value.trim() || '0'; }
            if (paid) { order.paidTotal = paid.value.trim(); }
            /* the person has looked at it, so the doubt the scan raised is settled */
            delete order.note;
            showOrders(orders);
            var again = orderRows.querySelector('[data-toggle-lines="' + key + '"]');
            if (again) { again.click(); }
            var hint = orderRows.querySelector('[data-scan-saved="' + key + '"]');
            if (hint) { hint.textContent = '已保存'; }
        }
        /* a row the person does not want booked in: a block the scan read twice, or one that is not an
           order at all */
        function removeRow(key) {
            var index = indexOfRow(key);
            if (index < 0) { return; }
            orders.splice(index, 1);
            showOrders(orders);
            if (batchHint) {
                batchHint.className = 'hint';
                batchHint.textContent = '去掉了 1 行，还剩 ' + orders.length
                    + ' 张单，核对后点「导入这些单」。';
            }
        }
        function indexOfRow(key) {
            for (var i = 0; i < orders.length; i++) {
                if ('scan-' + i === key) { return i; }
            }
            return -1;
        }
        function cell(row, text, className) {
            var td = document.createElement('td');
            if (className) { td.className = className; }
            td.textContent = text;
            row.appendChild(td);
            return td;
        }
        /* the arrival day the import will write: the order day plus three, and never later than
           today (see MfgSupport.arrivalDateOf - the two have to say the same thing) */
        function arrivalOf(day) {
            var parts = String(day || '').split('-');
            if (parts.length !== 3) { return ''; }
            var when = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]));
            if (isNaN(when.getTime())) { return ''; }
            when.setDate(when.getDate() + 3);
            var now = new Date();
            var today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
            if (when.getTime() > today.getTime()) { when = today; }
            return when.getFullYear() + '-' + two(when.getMonth() + 1) + '-' + two(when.getDate());
        }
        function two(value) {
            return (value < 10 ? '0' : '') + value;
        }
        function amountsOf(order) {
            var total = 0;
            linesOf(order).forEach(function (line) {
                var cells = line.split(/\t|,/);
                total += parseFloat(cells[cells.length - 1]) || 0;
            });
            return total;
        }
        /* a refunded order, or one whose deal never went through (交易关闭): neither is on the shelf,
           so neither is booked in (Step 108 / 109) */
        function leftOut(order) {
            return order.refunded === 'Y' || order.closed === 'Y';
        }
        /* only the ticked orders are booked in: a personal purchase (noodles, spices) is unticked
           rather than deleted, so the checklist still shows what the screenshot held */
        function picked(order) {
            return order.picked !== 'N';
        }
        function countsOf() {
            var counts = { importable: 0, ticked: 0, refunded: 0 };
            orders.forEach(function (order) {
                if (leftOut(order)) { counts.refunded++; return; }
                counts.importable++;
                if (picked(order)) { counts.ticked++; }
            });
            return counts;
        }
        /* the summary line and the tick-all box follow the ticks, whether one row changed or all */
        function refreshHint() {
            var counts = countsOf();
            var nothingToImport = orders.length > 0 && counts.refunded === orders.length;
            if (importButton) {
                /* nothing to import when every block is refunded or closed: say so instead of
                   letting the person press a button that only answers "not in the stock" */
                importButton.hidden = nothingToImport;
                importButton.textContent = orders.length > 1 ? '导入这些单' : '导入这张单';
            }
            if (pickAll) {
                pickAll.checked = counts.importable > 0 && counts.ticked === counts.importable;
                pickAll.indeterminate = counts.ticked > 0 && counts.ticked < counts.importable;
            }
            if (!batchHint) { return; }
            if (!orders.length) {
                batchHint.className = 'hint';
                batchHint.textContent = '';
                return;
            }
            if (nothingToImport) {
                batchHint.className = 'error';
                batchHint.textContent = '这张截图里的单都已退款或交易关闭，按规矩不入库；'
                    + '真收到货了就手工粘明细建单。';
                return;
            }
            var notes = orders.filter(function (order) {
                return order.note;
            }).map(function (order) {
                return (order.orderNo || '一张单') + '：' + order.note;
            });
            batchHint.className = 'hint';
            var text = orders.length === 1
                ? '这张截图里就 1 张单'
                : '这张截图里共 ' + orders.length + ' 张单（已勾选 ' + counts.ticked + ' 张'
                    + (counts.importable > counts.ticked
                        ? '，' + (counts.importable - counts.ticked) + ' 张没勾选、不导入' : '')
                    + '）';
            batchHint.textContent = text + '，核对后点「'
                + (orders.length > 1 ? '导入这些单' : '导入这张单') + '」。'
                + (notes.length ? ' ' + notes.join('；') : '');
        }
        function rowOf(key) {
            return orderRows ? orderRows.querySelector('tr[data-scan-key="' + key + '"]') : null;
        }
        function showOrders(found) {
            orders = found;
            if (!ordersBox || !orderRows) { return; }
            while (orderRows.firstChild) { orderRows.removeChild(orderRows.firstChild); }
            found.forEach(function (order, index) {
                var row = document.createElement('tr');
                row.setAttribute('data-scan-order', order.orderNo || '');
                row.setAttribute('data-platform', order.platform || '');
                var key = 'scan-' + index;
                row.setAttribute('data-scan-key', key);
                /* the box the person ticks: only ticked orders are imported, so a personal purchase
                   (noodles, spices) stays out of the stock without losing the row */
                var pickCell = document.createElement('td');
                pickCell.className = 'num';
                var pick = document.createElement('input');
                pick.type = 'checkbox';
                pick.setAttribute('data-scan-pick', key);
                pick.checked = !leftOut(order) && picked(order);
                pick.disabled = leftOut(order);
                pick.title = leftOut(order) ? '已退款或交易关闭，不入库'
                    : (picked(order) ? '打勾＝导入这张单' : '没打勾＝不导入（私人物品等）');
                pickCell.appendChild(pick);
                row.appendChild(pickCell);
                /* the number of the block on this page: the screenshot can be held next to it, so a
                   block that was read twice or not at all is seen at once (Step 136) */
                var seq = cell(row, String(index + 1), 'num');
                seq.setAttribute('data-scan-seq', String(index + 1));
                /* the pictures the shop printed next to this order, cut out of the screenshot: one
                   beside each article, so a block that bought a reel and an iron shows both (Step 179l).
                   A block can print ten of them, so they wrap inside a narrow cell instead of
                   stretching the table sideways (Step 179n) */
                var picture = document.createElement('td');
                var stack = document.createElement('div');
                stack.className = 'shots';
                shotsOf(order).forEach(function (id) {
                    var img = document.createElement('img');
                    img.className = 'shot';
                    img.setAttribute('data-scan-shot', id);
                    img.title = '订单截图里的商品图';
                    img.src = '/mfg/control/attachment?ownerTypeId=MFG_ATT_ORDER_SCAN&ownerId='
                        + encodeURIComponent(id) + '&thumb=1';
                    stack.appendChild(img);
                });
                if (stack.firstChild) {
                    picture.appendChild(stack);
                }
                row.appendChild(picture);
                var numberCell = cell(row, order.orderNo || '（没读到单号）');
                /* a 京东 order split for delivery prints 子单号 rows: they are shown under the number, so
                   the person can compare them with the boxes, and the import keeps them in the note;
                   which row belongs to which parcel is written in the expanded rows */
                if ((order.subOrders || '').trim()) {
                    numberCell.setAttribute('data-scan-subs', order.subOrders.trim());
                    var subHint = document.createElement('div');
                    subHint.className = 'hint';
                    subHint.textContent = '拆单 ' + order.subOrders.trim().split(',').length + ' 个子单';
                    numberCell.appendChild(subHint);
                }
                /* the platform is printed next to the shop (淘宝 / 天猫 / 1688 / 京东 / 立创); the store itself
                   stays untouched for the import. A 京东 self run block prints only 京东 as its store,
                   so the two are the same word there and are shown once instead of 京东 · 京东 */
                var platform = (order.platform || '').trim();
                var store = (order.shop || '').trim();
                cell(row, store && platform && store !== platform
                    ? (platform + ' · ' + store) : (store || platform));
                /* the date on a shop order is the day it was placed; the parcel is taken to have come
                   three days later (never later than today), and that is what gets written - so say
                   it here, or a 2018 order looks like it arrived today */
                var dateCell = cell(row, order.orderDate || '');
                dateCell.setAttribute('data-scan-date', order.orderDate || '');
                var arrival = arrivalOf(order.orderDate);
                if (arrival) {
                    dateCell.setAttribute('data-scan-arrival', arrival);
                    dateCell.setAttribute('title', '下单 ' + order.orderDate + '，到货按 ' + arrival + ' 入库');
                    var arrivalHint = document.createElement('div');
                    arrivalHint.className = 'hint';
                    arrivalHint.textContent = '到货 ' + arrival;
                    dateCell.appendChild(arrivalHint);
                }
                cell(row, order.freight || '0', 'num');
                cell(row, order.discount || '0', 'num');
                /* what will be written, article by article: the person must be able to read it
                   here, not only after the import (Step 93) */
                var countCell = cell(row, '', 'num');
                var link = document.createElement('a');
                link.href = '#';
                link.setAttribute('data-toggle-lines', key);
                link.setAttribute('data-open', 'N');
                link.appendChild(document.createTextNode(linesOf(order).length + ' '));
                var arrow = document.createElement('span');
                arrow.textContent = '▸';
                link.appendChild(arrow);
                countCell.appendChild(link);
                var goods = amountsOf(order);
                cell(row, goods.toFixed(2), 'num');
                cell(row, order.paidTotal || '', 'num');
                /* 货款 + 运费 − 优惠 must come to 实付: when it does not, an article is probably missing.
                   A page rounds its own unit prices (0.095 shows as 0.10), so the same few cents the
                   server allows are allowed here, or a row would be marked red for two cents */
                var paid = parseFloat(order.paidTotal);
                var pieces = 0;
                linesOf(order).forEach(function (line) {
                    var cells = line.split(/\t|,/);
                    pieces += Math.max(1, parseFloat(cells[cells.length - 2]) || 1);
                });
                var slack = Math.round((0.005 * pieces + 0.005) * 100) / 100;
                var off = !isNaN(paid) && goods > 0
                    && Math.abs(goods + (parseFloat(order.freight) || 0)
                        - (parseFloat(order.discount) || 0) - paid) > slack;
                /* 交易关闭 is not a refund: the deal never went through (usually never paid), so it is
                   left out as well - the two reasons are spelled out, because the person acts
                   differently on each (Step 109) */
                var kept = leftOut(order);
                var doubtful = !kept && !off && order.note;
                var statusText = order.refunded === 'Y' ? '已退款，不入库'
                    : (order.closed === 'Y' ? '交易关闭，不入库'
                        : (off ? '实付与明细对不上，请核对' : (order.note ? '请核对' : '待导入')));
                var status = cell(row, statusText);
                /* the tick decides whether the order is booked in, so the status has to say so too */
                status.setAttribute('data-status', statusText);
                if (!kept && !picked(order)) { status.textContent = '不导入（没勾选）'; }
                if (kept || off || doubtful) { status.className = 'error'; }
                if (order.note) { status.title = order.note; }
                orderRows.appendChild(row);
                orderRows.appendChild(linesRowOf(order, key));
            });
            ordersBox.hidden = false;
            refreshHint();
        }
        /* the articles of one row are a draft until the person says they are right */
        orderRows.addEventListener('click', function (event) {
            var target = event.target;
            if (!target || !target.getAttribute) { return; }
            var key = target.getAttribute('data-scan-save');
            if (key) {
                event.preventDefault();
                saveRow(key);
                return;
            }
            key = target.getAttribute('data-scan-drop');
            if (key) {
                event.preventDefault();
                removeRow(key);
            }
        });
        /* a tick says "this one is for the workshop": an unticked row stays in the checklist but is
           not sent, so a personal purchase (noodles, spices) is left out without deleting the row */
        orderRows.addEventListener('change', function (event) {
            var target = event.target;
            var key = target && target.getAttribute ? target.getAttribute('data-scan-pick') : null;
            if (!key) { return; }
            var index = indexOfRow(key);
            if (index < 0) { return; }
            var order = orders[index];
            order.picked = target.checked ? 'Y' : 'N';
            var row = rowOf(key);
            var status = row ? row.lastChild : null;
            if (status && status.getAttribute && !leftOut(order)) {
                if (!picked(order)) {
                    status.textContent = '不导入（没勾选）';
                } else if (status.textContent === '不导入（没勾选）') {
                    status.textContent = status.getAttribute('data-status') || '待导入';
                }
            }
            refreshHint();
        });
        if (pickAll) {
            pickAll.addEventListener('change', function () {
                var on = pickAll.checked;
                orders.forEach(function (order) {
                    if (leftOut(order)) { return; }
                    order.picked = on ? 'Y' : 'N';
                });
                showOrders(orders);
            });
        }
        if (importButton) {
            importButton.addEventListener('click', function () {
                if (!orders.length) { return; }
                var params = new URLSearchParams();
                var wanted = [];
                var unticked = 0;
                orders.forEach(function (order) {
                    if (leftOut(order)) { return; }
                    if (!picked(order)) { unticked++; return; }
                    var index = wanted.length;
                    wanted.push(order);
                    params.append('o' + index + '.orderNo', order.orderNo || '');
                    params.append('o' + index + '.shop', order.shop || '');
                    /* the day the order was placed: the server books it in three days later (an order
                       from 2018 must not land in today's stock) */
                    params.append('o' + index + '.date', order.orderDate || '');
                    params.append('o' + index + '.freight', order.freight || '0');
                    params.append('o' + index + '.discount', order.discount || '0');
                    params.append('o' + index + '.lines', order.lines || '');
                    // the pictures the shop printed next to this order, cut out of the screenshot: one
                    // per article, so line k of the receipt keeps picture k (nothing to copy, the bytes
                    // sit once under their id)
                    params.append('o' + index + '.subOrders', order.subOrders || '');
                    params.append('o' + index + '.shot', order.shot || '');
                    params.append('o' + index + '.shots', shotsOf(order).join(','));
                });
                var skipped = orders.length - wanted.length - unticked;
                if (!wanted.length) {
                    if (batchHint) {
                        batchHint.className = 'error';
                        batchHint.textContent = unticked > 0
                            ? '一行都没勾选，没有要导入的单：在「导入」列里打勾，或者点表头的勾全选。'
                            : '这几张单都是退款或交易关闭的，按规矩不入库。';
                    }
                    return;
                }
                params.append('count', String(wanted.length));
                // the screenshot the numbers came from: the receipt keeps the pointer, so its page can
                // show the picture (the bytes are stored once, under this scan id)
                if (window.orderScanId) {
                    params.append('scanId', window.orderScanId);
                }
                importButton.className = (importButton.className + ' busy').replace(/^\s+/, '');
                if (batchHint) {
                    batchHint.className = 'hint';
                    batchHint.textContent = '正在导入 ' + wanted.length + ' 张单…';
                }
                fetch('/mfg/control/receiptFromOrdersJson', {
                    method: 'POST',
                    body: params,
                    credentials: 'same-origin',
                    headers: { 'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8' }
                })
                    .then(jsonOrLogin)
                    .then(function (data) {
                        var byOrder = {};
                        (data.results || []).forEach(function (result) {
                            byOrder[result.orderNo] = result;
                        });
                        var done = 0;
                        var already = 0;
                        Array.prototype.forEach.call(orderRows.querySelectorAll('tr'), function (row) {
                            var key = row.getAttribute('data-scan-order');
                            var result = byOrder[key];
                            var status = row.lastChild;
                            if (!result) { return; }
                            if (result.ok && result.new > 0) { done++; }
                            if (result.ok && !(result.new > 0)) { already++; }
                            status.className = result.ok ? 'ok' : 'error';
                            status.textContent = result.message || (result.ok ? '已入库' : '未入库');
                        });
                        if (batchHint) {
                            batchHint.className = (done + already) === wanted.length ? 'ok' : 'error';
                            batchHint.textContent = '导入完成：' + done + ' 张入库'
                                + (already > 0 ? '，' + already + ' 张之前已入过（这次没新增）' : '')
                                + (skipped > 0 ? '，' + skipped + ' 张退款或交易关闭的单按规矩没入' : '')
                                + (unticked > 0 ? '，' + unticked + ' 张没勾选、没导' : '')
                                + ((done + already) < wanted.length ? '，其余见每行的原因' : '') + '。';
                        }
                        importButton.className = importButton.className.replace(/\s*\bbusy\b/g, '');
                        // the new receipts must show up in the list above; that list may be taller or
                        // shorter afterwards, so keep the checklist the person is reading in place
                        var anchorBefore = batchHint ? batchHint.getBoundingClientRect().top : 0;
                        fetch(location.href, { credentials: 'same-origin' })
                            .then(function (answer) { return answer.text(); })
                            .then(function (html) {
                                var fresh = new DOMParser().parseFromString(html, 'text/html')
                                    .getElementById('receiptListBlock');
                                var current = document.getElementById('receiptListBlock');
                                if (fresh && current) { current.innerHTML = fresh.innerHTML; }
                                if (batchHint) {
                                    window.scrollBy(0, batchHint.getBoundingClientRect().top - anchorBefore);
                                    /* the browser usually holds the anchor itself; line it up again if
                                       the list above grew enough to slide it under the nav */
                                    if (window.jumpUnderNav) { window.jumpUnderNav(batchHint); }
                                }
                            });
                    })
                    .catch(function (problem) {
                        importButton.className = importButton.className.replace(/\s*\bbusy\b/g, '');
                        if (problem && problem.message === 'login') {
                            return;
                        }
                        if (batchHint) {
                            batchHint.className = 'error';
                            batchHint.textContent = '导入请求失败了，刷新页面看看已经进去了几张。';
                        }
                    });
            });
        }
        /* the table is the only result now, so there is no form filling to clean up */
    }());
    </script>
</fieldset>

<fieldset id="excelBlock">
    <legend>从淘宝导出的「订单数据」Excel 一次导入（一张单一张到货单）</legend>
    <form method="post" action="/mfg/control/orderExcel" enctype="multipart/form-data" id="excelForm">
        <p id="excelTools">
            文件 <input type="file" id="excelFile" name="file" accept=".xlsx"/>
            <button type="submit" id="excelImport" data-once="Y">导入 Excel</button>
            <span id="excelHint" class="hint">淘宝「已买到的宝贝 → 导出」得到的 xlsx（1-10 页）；
                也可以直接 <kbd>Ctrl+V</kbd> 粘贴这个文件（粘完直接按回车就开始导入），或者把它拖到这个框里；
                料号取「型号款式」，没有就用商品名称；到货日用「订单提交时间」那天。</span>
        </p>
    </form>
    <div id="excelResult" hidden="hidden">
        <table class="inner" id="excelNoteTable">
            <tr><th>订单号</th><th>为什么没入库</th></tr>
            <tbody id="excelNoteRows"></tbody>
        </table>
    </div>
    <#if (parameters.excelImported)?has_content>
        <p class="ok">上次导入：写入 ${parameters.excelImported} 张单（${(parameters.excelLines)!'0'} 行），
            跳过 ${(parameters.excelSkipped)!'0'} 张，失败 ${(parameters.excelFailed)!'0'} 张。</p>
    </#if>
</fieldset>
<script>
(function () {
    var form = document.getElementById('excelForm');
    if (!form) { return; }
    var block = document.getElementById('excelBlock');
    var tools = document.getElementById('excelTools');
    var fileField = document.getElementById('excelFile');
    var hint = document.getElementById('excelHint');
    var button = document.getElementById('excelImport');
    var result = document.getElementById('excelResult');
    var rows = document.getElementById('excelNoteRows');
    function say(text, style) {
        hint.className = style || 'hint';
        hint.textContent = text;
    }
    /* the workbook may come from the picker, from Ctrl+V or from a drop; all three end up as the
       file of the input, which the form then sends exactly as before (Step 114) */
    var chosen = null;
    function workbookish(fileLike) {
        var name = (fileLike && fileLike.name ? fileLike.name : '').toLowerCase();
        var type = (fileLike && fileLike.type ? fileLike.type : '').toLowerCase();
        return name.slice(-5) === '.xlsx' || type.indexOf('spreadsheetml') >= 0
            || type === 'application/zip' || type === 'application/x-zip-compressed';
    }
    function take(fileLike, source) {
        if (!workbookish(fileLike)) { return false; }
        chosen = fileLike;
        try {
            var carrier = new DataTransfer();
            carrier.items.add(fileLike);
            fileField.files = carrier.files;
        } catch (e) {
            // an older browser refuses a scripted FileList, the form uses `chosen` anyway
        }
        say(source + '：' + (fileLike.name || 'xlsx') + '，点「导入 Excel」（或者直接按回车）', 'ok');
        /* a bare Enter now imports this workbook, wherever the focus is (js/enter.js, Step 186) */
        if (window.mfgAskEnter) { window.mfgAskEnter('excel', button, importIt); }
        return true;
    }
    /* the same thing the button does: the submit event is what starts the ajax import below */
    function importIt() {
        if (form.requestSubmit) {
            form.requestSubmit(button);
        } else {
            button.click();
        }
    }
    function focusImport() {
        try {
            button.focus({ preventScroll: true });
        } catch (e) {
            try { button.focus(); } catch (again) { /* an old browser: js/enter.js does the key */ }
        }
    }
    /* a pasted screenshot belongs to the scanner above, so only a workbook is taken here */
    function pastedFile(event) {
        var data = event.clipboardData;
        if (!data) { return null; }
        var files = data.files || [];
        for (var i = 0; i < files.length; i++) {
            if (workbookish(files[i])) { return files[i]; }
        }
        var items = data.items || [];
        for (var j = 0; j < items.length; j++) {
            if (items[j].kind !== 'file') { continue; }
            var got = items[j].getAsFile();
            if (got && workbookish(got)) { return got; }
        }
        return null;
    }
    document.addEventListener('paste', function (event) {
        var workbook = pastedFile(event);
        if (!workbook) { return; }
        event.preventDefault();
        if (!take(workbook, '已粘贴文件')) { return; }
        /* same rule as the screenshot block: line the file box up under the nav, even when the
           block below it carries a long list of orders that could not be booked in (Step 115) */
        if (window.jumpUnderNav) { window.jumpUnderNav(tools || block); }
        else if (block && block.scrollIntoView) { block.scrollIntoView(); }
        /* the import button takes the focus, so the next Enter starts the import natively */
        focusImport();
    });
    if (block) {
        block.addEventListener('dragover', function (event) {
            event.preventDefault();
            block.classList.add('drop');
        });
        block.addEventListener('dragleave', function () { block.classList.remove('drop'); });
        block.addEventListener('drop', function (event) {
            event.preventDefault();
            block.classList.remove('drop');
            var dropped = (event.dataTransfer && event.dataTransfer.files) || [];
            if (!dropped.length) { return; }
            if (!take(dropped[0], '已拖入文件')) {
                say('只认淘宝导出的 xlsx（' + (dropped[0].name || '这个文件') + ' 不是）；'
                    + '截图请拖到上面的识别框', 'error');
                return;
            }
            focusImport();
        });
    }
    form.addEventListener('submit', function (event) {
        if (!window.FormData || !window.fetch) { return; }
        event.preventDefault();
        /* the import is running now: Enter must not send the same workbook a second time */
        if (window.mfgEnterDone) { window.mfgEnterDone('excel'); }
        var data = new FormData(form);
        if (chosen && !(fileField.files && fileField.files.length)) {
            try { data.set('file', chosen, chosen.name || 'orders.xlsx'); }
            catch (e) { data.append('file', chosen); }
        }
        data.append('ajax', 'Y');
        say('正在读文件，一张单一张到货单，请稍等…', 'hint');
        fetch('/mfg/control/orderExcel', { method: 'POST', body: data, credentials: 'same-origin' })
            .then(jsonOrLogin)
            .then(function (answer) {
                say(answer.message || (answer.ok ? '导入完成' : '没有导入'), answer.ok ? 'ok' : 'error');
                while (rows.firstChild) { rows.removeChild(rows.firstChild); }
                (answer.notes || []).forEach(function (note) {
                    var tr = document.createElement('tr');
                    tr.setAttribute('data-excel-note', note.orderNo || '');
                    var first = document.createElement('td');
                    first.textContent = note.orderNo || '';
                    var second = document.createElement('td');
                    second.textContent = note.message || '';
                    tr.appendChild(first);
                    tr.appendChild(second);
                    rows.appendChild(tr);
                });
                if (result) { result.hidden = !(answer.notes && answer.notes.length); }
                if (answer.imported > 0) {
                    /* the list below is re-read so the receipts just written show up without a reload;
                       that list is above this block, so it moves the file box and the note table -
                       keep the line the person is reading where it is */
                    var anchorBefore = hint ? hint.getBoundingClientRect().top : 0;
                    fetch(location.href).then(function (a) { return a.text(); }).then(function (html) {
                        var fresh = new DOMParser().parseFromString(html, 'text/html')
                            .getElementById('receiptListBlock');
                        var current = document.getElementById('receiptListBlock');
                        if (fresh && current) { current.innerHTML = fresh.innerHTML; }
                        if (hint) {
                            window.scrollBy(0, hint.getBoundingClientRect().top - anchorBefore);
                            /* the browser usually holds the anchor itself; line it up again if the
                               list above grew enough to slide it under the nav */
                            if (window.jumpUnderNav) { window.jumpUnderNav(hint); }
                        }
                    }).catch(function () {});
                }
            })
            .catch(function (problem) {
                if (problem && problem.message === 'login') { return; }
                form.submit();
            });
    });
}());
</script>

<fieldset id="refundedBlock">
    <legend>退款 / 关闭的单（登记后这些订单号不再入库）</legend>
    <form method="post" action="/mfg/control/refundedOrderSave" class="inline">
        <#-- the reader is working in this block, far below the order blocks: come back to it, and
             keep the list he filtered (a bare `receipts` threw both away) -->
        <input type="hidden" name="backTo" value="refundedBlock"/>
        <input type="hidden" name="search" value="${(lr.search)!''}"/>
        <input type="hidden" name="page" value="${(lr.page)!'1'}"/>
        <input type="hidden" name="pageSize" value="${(lr.pageSize)!'20'}"/>
        <p>
            订单号 <input type="text" name="orderNo" size="22" placeholder="淘宝订单号"/>
            店铺 <input type="text" name="shop" size="16" placeholder="可空"/>
            备注 <input type="text" name="note" size="24" placeholder="可空，比如“截图写退款成功”"/>
            <input type="submit" value="登记"/>
        </p>
    </form>
    <p class="hint">识图认出「退款成功 / 已关闭」时，那张单只是这一次不入库，不会自动登记到这里；
        确实退了的就手工登记一行。
        钱退回来了、料一般也没留下——真入了库就是凭空多出一批货，所以这个号一登记就再也建不了单。</p>
    <#if refundedOrders?has_content>
        <table id="refundedTable">
            <tr><th>订单号</th><th>店铺</th><th>登记时间</th><th>备注</th><th>操作</th></tr>
            <#list refundedOrders as r>
                <tr data-refunded-order="${r.orderNo!}">
                    <td>${r.orderNo!}</td>
                    <td>${r.shop!}</td>
                    <td><#if r.recordedDate??>${r.recordedDate?string("yyyy-MM-dd HH:mm")}</#if></td>
                    <td>${r.note!}</td>
                    <td>
                        <form method="post" action="/mfg/control/refundedOrderDelete" class="inline">
                            <input type="hidden" name="orderNo" value="${r.orderNo!}"/>
                            <input type="hidden" name="backTo" value="refundedBlock"/>
                            <input type="hidden" name="search" value="${(lr.search)!''}"/>
                            <input type="hidden" name="page" value="${(lr.page)!'1'}"/>
                            <input type="hidden" name="pageSize" value="${(lr.pageSize)!'20'}"/>
                            <input type="submit" value="撤掉标记"/>
                        </form>
                    </td>
                </tr>
            </#list>
        </table>
    <#else>
        <p class="hint">还没有登记过退款单。</p>
    </#if>
</fieldset>

<fieldset>
    <legend>新建到货单</legend>
    <form method="post" action="/mfg/control/receiptSave">
        <p>
            供应商 <input type="text" name="supplierName" size="18" placeholder="淘宝店铺"/>
            店铺订单号 <input type="text" name="supplierOrderNo" size="20" placeholder="淘宝订单号（可空）"/>
            到货日 <input type="date" name="receiptDate" title="留空就是今天"/>
            运费 <input class="narrow" type="text" name="freightAmount" value="0" title="整单运费，记期间费用"/>
            优惠 <input class="narrow" type="text" name="discountAmount" value="0" title="整单优惠（红包 / 满减），可空"/>
            备注 <input type="text" name="note" size="20"/>
            <input type="submit" value="建单"/>
        </p>
    </form>
</fieldset>

<#if (parameters.voidedReceipt)?has_content>
    <p class="ok">已作废到货单 ${parameters.voidedReceipt}：它不再算进采购支出，批次重新变回可选；单据本身留着可查。
        批次与库存没有变动（要冲库存请到「库存 → 流水」按报废处理）。</p>
</#if>

<#if receipt.receiptId??>
    <#assign receiptVoid = ((receipt.statusId)!'MFG_RCPT_ACTIVE') == 'MFG_RCPT_VOID'>
    <h2 id="receiptDetail">到货单 ${receipt.receiptId}（${(rd.lineCount)!0} 行）<#if receiptVoid><span class="error">已作废</span></#if></h2>
    <#if (receipt.sourceScanId)?has_content>
        <p class="hint" data-receipt-scan="${receipt.sourceScanId}">这张单是识图建的，原图：
            <a href="/mfg/control/attachment?ownerTypeId=MFG_ATT_ORDER_SCAN&amp;ownerId=${receipt.sourceScanId?url}"
               target="_blank" rel="noopener">打开截图</a>
            <span>（${receipt.sourceScanId}，同一次识别里读出的其它单也能从这张图对上）</span></p>
    </#if>
    <#if receiptVoid>
        <p class="error">
            这张单已作废<#if receipt.voidedDate??>（${receipt.voidedDate?string("yyyy-MM-dd HH:mm")}<#if (receipt.voidedByUserLoginId)?has_content>，${receipt.voidedByUserLoginId}</#if><#if (receipt.voidReason)?has_content>，原因：${receipt.voidReason}</#if>）</#if>：
            不算采购支出，也不占批次；单据留着可查。
        </p>
        <p>
            <form method="post" action="/mfg/control/receiptRestore" class="inline" id="receiptRestoreForm">
                <input type="hidden" name="receiptId" value="${receipt.receiptId}"/>
                <input type="submit" class="secondary" value="恢复这张单"
                    onclick="return confirm('把到货单 ${receipt.receiptId} 恢复成有效？它会重新算进采购支出，并占住它的批次。')"/>
            </form>
            <span class="hint">作废作错了就恢复；恢复后又能编辑了。</span>
        </p>
    <#else>
        <p>
            <form method="post" action="/mfg/control/receiptVoid" class="inline" id="receiptVoidForm">
                <input type="hidden" name="receiptId" value="${receipt.receiptId}"/>
                原因 <input class="narrow" type="text" name="voidReason" value="建错了" size="14"
                    title="会记在单据上，例如：建错了 / 重复建单 / 供应商取消"/>
                <input type="submit" class="secondary" value="作废这张到货单"
                    onclick="return confirm('作废到货单 ${receipt.receiptId}？\n\n单据与 ${(rd.lineCount)!0} 行明细都留着可查，但不再算进采购支出，批次也不再占着（可以重新挂到别的单上）。\n批次、库存和流水完全不动。')"/>
            </form>
            <span class="hint">这张单建错了就作废：单据留痕、不算钱、批次放开；料和库存都不动。</span>
        </p>
    </#if>
    <#if receiptVoid>
        <p class="hint">作废的单不能再改：要改先点上面的「恢复这张单」。下面是它当时记下的内容。</p>
        <table id="receiptLinesVoid">
            <tr><th>供应商</th><th>店铺订单号</th><th>到货日</th><th class="num">运费</th><th class="num">优惠</th></tr>
            <tr>
                <td>${receipt.supplierName!}</td>
                <td>${receipt.supplierOrderNo!}</td>
                <td><#if receipt.receiptDate??>${receipt.receiptDate?string("yyyy-MM-dd")}</#if></td>
                <td class="num">${((receipt.freightAmount)!0)?string("0.00")}</td>
                <td class="num">${((receipt.discountAmount)!0)?string("0.00")}</td>
            </tr>
        </table>
        <#if lines?has_content>
            <table id="receiptLines">
                <tr><th class="num">行号</th><th>批次</th><th>料号</th><th>名称</th>
                    <th class="num">数量</th><th class="num">单价</th><th class="num">货款</th></tr>
                <#list lines as l>
                    <tr data-line-seq="${l.lineSeq}">
                        <td class="num">${(l.lineSeq)?string("0")}</td>
                        <td>${l.lotId!}</td>
                        <td>${l.componentCode!}</td>
                        <td>${l.componentName!}</td>
                        <td class="num">${((l.qty)!0)?string("0.##")}</td>
                        <td class="num">${((l.unitPriceExact)!0)?string("0.0000")}</td>
                        <td class="num">${((l.goodsAmount)!0)?string("0.00")}</td>
                    </tr>
                </#list>
            </table>
        <#else>
            <p class="hint">这张单当时没有挂批次。</p>
        </#if>
    <#else>
    <form method="post" action="/mfg/control/receiptSave" id="receiptSaveForm">
        <input type="hidden" name="receiptId" value="${receipt.receiptId}"/>
        <p>
            供应商 <input type="text" name="supplierName" size="18" value="${receipt.supplierName!''}"/>
            店铺订单号 <input type="text" name="supplierOrderNo" size="20" value="${receipt.supplierOrderNo!''}"/>
            到货日 <input type="date" name="receiptDate" value="<#if receipt.receiptDate??>${receipt.receiptDate?string("yyyy-MM-dd")}</#if>"/>
            运费 <input class="narrow" type="text" name="freightAmount" value="${((receipt.freightAmount)!0)?string("0.00")}"
                title="整单运费，记期间费用"/>
            优惠 <input class="narrow" type="text" name="discountAmount" value="${((receipt.discountAmount)!0)?string("0.00")}"
                title="整单优惠（红包 / 优惠券 / 满减）：实付 = 货款 + 运费 − 优惠"/>
            备注 <input type="text" name="note" size="20" value="${receipt.note!''}"/>
            <input type="submit" value="保存单据"/>
            <span id="saveHint" class="hint">改了哪项就点一下保存，页面不会刷新</span>
        </p>
    </form>
    <script>
    /* saves the head of the receipt without reloading the page; the plain form post stays as the
       fallback for a browser without fetch, and the fields keep what was just typed */
    (function () {
        var form = document.getElementById('receiptSaveForm');
        var hint = document.getElementById('saveHint');
        if (!form || !hint || !window.fetch || !window.FormData || !window.URLSearchParams) {
            return;
        }
        form.addEventListener('submit', function (event) {
            event.preventDefault();
            var body = new URLSearchParams(new FormData(form));
            hint.className = 'hint';
            hint.textContent = '正在保存…';
            fetch('/mfg/control/receiptSaveJson', {
                method: 'POST',
                body: body,
                credentials: 'same-origin',
                headers: { 'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8' }
            })
                .then(function (answer) { return answer.json(); })
                .then(function (data) {
                    hint.className = data.ok ? 'ok' : 'error';
                    hint.textContent = data.message || (data.ok ? '已保存' : '保存失败');
                })
                .catch(function () {
                    /* the script route did not answer: send the plain form so nothing is lost */
                    form.submit();
                });
        });
    }());
    </script>

    <#if lines?has_content>
        <table id="receiptLines">
            <tr><th class="num">行号</th><th>批次</th><th>料号</th><th>名称</th>
                <th class="num">数量</th><th class="num">单价</th><th class="num">货款</th><th>操作</th></tr>
            <#list lines as l>
                <tr data-line-seq="${l.lineSeq}">
                    <td class="num">${(l.lineSeq)?string("0")}</td>
                    <td><a href="/mfg/control/materials?componentCode=${(l.componentCodeUrl)!''}">${l.lotId!}</a></td>
                    <td>${l.componentCode!}</td>
                    <td>${l.componentName!}<#if (l.scanShotId)?has_content>
                        <img class="shot" data-line-shot="${l.scanShotId}" alt="订单截图里的商品图"
                             src="/mfg/control/attachment?ownerTypeId=MFG_ATT_ORDER_SCAN&amp;ownerId=${l.scanShotId?url}&amp;thumb=1"/></#if></td>
                    <td class="num">${((l.qty)!0)?string("0.##")}</td>
                    <td class="num" title="单价 = 实付金额 ÷ 数量">${((l.unitPriceExact)!0)?string("0.0000")}</td>
                    <td class="num" data-amount="${((l.goodsAmount)!0)}">${((l.goodsAmount)!0)?string("0.00")}</td>
                    <td>
                        <form method="post" action="/mfg/control/receiptLineSave" class="inline">
                            <input type="hidden" name="receiptId" value="${receipt.receiptId}"/>
                            <input type="hidden" name="lineSeq" value="${l.lineSeq}"/>
                            <input type="hidden" name="delete" value="Y"/>
                            <input type="submit" value="移出此单"/>
                        </form>
                    </td>
                </tr>
            </#list>
        </table>
    <#else>
        <p class="hint">这张单还没有挂批次，在下面选一个这次到货的批次。</p>
    </#if>

    <fieldset>
        <legend>挂一个到货批次到这张单</legend>
        <#if freeLots?has_content>
            <form method="post" action="/mfg/control/receiptLineSave">
                <input type="hidden" name="receiptId" value="${receipt.receiptId}"/>
                <p>
                    批次
                    <select name="lotId" class="compact">
                        <#list freeLots as f>
                            <option value="${f.lotId}">${f.lotId} · ${f.componentCode!''} · ${((f.receivedQty)!0)?string("0.##")} 个 @ ${((f.unitPrice)!0)?string("0.000")}</option>
                        </#list>
                    </select>
                    数量 <input class="narrow" type="text" name="qty" placeholder="默认批次数量"/>
                    单价 <input class="narrow" type="text" name="unitPrice" placeholder="默认批次单价"/>
                    <input type="submit" value="挂到本单"/>
                </p>
            </form>
        <#else>
            <p class="hint">所有元件批次都已经挂在到货单上了。新的到货批次在「物料批次」页建。</p>
        </#if>
    </fieldset>
    </#if>
    <script>
    /* opening a receipt from the list (or after voiding / saving) lands on the long list page first:
       bring the receipt itself into view. The offset keeps its heading below the sticky navigation
       bar; it runs after the page has loaded, because a browser first jumps to the #receiptDetail
       fragment itself and an old cached stylesheet carries no scroll-margin to correct that jump.
       The arithmetic lives in /mfg/js/jump.js, shared with the paste jumps (Step 115) */
    (function () {
        function jumpToReceipt() {
            var detail = document.getElementById('receiptDetail');
            if (detail && window.jumpUnderNav) { window.jumpUnderNav(detail); }
        }
        if (document.readyState === 'complete') {
            jumpToReceipt();
        } else {
            window.addEventListener('load', jumpToReceipt);
        }
    }());
    </script>
</#if>
