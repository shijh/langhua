<#ftl encoding="UTF-8">
<#import "pager.ftl" as pg>
<#import "reason.ftl" as rs>
<#setting url_escaping_charset="UTF-8">
<#--
  出入库流水：一条一笔，带该批次的结存余额；可按料号 / 批次 / 类型 / 原因 / 日期过滤。
  数据：ledger.rows（lotId / seqId / componentCode / componentName / movementTypeId / reasonEnumId /
        quantityDiff / balanceQty / unitCost / workOrderId / physicalInventoryId /
        referenceNo / operatorName / effectiveDate / note）
-->
<#assign lr = (ledger)!{}>
<#assign rows = (lr.rows)![]>
<#assign typeId = (lr.movementTypeId)!''>
<#assign reasonId = (lr.reasonEnumId)!''>
<#assign kindId = (lr.kind)!''>
<#assign errList = (errorMessageList)![]>

<#function moveLabel id>
    <#if (id!'') == 'MFG_MOVE_RECEIPT'><#return '到货入库'>
    <#elseif (id!'') == 'MFG_MOVE_ISSUE'><#return '发料'>
    <#elseif (id!'') == 'MFG_MOVE_RETURN'><#return '退料'>
    <#elseif (id!'') == 'MFG_MOVE_SCRAP'><#return '报废'>
    <#elseif (id!'') == 'MFG_MOVE_COUNT'><#return '盘盈亏'>
    <#elseif (id!'') == 'MFG_MOVE_ADJUST'><#return '调整'>
    <#elseif (id!'') == 'MFG_MOVE_TRANSFER'><#return '移库'>
    <#elseif (id!'') == 'MFG_MOVE_RESERVE'><#return '预留'>
    <#elseif (id!'') == 'MFG_MOVE_RELEASE'><#return '释放预留'>
    <#else><#return '${id!}'>
    </#if>
</#function>

<#-- 原因用的是 OFBiz 自带的 IID_REASON 清单（Inventory Item Detail Reason），id 与 OFBiz 一致；
     中文名在 reason.ftl 里，盘点页也 import 那一份 -->

<#-- 选了原因就把类型拨过去：出库的那几个是报废，找到 / 供方少发 是补入库（脚本在表单下面同步 data-type） -->

<h1>出入库流水</h1>

<#if errList?has_content>
    <p class="error"><#list errList as msg>${msg}<#if msg_has_next><br/></#if></#list></p>
</#if>

