<#ftl encoding="UTF-8">
<#import "pager.ftl" as pg>
<#setting url_escaping_charset="UTF-8">
<#--
  Delivery orders: shipping units to customers, which also starts the warranty.
  Data: deliveryList.deliveries, deliveryDetail.delivery, deliveryDetail.units
-->
<#assign dl = (deliveryList)!{}>
<#assign deliveries = (dl.deliveries)![]>
<#assign det = (deliveryDetail)!{}>
<#assign delivery = (det.delivery)!{}>
<#assign units = (det.units)![]>
<#assign atts = ((attachmentResult).attachments)![]>
<#assign errList = (errorMessageList)![]>

<h1>出货单</h1>

<#if errList?has_content>
    <p class="error"><#list errList as msg>${msg}<#if msg_has_next><br/></#if></#list></p>
</#if>

<fieldset>
    <legend>新建出货单</legend>
    <form method="post" action="/mfg/control/deliverySave">
        <p>
            客户 <input type="text" name="customerName" size="18" required="required"/>
            客户订单号 <input type="text" name="customerPo" size="12" placeholder="可选"/>
            出货日期 <input type="text" name="deliveryDate" size="10" placeholder="yyyy-MM-dd"/>
            快递 <input type="text" name="carrier" size="8" value="顺丰"/>
            单号 <input type="text" name="trackingNo" size="16"/>
        </p>
        <p>
            或按工单自动选出货：工单 <input type="text" name="workOrderId" size="16" placeholder="WO-yyMMdd-NNN"/>
            数量 <input type="text" name="qty" id="deliveryQty" size="5" placeholder="如 10"/><#-- 按重量计量的成品：点「称」连蓝牙秤（Step 319） --><button
                    type="button" class="secondary" data-weigh-target="deliveryQty"
                    title="用蓝牙称重：读数稳定 1.5 秒后把克数填进数量">称</button>
        </p>
        <p>
            SN 列表（可选，每行或用逗号分隔；不填则按上面的工单 + 数量自动选取未出货的 SN）
        </p>
        <textarea name="sns" rows="4" cols="80" placeholder="ITMFG-261021-0001&#10;ITMFG-261021-0002"></textarea>
        <p><input type="submit" value="创建出货单"/></p>
    </form>
    <p class="hint">出货后 SN 状态变为 MFG_SHIPPED，出货日期即保修起算日。</p>
    <p class="hint" id="deliveryWeighHint" data-weigh-hint="1">
        <span id="deliveryWeighText">按重量计量的成品，点「称」用蓝牙秤读重量：读数稳定 1.5 秒后才采用，
        把克数填进上面的数量。需要 Chrome / Edge，地址是 <code>http://localhost:端口</code>。</span>
        <button type="button" class="secondary" id="deliveryWeighAll" data-weigh-all="1" hidden>列出全部蓝牙设备</button>
    </p>
    <#-- 称重（Step 319）：接线全在 js/scale.js 的 weighButtons() 里 -->
    <script src="/mfg/js/bleprobe.js?v=3"></script>
    <script src="/mfg/js/scale.js?v=3"></script>
    <script>
    (function () {
        var scale = window.mfgScale;
        if (!scale) { return; }
        scale.weighButtons({ hint: 'deliveryWeighHint', text: 'deliveryWeighText', all: 'deliveryWeighAll',
            done: '点「创建出货单」才写进出货单' });
    }());
    </script>
</fieldset>

<h2>出货记录</h2>
<form method="get" action="/mfg/control/delivery">
    搜索：<input type="text" name="search" size="20" value="${(dl.search)!''}" placeholder="单号 / 客户 / 快递 / PO"/>
    客户：<input type="text" name="customerName" size="16" value="${(parameters.customerName)!''}"/>
    <input type="submit" value="筛选"/>
    <span class="hint">共 ${(dl.totalCount)!0} 条</span>
</form>

<#if deliveries?has_content>
    <table id="deliveryTable">
        <tr><th>出货单号</th><th>日期</th><th>客户</th><th>客户订单号</th>
            <th class="num">数量</th><th>快递</th><th>单号</th><th>明细</th></tr>
        <#list deliveries as d>
            <#assign snList = (d.snList)![]>
            <tr>
                <td>${d.deliveryId!}</td>
                <td><#if d.deliveryDate??>${d.deliveryDate?string("yyyy-MM-dd")}</#if></td>
                <td>${d.customerName!}</td>
                <td>${d.customerPo!}</td>
                <td class="num"><#if snList?has_content><a href="#" data-toggle-lines="do-${d.deliveryId!}" data-open="N">${snList?size} <span>▸</span></a><#else>0</#if></td>
                <td>${d.carrier!}</td>
                <td>${d.trackingNo!}</td>
                <td><a href="/mfg/control/delivery?deliveryId=${d.deliveryId}">查看</a></td>
            </tr>
            <#if snList?has_content>
                <tr data-lines="do-${d.deliveryId!}"><td colspan="8" class="lines">
                    <table class="inner" data-delivery-sns="${d.deliveryId!}">
                        <tr><th>#</th><th>SN</th></tr>
                        <#list snList as sn>
                            <tr data-sn="${sn}"><td>${sn_index + 1}</td><td>${sn}</td></tr>
                        </#list>
                    </table>
                </td></tr>
            </#if>
        </#list>
    </table>
<#else>
    <p class="hint">还没有出货记录。</p>
</#if>
<@pg.pager action="/mfg/control/delivery" query=('search=' + ((dl.search)!'')?url + '&' + 'customerName=' + ((parameters.customerName)!'')?url)
    page=(dl.page)!1 pageCount=(dl.pageCount)!1 total=(dl.totalCount)!0 unit="条" pageSize=(dl.pageSize)!20/>

<#if (delivery.deliveryId)??>
    <h2>出货明细 ${delivery.deliveryId}（${delivery.customerName!}）</h2>
    <p class="hint">
        出货日期 <#if delivery.deliveryDate??><b>${delivery.deliveryDate?string("yyyy-MM-dd")}</b>（保修起算）</#if>
        <#if delivery.workOrderId??> / 来源工单 ${delivery.workOrderId}</#if>
        <#if delivery.trackingNo??> / 快递 ${delivery.carrier!} ${delivery.trackingNo}</#if>
    </p>
    <table>
        <tr><th>SN</th><th>产品型号</th><th>工单</th><th>状态</th></tr>
        <#list units as u>
            <tr>
                <td><a href="/mfg/control/sn?sn=${u.sn}">${u.sn!}</a></td>
                <td>${u.productCode!}</td>
                <td>${u.workOrderId!}</td>
                <td>${u.statusId!}</td>
            </tr>
        </#list>
    </table>

    <h3>签收单 / 出货凭证</h3>
    <#include "attachmentBlock.ftl">
    <#assign attOwner = delivery.deliveryId>
    <#assign attBack = '/mfg/control/delivery?deliveryId=' + attOwner>
    <@attachmentBlock 'MFG_ATT_DELIVERY' attOwner attBack '签收单 / 快递面单' atts/>
</#if>