<form method="get" action="/mfg/control/stockMoves">
    关键词 <input type="text" name="search" size="18" value="${(lr.search)!''}" placeholder="单号 / 料号 / 批次 / 备注"/>
    料号 <input type="text" name="componentCode" size="14" value="${(lr.componentCode)!''}"/>
    批次 <input type="text" name="lotId" size="16" value="${(lr.lotId)!''}"/>
    类别
    <select name="kind">
        <option value=""<#if kindId == ''> selected="selected"</#if>>全部</option>
        <option value="MFG_LOT_COMPONENT"<#if kindId == 'MFG_LOT_COMPONENT'> selected="selected"</#if>>元件</option>
        <option value="MFG_LOT_PRODUCT"<#if kindId == 'MFG_LOT_PRODUCT'> selected="selected"</#if>>成品</option>
    </select>
    类型
    <select name="movementTypeId">
        <option value="">全部</option>
        <option value="MFG_MOVE_RECEIPT"<#if typeId == 'MFG_MOVE_RECEIPT'> selected="selected"</#if>>到货入库</option>
        <option value="MFG_MOVE_ISSUE"<#if typeId == 'MFG_MOVE_ISSUE'> selected="selected"</#if>>发料</option>
        <option value="MFG_MOVE_RETURN"<#if typeId == 'MFG_MOVE_RETURN'> selected="selected"</#if>>退料</option>
        <option value="MFG_MOVE_SCRAP"<#if typeId == 'MFG_MOVE_SCRAP'> selected="selected"</#if>>报废</option>
        <option value="MFG_MOVE_COUNT"<#if typeId == 'MFG_MOVE_COUNT'> selected="selected"</#if>>盘盈亏</option>
        <option value="MFG_MOVE_ADJUST"<#if typeId == 'MFG_MOVE_ADJUST'> selected="selected"</#if>>调整</option>
        <option value="MFG_MOVE_TRANSFER"<#if typeId == 'MFG_MOVE_TRANSFER'> selected="selected"</#if>>移库</option>
        <option value="MFG_MOVE_RESERVE"<#if typeId == 'MFG_MOVE_RESERVE'> selected="selected"</#if>>预留</option>
        <option value="MFG_MOVE_RELEASE"<#if typeId == 'MFG_MOVE_RELEASE'> selected="selected"</#if>>释放预留</option>
    </select>
    原因
    <select name="reasonEnumId">
        <option value="">全部</option>
        <option value="VAR_LOST"<#if reasonId == 'VAR_LOST'> selected="selected"</#if>>丢失</option>
        <option value="VAR_STOLEN"<#if reasonId == 'VAR_STOLEN'> selected="selected"</#if>>被盗</option>
        <option value="VAR_FOUND"<#if reasonId == 'VAR_FOUND'> selected="selected"</#if>>找到（盘盈）</option>
        <option value="VAR_DAMAGED"<#if reasonId == 'VAR_DAMAGED'> selected="selected"</#if>>损坏</option>
        <option value="VAR_SAMPLE"<#if reasonId == 'VAR_SAMPLE'> selected="selected"</#if>>样品 / 赠送</option>
        <option value="VAR_INTEGR"<#if reasonId == 'VAR_INTEGR'> selected="selected"</#if>>生产领用（组装）</option>
        <option value="VAR_MISSHIP_ORDERED"<#if reasonId == 'VAR_MISSHIP_ORDERED'> selected="selected"</#if>>供方少发（应到）</option>
        <option value="VAR_MISSHIP_SHIPPED"<#if reasonId == 'VAR_MISSHIP_SHIPPED'> selected="selected"</#if>>我方多发（已发）</option>
    </select>
    起 <input type="text" name="fromDate" size="10" value="<#if lr.fromDate??>${lr.fromDate?string("yyyy-MM-dd")}</#if>" placeholder="yyyy-mm-dd"/>
    止 <input type="text" name="toDate" size="10" value="<#if lr.toDate??>${lr.toDate?string("yyyy-MM-dd")}</#if>" placeholder="yyyy-mm-dd"/>
    <input type="submit" value="查询"/>
    <a href="/mfg/control/stock">返回结存</a>
</form>

<#-- a keyword that is a document number: say what it is and how to open the document itself, so the
     two pages point at each other instead of one bouncing into the other (Step 244) -->
<#if ((lr.search)!'')?starts_with("OUT-")>
    <p class="hint" id="ledgerDocument">搜的是出库单号：<a href="/mfg/control/outbound?outboundId=${lr.search?url}">打开出库单 ${lr.search}</a>（看这张单本身），下面才是它记的流水。</p>
<#elseif ((lr.search)!'')?starts_with("PR-")>
    <p class="hint" id="ledgerDocument">搜的是到货单号：<a href="/mfg/control/receipts?receiptId=${lr.search?url}">打开到货单 ${lr.search}</a>（看这张单本身），下面才是它记的流水。</p>
</#if>

<#if rows?has_content>
    <table id="ledgerTable">
        <tr>
            <th>时间</th><th>料号</th><th>批次</th><th>类别</th><th>库位</th><th class="num">序号</th><th>类型</th><th>原因</th>
            <th class="num">数量</th><th class="num">结存</th><th class="num">单价</th>
            <th>工单 / 单据</th><th>操作人</th><th>备注</th>
        </tr>
        <#list rows as row>
            <tr>
                <td><#if row.effectiveDate??>${row.effectiveDate?string("MM-dd HH:mm")}</#if></td>
                <td>${row.componentCode!}<#if (row.scanShotId!'')?has_content>
                    <img class="shot" data-part-shot="${row.scanShotId}" alt=""
                         src="/mfg/control/attachment?ownerTypeId=MFG_ATT_ORDER_SCAN&amp;ownerId=${row.scanShotId?url}&amp;thumb=1"/></#if></td>
                <td><a href="/mfg/control/stockMoves?lotId=${row.lotId?url}">${row.lotId}</a></td>
                <td><#if (row.lotKindId!'') == 'MFG_LOT_PRODUCT'>成品<#else>元件</#if></td>
                <td><#if row.locationId??>${row.locationId}<#else><span class="hint">—</span></#if></td>
                <td class="num">${row.seqId?string("0")}</td>
                <td><#if (row.movementTypeId!'') == 'MFG_MOVE_ISSUE' || (row.movementTypeId!'') == 'MFG_MOVE_SCRAP'><span class="error">${moveLabel(row.movementTypeId)}</span><#elseif (row.movementTypeId!'') == 'MFG_MOVE_RECEIPT'><span class="ok">${moveLabel(row.movementTypeId)}</span><#else>${moveLabel(row.movementTypeId)}</#if></td>
                <td data-reason="${(row.reasonEnumId)!''}"><#if ((row.reasonEnumId)!'') != ''>${rs.label(row.reasonEnumId)}<#else><span class="hint">—</span></#if></td>
                <td class="num"><#if ((row.displayQty)!0) lt 0><span class="error">${row.displayQty?string("0.##")}</span><#else><span class="ok">+${row.displayQty?string("0.##")}</span></#if></td>
                <td class="num">${row.balanceQty?string("0.##")}</td>
                <td class="num"><#if row.unitCost??>${row.unitCost?string("0.0000")}<#else><span class="hint">—</span></#if></td>
                <td><#if row.workOrderId??><a href="/mfg/control/workOrder?workOrderId=${row.workOrderId?url}">${row.workOrderId}</a></#if><#if row.physicalInventoryId??>${row.physicalInventoryId}</#if><#if row.referenceNo??> ${row.referenceNo}</#if></td>
                <td>${row.operatorName!}</td>
                <td>${row.note!}</td>
            </tr>
        </#list>
    </table>
    <@pg.pager action="/mfg/control/stockMoves" query=('search=' + ((lr.search)!'')?url + '&' + 'componentCode=' + ((lr.componentCode)!'')?url + '&' + 'lotId=' + ((lr.lotId)!'')?url + '&' + 'movementTypeId=' + typeId?url + '&' + 'reasonEnumId=' + reasonId?url)
    page=(lr.page)!1 pageCount=(lr.pageCount)!1 total=(lr.totalCount)!0 unit="条" pageSize=(lr.pageSize)!20/>
<#else>
    <p class="hint"><#if ((lr.search)!'') != ''>没有匹配「${lr.search}」的流水：换一个单号、料号或批次试试。
        <#if ((lr.search)!'')?starts_with("OUT-") || ((lr.search)!'')?starts_with("PR-")>草稿、已作废的单本来就没有流水（单上的料从没动过货架）。</#if>
        <#else>没有符合条件的流水。入库（建批次）会自动记一笔到货；发料、退料、报废、盘点各记一笔，结存等于这些数之和。</#if></p>
</#if>

<#if (lr.componentCode!'') != '' || (lr.lotId!'') != ''>
    <fieldset>
        <legend>手工登一笔（报废 / 退料 / 调整）</legend>
        <form method="post" action="/mfg/control/inventoryMove" id="moveForm">
            <input type="hidden" name="componentCode" id="moveComponent" value="${(lr.componentCode)!''}"/>
            <p>
                批次 <input type="text" name="lotId" size="16" value="${(lr.lotId)!''}" placeholder="LOT-yyMMdd-NN"/>
                原因
                <select name="reasonEnumId" id="reasonField" title="为什么数量变了：丢的 / 坏的 / 多出来的">
                    <option value="" data-type="">（不填）</option>
                    <option value="VAR_LOST" data-type="MFG_MOVE_SCRAP">丢失</option>
                    <option value="VAR_STOLEN" data-type="MFG_MOVE_SCRAP">被盗</option>
                    <option value="VAR_DAMAGED" data-type="MFG_MOVE_SCRAP">损坏</option>
                    <option value="VAR_SAMPLE" data-type="MFG_MOVE_SCRAP">样品 / 赠送</option>
                    <option value="VAR_MISSHIP_SHIPPED" data-type="MFG_MOVE_SCRAP">我方多发（已发）</option>
                    <option value="VAR_INTEGR" data-type="MFG_MOVE_ISSUE">生产领用（组装）</option>
                    <option value="VAR_FOUND" data-type="MFG_MOVE_RECEIPT">找到（盘盈）</option>
                    <option value="VAR_MISSHIP_ORDERED" data-type="MFG_MOVE_RECEIPT">供方少发（应到）</option>
                </select>
                类型
                <select name="movementTypeId" id="typeField">
                    <option value="MFG_MOVE_SCRAP">报废</option>
                    <option value="MFG_MOVE_RETURN">退料（可填工单）</option>
                    <option value="MFG_MOVE_RECEIPT">补入库</option>
                    <option value="MFG_MOVE_ADJUST">调整（可填负数）</option>
                </select>
                数量 <input type="text" name="qty" id="moveQty" size="8"/><#-- 按克计量：点「称」连蓝牙秤，稳定后把克数填进这一格（Step 319） --><button
                        type="button" class="secondary" data-weigh-target="moveQty" data-part-from="moveComponent"
                        title="用蓝牙称重：读数稳定 1.5 秒后把克数填进数量">称</button>
                工单 <input type="text" name="workOrderId" size="14" placeholder="退料时填"/>
                单号 <input type="text" name="referenceNo" size="12"/>
                操作人 <input type="text" name="operatorName" size="8"/>
                备注 <input type="text" name="note" size="24"/>
                <input type="submit" value="登记"/>
            </p>
            <p class="hint" id="reasonHint">选了原因，类型会跟着改：丢失 / 被盗 / 损坏 / 样品 / 多发 → 报废；生产领用 → 发料；找到 / 供方少发 → 补入库。原因来自 OFBiz 自带的库存原因清单（IID_REASON），以后与标准 OFBiz 对账也是同一套编号。</p>
        </form>
        <script>
        /* the reason decides the direction: picking "lost" must not be booked as a receipt */
        (function () {
            var reason = document.getElementById('reasonField');
            var type = document.getElementById('typeField');
            if (!reason || !type) {
                return;
            }
            reason.addEventListener('change', function () {
                var chosen = reason.options[reason.selectedIndex];
                var wanted = chosen ? (chosen.getAttribute('data-type') || '') : '';
                if (wanted) {
                    type.value = wanted;
                }
            });
        }());
        </script>
        <p class="hint" id="moveWeighHint" data-weigh-hint="1">
            <span id="moveWeighText">按重量计量的料，点「称」用蓝牙秤读重量：读数稳定 1.5 秒后才采用，
            把克数填进上面的数量。需要 Chrome / Edge，地址是 <code>http://localhost:端口</code>。</span>
            <button type="button" class="secondary" id="moveWeighAll" data-weigh-all="1" hidden>列出全部蓝牙设备</button>
        </p>
        <#-- 称重（Step 319）：接线全在 js/scale.js 的 weighButtons() 里 -->
        <script src="/mfg/js/bleprobe.js?v=3"></script>
        <script src="/mfg/js/scale.js?v=3"></script>
        <script>
        (function () {
            var scale = window.mfgScale;
            if (!scale) { return; }
            scale.weighButtons({ hint: 'moveWeighHint', text: 'moveWeighText', all: 'moveWeighAll',
                done: '点「登记」才写进流水' });
        }());
        </script>
    </fieldset>
</#if>
