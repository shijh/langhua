# AGENTS.md — langhua-ofbiz-mfg

OFBiz **硬件组装生产管理**插件（产品/BOM/工艺 → 工单 → 报工 → SN 履历 → 不良返修 → 看板 → 出货/售后）。
供编码助手在本仓库工作时参考：命令、约定、踩过的坑、关键设计决策。

- 仓库根 `F:\git\langhua`，本组件 `langhua-ofbiz-mfg`，同仓库还有兄弟组件 `langhua-ofbiz-learningcurve`
- 运行环境：OFBiz **24.09.07**（开发 `F:\build-ofbiz\apache-ofbiz-24.09.07`，https 8443；
  生产 `F:\build-ofbiz\ofbiz-prod`，https 8453，两套各一个 Derby 库，可同时跑），
  Java 17 corretto，Gradle 8.6；服务端渲染 FTL + Screen widget，无前端框架

## 命令（脚本都在 `F:\build-ofbiz\jup`）

`%TEMP%\jup` 现在是指向它的**目录联结**（`mklink /J`），所以老脚本里写的 `%TEMP%\jup\...` 照旧能用；
真正的文件在 `F:\build-ofbiz\jup`（不会再被 Windows 清理 `%TEMP%` 时删掉）。

| 脚本 | 作用 |
| --- | --- |
| `deploy-mfg.bat` | **开发实例（8443）**：停 OFBiz → robocopy 到 `plugins/mfg` → `gradle jar` → 启动（日志 `F:\build-ofbiz\mfg-deploy.txt`） |
| `deploy-all.bat` | **一次发三套**：`deploy-mfg` → `deploy-test` → `deploy-prod`（用户定的发版顺序，日志三份分别看） |
| `deploy-lc.bat` | 同上，学习曲线插件（日志 `lc-deploy.txt`） |
| `stop-ofbiz.bat` | 只停**开发**实例（按命令行里的 `apache-ofbiz-24.09.07` 匹配）；生产有 `stop-prod.bat` |
| `deploy-prod.bat` | **生产实例（8453）**：停生产 → robocopy 两个插件到 `ofbiz-prod\plugins` → `gradle jar` → 启动（日志 `prod-deploy.txt`） |
| `start-prod.bat` / `stop-prod.bat` | 只启/停生产实例（按命令行里的 `ofbiz-prod` 匹配进程） |
| `reset-admin.bat` | **生产 `admin` 忘了密码**：停生产 → `gradle loadAdminUserLogin -PuserLoginId=admin` → 起生产（日志 `reset-admin.txt` / `reset-admin-gradle.log`） |
| `backup-prod.ps1` | **生产数据库冷备份**：`--shutdown` 优雅停 → 拷贝 `ofbiz-prod\runtime\data\derby` 到 `F:\build-ofbiz\backup\derby-ofbiz-prod-<时间戳>` → 起生产（日志 `F:\build-ofbiz\backup-prod.txt`；配套 `prod-backup-guard.bat` 是“窗口被关掉也要把生产拉起来”的看门狗） |
| `verify-backup.ps1` | 把备份与在线库**逐文件**比一遍（缺几个、大小差几个），顺带确认生产在跑、登录页回 200 |
| `mfg-tests.bat` | 单元测试（JUnit 4，离线，依赖 `F:\build-ofbiz\lib` 的 jar）；**只编一个类**（老脚本，`MfgServices.java` 已拆掉，现在用下面那个） |
| `mfg-tests-all.bat` | 同上，但先编**全部源码 + 全部测试源码**（别的类改坏会当场报），然后一次跑六个 `*RulesTest` 类 |
| `mfg-it.bat` | 集成测试 `integration-test/MfgServiceIT.java`，走 `/webtools/control/scheduleServiceSync` + `_RUN_SYNC_=Y`（日志 `mfg-it.txt`）；**默认打测试实例 8095**（`-Dofbiz.url=http://localhost:8095`），要打别处就 `set OFBIZ_IT_URL=https://localhost:8443` 再调它——它会写 `ITMFG`/`COSTM` 这些固定名字的型号、项目、工单与批次，跑在开发实例上等于往开发库里倒测试数据 |
| `deploy-test.bat` | **测试实例（http 8095）**：停 → robocopy 两个插件 → 把部署副本的 `https="true"` 改成 `false` → `gradle jar` → 启动（日志 `test-deploy.txt`） |
| `start-test.bat` / `stop-test.bat` | 只启/停**测试**实例（按命令行里的 `ofbiz-test` 匹配，admin 端口 10723） |
| `make-test-instance.ps1` / `relax-test-https.ps1` | 一次性从开发实例复制出 `F:\build-ofbiz\ofbiz-test` 并改端口；后者把测试实例里 37 个 controller 的 `https="true"` 改 `false`（每次 deploy-test 都会重跑） |
| `verify-m*.ps1` | 页面巡检（真实登录会话），日志 `F:\build-ofbiz\mfg-m*.txt` |

**发版顺序固定是「开发 8443 → 测试 8095 → 生产 8453」，三个都要发**（用户定的）：直接跑 `deploy-all.bat`
（就是依次 `deploy-mfg.bat` → `deploy-test.bat` → `deploy-prod.bat`）。只发一两个的后果是“在开发实例上看不到新按钮”，而且很容易被当成代码没写对。
巡检脚本都能打开发实例：加 `-base https://localhost:8443`（自签证书，脚本里已有
`[Net.ServicePointManager]::ServerCertificateValidationCallback = { $true }`；漏了这一行会报
`Could not establish trust relationship`）。

只改 `webapp/` 下的静态文件（css / 图片 / js）时，直接 `Copy-Item` 到 `plugins/mfg/...` 就能生效；
**`.ftl` 不行**（模板缓存命中后不看 mtime），要重新 `deploy-mfg.bat`。

全模块的数据流图在 `README.md` 的「总体流程」（mermaid）；增删实体或服务时顺手更新那张图。
**算式只写在 README 的「计算公式一览」一节**（齐套欠料/FIFO/保修窗口/售后质量/看板/成本/软件报价/学习曲线，
带常量名）；其它小节与页面文案不要另起一份公式，改口径时同步那一节。
**订单截图识别那一套有自己的设计说明**：`docs/识图设计.md`（演进史、时序图、判定流程图、数字口径、失败话术、
已知局限）。改 `MfgOrderScan` / 提示词 / 那几个纯函数前先看它，改完顺手更新里面“改这段代码时的注意事项”那节。

## 约定与坑（都踩过）

- **`componentName` 是容器占用的参数名，不能当服务 IN 用**：从页面 POST 一个叫 `componentName` 的字段，到服务里会变成**组件名**（`mfg`），
  于是“批次的名称/备注/供应商”只有名称丢了（Step 18x 才发现：`MfgMaterialLot.componentName` 一堆写成 `mfg`）。
  所以批次名称、BOM 行名称、安全库存名称的 IN 参数都叫 **`partName`**（`mfgLotSave` / `mfgLotEdit` / `mfgBomItemSave` / `mfgStockSettingSave`），
  页面表单、集成测试都跟着改。新写服务时别用 `componentName` / `webAppName` 这类框架自己的名字当 IN。

- `.ftl` 首行必须 `<#ftl encoding="UTF-8">`；FreeMarker 的默认值比较要加括号 `(x!'v') == 'y'`
- `<screen>` 下**只能有一个** `<section>`；条件分支用嵌套 `<section>` + `<condition><if-empty/></condition>`
  （`if-not-empty` 不是合法元素，取反写 `<not><if-empty/></not>`）
- `<redirect-parameter>` 只接受 **String** 请求属性（Integer 会 `ClassCastException`）
- `ScreenRenderer` 会把 `_ERROR_MESSAGE_` 取走 → 模板里用上下文里的 `errorMessageList`
- 静态目录要在 `webapp/mfg/WEB-INF/web.xml` 的 `allowedPaths` 放行（现有 `:/js`、`:/css`、`:/images`）
- 渲染出来的中文/`*` 可能是 HTML 数字实体（`&#x5f20;`、`&#x2a;`），页面断言要按实体形式匹配；
  OFBiz 的错误页也返回 HTTP 200，所以巡检必须扫 `FTL stack trace` / `FreeMarker template error`
- 改完描述符用 `(New-Object System.Xml.XmlDocument).Load(<path>)` 校验
  （`[xml](Get-Content -Raw)` 在这里不可靠，出错时会把整个文件打出来）
- **布局**：每个屏幕把内容放进 `<decorator-screen name="mfg-decorator" location="component://mfg/widget/MfgCommonScreens.xml">`
  的 `<decorator-section name="body">`；`webapp/mfg/decorator.ftl` 用 `sections.render("body")` 输出，
  并读取屏幕 actions 里设的 `pageTitle` / `activeMenu`；页面模板只管自己的内容（保留自己的 `<h1>`）
- **FreeMarker 宏的位置参数**：`<@m 'A' x.y ('p=' + x.y)/>` 会报
  `Expected a method or function, but this has evaluated to a string+extended_hash` ——
  widget 传下来的字段是 `StringHtmlWrapperForFtl`，后面跟 `(` 被当成方法调用；先 `<#assign back = ...>` 再传
- **文件上传**：multipart 表单的 Java 事件要先 `UtilHttp.getParameterMap(request)`（或读
  `request.getAttribute("multiPartMap")`）；文件字段是 `ByteBuffer`，另有 `_<字段>_fileName` / `_contentType` / `_size`；
  输出二进制用 `<response name="success" type="none"/>`；事件里要跑服务用 `(LocalDispatcher) request.getAttribute("dispatcher")`，
  用户从 `request.getSession().getAttribute("userLogin")` 取（`auth="true"` 的 request-map 一定有）
- **服务的 OUT 属性必须在 services.xml 里声明**，否则 Java 返回的键会被静默丢弃（`mfgDevProjectDetail` 的 `steps` 曾中招）；
  **屏幕里无条件调用的服务，OUT 还要 `optional="true"`**，否则「没有记录」的分支会整页 500（学习曲线 `/recordDetail` 不带 id 曾中招）
- 屏幕里**无条件调用**的服务，所有 IN 参数要 `optional="true"`，否则不带参数打开列表页会抛
  `ServiceValidationException` → 整页 500；实现里对 null 直接返回空结果
- 集成测试的错误断言看**消息文本**（如 `"Unknown development stage"`），不看 `responseMessage=error`
- `deploy-mfg.bat` 的 robocopy **不删除**目标端多余文件：仓库里删掉的 java 类会留在 `plugins/mfg` 里让 `gradle jar` 失败，
  要手工删一次
- PowerShell 5.1：脚本里有中文会被按 ANSI 读成乱码（新写的 `.ps1` 没有 BOM），巡检脚本尽量只写 ASCII；
  没有 `Invoke-WebRequest -Form`，multipart 要手拼；不要用 `&&`，用 `;`
- 提交前先 `git checkout -- langhua-ofbiz-*/.vscode/tasks.json`（跑任务会让它变脏）；提交信息用文件 + `git commit -F`
- **FreeMarker 没有 `ge` / `le`**，比较只有 `gt` / `gte` / `lt` / `lte`；写成 `ge` 是解析期 `ParseException`，
  而且报的是**后一行的列号**，很难看出是哪一行（曾把 products.ftl:229 报成条件里的 `ge`）
- 负数零会渲染成 `-0.00`：`${(-x)?string("0.00")}` 在 x=0 时就是它，用 `${((x)?abs)?string("0.00")}`
- **跑单测会在“当前目录”长出 `runtime/logs/`**：`framework/base/config/log4j2.xml` 里写的是
  `fileName="runtime/logs/ofbiz.log"`（**相对路径**），所以 JUnit 那个 JVM 从哪个目录起，就在那儿建 `runtime\logs`。
  曾经在 `src\main\java\org\langhua\ofbiz\mfg\` 里跑过测试，于是**源码树里多了一整套日志**（`ofbiz.log`、`error.log`
  和滚动文件）；根 `.gitignore` 里的 `runtime/` 与 `derby.log` 让它们没被提交，但目录一直躺在那儿。
  现在 `mfg-tests-all.bat`（学习曲线的 `run-tests.bat` 同理）在起 JVM 之前 `cd /d "%TEMP%\<name>-test-run"`，
  日志固定落在临时目录。已删掉的残留：`src/main/java/.../mfg/runtime`、仓库根 `runtime/`、两个组件根上的 `derby.log`。
  **别把那个 `cd` 删掉**；在仓库里手工 `java -cp ... JUnitCore` 做试验同样会留下 `runtime/logs`。
  `langhua-ofbiz-jbpm/core/src/main/runtime` 是 Maven 模块的源码目录，**不是**这类残留，别一起删。
- **改 `.ftl` 后直接 `Copy-Item` 不生效**：OFBiz 的模板缓存命中后不会因为 mtime 变化重载（只有上次加载**失败**时才会重试），
  所以模板改动必须重新 `deploy-mfg.bat`（重启）；Java 改动本来就要重启
- `EntityQuery...queryOne()` 在可能多行时抛 `Passed List had more than one value`（一个型号可以有多个开发项目），
  要排序取一条就用 `queryFirst()`
- **每个 webapp 一个会话**：`/mfg` 与 `/learningcurve`（还有 `/webtools`）的 `auth="true"` **不共用登录**，
  同一个 PS 脚本要分别 POST `/mfg/control/login` 与 `/learningcurve/control/login`；集成测试是登录 `/webtools` 跑服务，
  所以**页面/CSV 下载这类 GET 断言只能放巡检脚本**（IT 里 GET `/mfg/control/*` 会 401）
- **新增一个页面要改三处**：`widget/MfgScreens.xml` 的 `<screen>` + `controller.xml` 的 `<request-map>` **和 `<view-map>`**
  （只加 request-map 会报 `No definition found for view with name [...]`）；导航项在 `decorator.ftl`
- **OFBiz 的错误页也是 HTTP 200**：巡检的 `NoTemplateError` 必须同时扫 `ERROR MESSAGE`、`FTL stack trace`、
  `FreeMarker template error`、`Error rendering`，否则错误页会被当成通过
- **FreeMarker 默认值运算符 `!` 的优先级低于比较与内建函数**：`<#if (x)!0 gt 0>` 会解析成 `x!(0 gt 0)` 而报
  `Expected a boolean, but this has evaluated to a number+extended_hash`；要写 `<#if ((x)!0) gt 0>`。
  **同样的坑还有两种写法**（Step 207 踩的）：`<#if (x)!''?has_content>` 解析成 `x!(''?has_content)`——值是
  **空的**时候恰好返回 false 不报错，**有值就报** `Expected a boolean, but this has evaluated to a string+extended_hash`；
  `${(x)!''?url}` 则更阴——`?url` 只作用在默认值上，**有值时不转义**，于是带空格/中文的料号、批次号
  拼出来的链接是坏的。一律写 `((x)!'')?has_content` / `((x)!'')?url`（括号把 `!` 关在里面）。
  教训：验模板不能只拿“空的”那一种数据试——`partDocs.ftl` 的 bug 就是因为探针料号没有名称而躲过了巡检。
- **`${x?url}` 要求同一模板里有 `<#setting url_escaping_charset="UTF-8">`**，否则渲染抛
  `To do URL encoding, the framework that encloses FreeMarker must specify the "output_encoding" setting ...`；
  `workOrderDetail.ftl` 没有这个 setting，所以在那里用 `?url` 会让整页报错，而且 POST 后的 302 目标页报错时
  巡检看到的是「200 + template error」；批次号这类安全字符直接拼，不要 `?url`。
  **`outbound.ftl` 又踩了一次（Step 248）**：新加的「打印标签 / 核对页」两个链接用了
  `${outbound.outboundId?url}`，而那个模板只有 `<#ftl>` 没有 `<#setting>`，于是已出库的单据页渲染到第 71 行
  就断了。**这个错还特别难发现**：`html-template` 是边渲染边往响应里写，所以报表头那段（含
  `data-outbound-*` 断言要的属性）已经发出去了，末尾才附上错误页——**巡检只查属性就全过**。
  所以：**凡是取回来的页面都要扫 `FTL stack trace` / `FreeMarker template error`**（m53 的教训只对
  “整页是错误页”有效，对“半页 + 错误”无效）。找这类模板的办法：
  `%TEMP%\jup\find-url-templates.ps1` 列出“用了 `?url` 却没有 setting”的模板。
- **服务参数里有 `<` / `>` 要给 `allow-html="any"`（Step 175 踩的）**：OFBiz 的 `ModelService` 校验 IN 参数，
  默认 `allow-html="none"`，于是「一段 HTML」进不了服务——`mfgDevBomImport` 第一次跑就回
  `In field [bomText] less-than (<) and greater-than (>) symbols are not allowed.`，日志里只看到
  `Incoming context (in runSync : mfgDevBomImport) does not match expected requirements`（**看起来像缺参数，
  其实是内容被拒**）。所以 `bomText`、以及产品 BOM 导入的 `csv`（也能粘 `bom.html`）都写成了
  `<attribute name="bomText" type="String" mode="IN" optional="true" allow-html="any"/>`。
- **先建父行再建子行（Step 175 踩的）**：`MfgDevBomItem` 上有指向 `MfgDevBom` 的联合外键
  （`projectCode` + `importSeq`），第一版先插明细后插表头，Derby 直接报
  `violation of foreign key constraint 'MFG_DEVBOMITEM_HEAD'`。现在表头先建（计数先写 0），循环结束后
  `delegator.store(head)` 回写；服务是 `use-transaction="true"`，所以失败不会留下半截数据与锁料。
- **新实体的索引名与外键名 ≤ 18 字符**：`MFG_DEVBOMITEM_CODE`（19）会刷 `[IndexNameGT18]` 警告、
  `MFG_DEVBOMITEM_HEAD`（19）刷 `[RelFKNameGT18]`，已改成 `MFG_DBOMITEM_CODE` / `MFG_DBOMITEM_HEAD`。
- **勾选框「不勾」= 参数不发送**：`<input type="checkbox" name="lock" value="Y"/>` 不勾时请求里没有 `lock`，
  而服务的默认值是「不传就锁」，于是取消勾选反而照样锁。现在事件里显式翻成 `"Y"`/`"N"`：
  `context.put("lock", parameters.get("lock") == null ? "N" : "Y")`。
- **`Invoke-WebRequest -Body @{...}` 适合几 KB 的文本 POST**：巡检导入 `bom.html` 不必手拼 multipart
  （那份只在真选文件时才需要），把整个 HTML 放进 `bomText` 字段即可。

## UI 规则：改完停在原地（Step 181）

**凡是在页面上就地改的东西（表格行里的「改 / 删 / 保存」、长页面中段的表单、够不着的块），提交后
必须回到读者刚才所在的那一块，不能把人甩到页面顶部，也不能让刚改的那一行消失。** 这条规则是用户提的，
它管的是“改完看不见自己改了什么”这一类反馈（Step 179s 的 Lot 行、Step 181 的退款单 / 操作记录 /
外协费 / BOM 版本 / 采购/售后/变更单详情、附件块）。

三种落地方式，按代价从低到高：

| 场景 | 做法 | 例子 |
| --- | --- | --- |
| 就地改一行、页面不用整刷 | **JSON 出口 + 只换那一块的 innerHTML**（块外面留提示） | BOM 行（`bomItemSaveJson`）、到货单头 / 明细行（`receiptSaveJson` / `receiptLineJson`）、销售订单行数量 |
| 必须整页刷新（服务要重算很多东西） | 表单带一个隐藏的 **`backTo=<块 id>`**，`controller.xml` 的 success 加 `<redirect-parameter name="backTo"/>`，`decorator.ftl` 在 `</body>` 前统一 `window.jumpBackTo(...)`（`js/jump.js`，只认 `[A-Za-z][\w-]*`） | 退款/关闭的单、操作记录清理、外协费删除、BOM 版本启用、采购/售后/变更单详情、采购盘点 |
| 改的是“列表里的某一行”，整页会重新排序/翻页 | 服务把 `search` **收窄成这一行的号**、`page=1`、清掉别的筛选 | 物料台账四个行内动作（`narrowToTheLot`，Step 179s） |

几件配套的事，别漏：

- **附件块**（`attachmentBlock.ftl`）的 `back` 直接带 `#attachments` 片段，`redirectBack` 原样 302 过去，
  不需要 JS；`mfg.css` 里 `[id] { scroll-margin-top: 5.2em }` 是给**所有**锚点留出导航条的高度，
  否则原生锚点会把标题顶到 sticky 导航条底下。
- **滚动位置**同理：`#receiptListBlock` 被换掉后整页会往下滑，要按 `anchorBefore` 差值 `scrollBy`
  （Step 115），别指望浏览器的 scroll anchoring。
- **展开状态**要复原：整块 innerHTML 换掉之后，之前展开的行要重新点开（`again.click()`）。
- **筛选条件：只还原页面真的提交过的东西**。表单字段名**不要和 redirect-parameter 同名**（除非是故意的，
  比如 `backTo`）——`makeQueryString` 取不到 request 属性时会退回 `request.getParameter`，
  于是“搜索里写的词”会被当成筛选项带回来（Step 179s 的坑）。
- **买家名单的坑**：行内表单已经用 `riskLevel` / `statusId` 表示“这条名单的等级/状态”，
  而列表筛选也叫这两个名字，所以它**只带 `backTo`、不还原筛选**（带了会拿行里的值当筛选项）。
  要改就得先把行表单的字段改名，别只加 `<redirect-parameter>`。
- 新的行内表单照这三条挑一个：`backTo` 最省事，`narrowToTheLot` 适合“排序会把行挤走”的列表。

## UI 规则：保存被拒时不清空表单（Step 279）
**表单被服务拒绝时，刚填的内容要留在页面上，并把出错的那一项标出来**（用户报的：产品页保存型号时报
「SN 前缀最长 10 个字符」，回来型号编码 / 名称 / 工时 / 售价全没了，只能重打一遍）。

控件在 `controller.xml`：`productSave` 的 `error` 是 **view**（不是 redirect），所以请求参数还在，
模板里能读到。`products.ftl` 顶部据此算出一组 `f*` 变量：

```ftl
<#assign submitted = (parameters.snPrefix)?? && (parameters.standardHours)??>
... 正常走 model（product.xxx），<#if submitted> 时改用 (parameters.xxx)!'' ...
<#assign badPrefix = (fPrefix?length) gt 10>
```

- **判据用“这张表单自己的字段”**（`snPrefix` + `standardHours` 都在），别用 `errList?has_content`：
  BOM 导入、版本启用这些表单报错时也会回到 `products` 视图，用 `errList` 会把型号表单误填成空。
- 标红用 `class="bad"` + `aria-invalid="true"`（`mfg.css` 里 `input.bad / select.bad / textarea.bad`：
  红边框 + 浅红底），旁边一句 `<span class="error" data-field-error="字段名">`，并给它 `autofocus`。
- 校验限制要**和服务一致**（`MfgConstants.MAX_PRODUCT_CODE` 20 / `MAX_SN_PREFIX` 10 / 上代产品不能是自己）；
  `productSave` 也补了型号编码的长度检查，别再让 Derby 的 truncation 错误当提示。
- **不要给输入框加 `maxlength`**：浏览器会静默截断（试过，Playwright `fill` 直接被截成 10 个字符、
  保存居然成功），人不知道自己打的东西被吃掉了，比红框更糟。
- **参数里带 `<` 会被 `ControlFilter` 直接 500**（`For security reason this URL is not accepted`），
  所以真机验证只能用 `"`、`&` 这类字符；顺手确认了回填值**不会双重转义**（`天遥"终端 & 演示` 原样回来）。
- 值直接 `${fPrefix}` 输出，**不要 `?html`**：上下文里的字符串已经是 `StringHtmlWrapperForFtl`
  （`login.ftl` 的 `${typed}` 同理），再 `?html` 会显示成字面的 `&#34;`。

## 型号编码放宽到 40 个字符（Step 280）

用户要「型号编码最长 40 个字符」（原来的 20 位装不下 `AuroraTessellation-NFC` 这类型号）。改了三块：

- **实体模型**：`MfgProduct.previousProductCode` 与**全部 12 个 `productCode` 字段**从 `id`（VARCHAR(20)）
  改成 **`id-long`（VARCHAR(60)）**；页面与服务只放行 40（`MfgConstants.MAX_PRODUCT_CODE = 40`，
  `MAX_SN_PREFIX = 10` 也在那里）。`products.ftl` 的红字提示与 `productSave` 的报错都用这个常量。
  **别只改 `MfgProduct`**：`MfgProductStageReview` / `MfgBomItem` / `MfgBomVersion` / `MfgProductImage` /
  `MfgRouting` / `MfgWorkOrder` / `MfgSn` / `MfgDevProject` / `MfgDevEco` / `MfgSoftwareProject` /
  `MfgSalesOrderItem` 都存型号编码，漏一个就是写不进（外键类型对不上、或 Derby 截断）。
- **旧库要跑 `tools/product-code-40.sql`**（停实例 → ij → 起实例，三套都跑过）。脚本
  `%TEMP%\jup\apply-product-code-40.ps1 -instance … -stopScript stop-*.bat -deployScript deploy-*.bat`
  会自动替换连接串、跑 DDL、再部署重启。**两个 Derby 事实**：
  ① `ALTER TABLE … ALTER COLUMN … SET DATA TYPE` 改**被外键引用**的列会被拒
  （`ERROR 42Z19`），必须先 `DROP CONSTRAINT`，改父列与子列，再 `ADD CONSTRAINT` 回去；
  ② 库里 `MFG_ROUTING` 上那条外键实际叫 **`MFG_ROUTING_PRODUCT`**，而实体模型里写的是
  `MFG_ROUTE_PRODUCT`——第一次跑漏掉了它，父列没改成、后面 6 个 `ADD CONSTRAINT` 全报 `X0Y44`
  （父列 20、子列 60 配不上）。脚本现在**两个名字都 drop**，所以可以安全地重跑一次把半途的库修回来。
- **没动 `bomVersionId`**（仍是 `id` 20 位）：40 个字符的型号建 BOM 时版本号截短成
  `AuroraTessellatio-V1`，撞名时 `freeBomVersionId` 加序号；真要完整名字得再宽 7 列（`MfgBomVersion.bomVersionId`
  与所有引用它的列），这次没做。

验法（测试实例，Playwright）：41 个字符 → 拒，`productCode` 标红「最长 40 个字符（现在 41 个）」且值还在；
40 个字符（`AuroraTessellation-NFC-2026-Pro-EditionX`）→ 保存成功、页面回显完整编码、
给它导 BOM 得到 `AuroraTessellatio-V1`、开工单 `WO-261104-001` 标题里是完整型号。
回归：单测 **274**、`mfg-it.bat`（打测试实例）全过、`verify-m13` 54 项 0 失败、`smoke-dev-pages` 28/28、
`check-prod-237` 27/27；三套实例的 `SYS.SYSCOLUMNS` 里 14 个 `PRODUCT_CODE` 全是 `VARCHAR(60)`。
**顺手修的老检查**：集成测试里「dev project: five gates are listed」查的是**项目**详情里的五道阶段，
而 Step 267/268 把阶段搬到型号上了，所以它一直红着；现在改成查 `mfgProductDetail` 的 `reviews`
（「the five gates are listed on the model」）。

## 型号状态：只有两个值，页面显示中文（Step 281）
`MfgProduct.statusId` 只有 **`MFG_ACTIVE`（在用）/ `MFG_INACTIVE`（停用）**，空值一律按在用算。
以前型号列表直接印 `${p.statusId}`，页面上是 `MFG_ACTIVE`；而且**表单里没有这个字段**，
于是 `productSave` 里 `statusId == null ? STATUS_ACTIVE : statusId` 会把「停用」的型号在存一次表单之后改回在用。

- 模板：`products.ftl` 加了 `productStatusLabel()`（在用 / 停用），列表那一列用 `data-product-status`
  带上原值、显示中文；「新建 / 更新型号」表单多了 `<select name="statusId">`（在用 / 停用），
  被拒时和其它字段一样从 `parameters` 回填（`fStatus`）。
- 服务：`productSave` 现在**只认这两个值**（其它值报「未知的型号状态 […]」），
  没传 `statusId` 时**保留库里那一行原有的状态**，只有新建才默认 `MFG_ACTIVE`。
- 验法（测试实例，Playwright）：列表显示「在用」且页面里再没有 `MFG_ACTIVE` 字样；表单下拉是
  在用 / 停用且选中当前值；选「停用」保存 → 列表显示「停用」、表单回显「停用」；再选回「在用」也正常。

## 改料号时商品图立刻跟上（Step 282）

研发 BOM 表里，料号输入框下面那张商品图（订单截图裁下来的）以前只在**保存后**才会变，用户报
「想改完先确认选对没选对」。现在输入框停 350 ms 就去查一次，图跟着换：

- 新服务 `mfgPartShotOf`（`stock-services.xml` + `MfgStockServices.partShotOf`）：`componentCode` →
  `scanShotId`，内部就是 `pictureOf(shotByComponent(delegator), code)`——**不分大小写、拆包继承父批次图、
  指针没有附件的当没有**，三件事跟整页取图完全一致，别在这条路上另写一套匹配；
- JSON 出口 `/mfg/control/partShot`（`MfgBomEvents.partShot`，`<response type="none"/>`），
  回答 `{"ok":true,"componentCode":"…","scanShotId":"SCAN-…"}`，查不到就是 `null`；
- 模板（`dev.ftl`）：料号那一格里有 `<span class="shot-slot" data-part-shot-slot="<料号>">`，
  服务端首次渲染也填这一格，脚本只换这一格的 `innerHTML`；**槽上的 `data-part-shot-slot` 就是“这是哪个
  料号的图”**，慢到的旧回答比对不上就直接丢掉（否则快速改号会被上一张图盖掉）；
- 查询失败不报错、不清空（图片是锦上添花，不能因为它把表格搞得像坏了）；
- `.shot-slot` 用 `display:block`（图要另起一行，原来是 `<br/>`），`:empty` 时不占位置。
- 验法（测试实例，Playwright）：先建一个带 BOM 的项目（`devProjectSave` + `devBomImport` 发 `bomText`，
  **`devBomItemAdd` 在没有导入过的版本时会插不进去**，表格也就不出现），把一行的料号改成 `NFC COIL`
  → 1.2 s 后那一格出现 `img.shot`（`naturalWidth > 0`）；改成 `NOT-A-PART-9999` → 图消失；
  改回原值 → 又没有图。三套实例已发版。

## 项目资料支持 SVG（Step 283）

用户要求附件块能传 SVG（板子的矢量图、外壳图纸），现在六个附件块（产品 / 开发项目 / 工单 / 出货 / 售后 /
元件资料）都收 `.svg`。**四件事一起改，少一件就废**：

- `MfgConstants.SVG_TYPE = "image/svg+xml"`；`MfgAttachmentServices` 里**分成两个判断**：
  `isAllowedImageType` 仍是 **jpg / png / gif 三种**（`thumbnail()` 走 ImageIO，**它读不了 SVG**），
  新增 `isShownAsImage` = 位图 **或** SVG，`isAllowedAttachmentType` = `isShownAsImage` **或** PDF。
  `imageTypeOfFileName` 多认 `.svg`。附件列表的「是图还是 PDF」用 `isShownAsImage`（`toAttachmentMap` 的 `isImage`），
  别把 SVG 塞进 `IMAGE_TYPES` —— 那样缩略图会静默失败。
- **SVG 的缩略图就是它自己**：`serve` 的 `thumb=1` 对 SVG 直接回原文（不缩放）。页面上 200 px 的格子按原比例收缩，
  矢量图缩下来反而更清楚，是能接受的一种“缩略图”。
- **安全上必须给画面加沙箱**：SVG 是 XML、能内嵌 `<script>`。列表里用 `<img>` 不会执行脚本，但**别人可以把地址
  直接开在浏览器里**（那是同源文档），所以 `serve` 对 `image/svg+xml` 回 `Content-Security-Policy: sandbox`；
  所有附件另外都带 `X-Content-Type-Options: nosniff`（防止浏览器把 SVG 当 HTML 猜）。
- 大小限制仍是图片那档 **4 MB**（`IMAGE_MAX_BYTES`），文案改成「图片 / SVG ≤ 4 MB」；
  `attachmentBlock.ftl` 的 `accept` 与粘贴过滤（`/\.(jpe?g|png|gif|svg|pdf)$/`）都要加 `svg`。
- 顺手修的：文件大小原来 `?string("0")` 取整，155 字节的 SVG 在列表里显示 **0 KB**、像是空文件，
  现在是 `?string("0.#")`（`0.2 KB`）。
- 验法（测试实例，Playwright）：往 `MFG_ATT_DEV_PROJECT` / `DEV-261104-09` 传一张 155 字节的 `layout.svg` →
  列表里出现 `img`（`naturalWidth > 0`）、取回来的 `Content-Type` 是 `image/svg+xml;charset=UTF-8` 且带
  `content-security-policy: sandbox`。单测在 `MfgProductRulesTest` 的附件那组（`isAllowedImageType` 为 false、
  `isShownAsImage` / `isAllowedAttachmentType` 为 true、`imageTypeOfFileName("board-layout.SVG")`）。
  回归：单测 **274**、`verify-m13` 54、`smoke-dev-pages` 28、`check-prod-237` 27 全过，`mfg.css?v=51`。三套实例已发版。

## 项目可以在自己的目标上结项（Step 284）

用户问「这是一个面包板验证项目，我如何在完整面包板步骤后，直接结束项目？」——原来的四个状态（进行中 / 暂停 /
已量产 / 已取消）没有一个说得对：一个面包板验证项目的目标就是把面包板跑通，原理图 / PCB / 样板 / 手焊是另一件事、
另一个项目，标「已量产」会写实际上市日并留下黄条「型号还停在概念」，标「已取消」又像是没做成。

- 新增状态 **`MFG_DEV_CLOSED`「已结项」**（`MfgConstants.DEV_CLOSED`）：做完了自己的目标就停下、没到量产。
  加到 `isKnownDevStatus`、两处状态下拉（立项表单 + 列表筛选）、`statusLabel`、项目页卡片（`closedCount` →
  `dev?statusId=MFG_DEV_CLOSED`）、甘特图 `toneOf` 的**第五种颜色 `closed`（青 `#4ec9b0`）** + `mfg.css` 的
  `.gantt-bar.closed` / `.gantt-legend .chip.closed` + `products.ftl` 图例。
- 新服务 **`mfgDevProjectClose`**（`devProjectClose`，`use-transaction="true"`）+ 页面按钮
  **「结项（跳过剩余 N 步）」**（`div[data-project-close]`，`confirm` 里写清跳过几步）：一次把
  **还没完成、也没跳过**的步骤置为「跳过」（`openStepsOf(trackId, statusByStep)`，纯函数、单测钉住），
  有完成日的步骤一个字不动；项目状态改「已结项」并**清掉 `actualLaunchDate`**（它没量产）。
  已量产 / 已取消的项目**拒绝**（各一句中文），**重复结项不报错**、只回 `closedSteps=0`。
- **`closedSteps` 是 String**：`controller.xml` 的 `<redirect-parameter>` 只吃 String（Step 125 那条老结论），
  页面靠 `${parameters.closedSteps}` 显示绿条 `data-project-closed-note`。
- **超期**：`overdueOf` 对「已结项」直接返回 0（和已取消一样），否则一个停在面包板上的项目会永远红着。
  它**不写实际上市日**，所以「已上市」那条判据盖不到它，必须在状态上判。
- **跳过的步骤不算工期样本**：`estimateOf` 的样本按 `doneDate` 判定，跳过的步骤没有完成日，
  所以纯面包板项目只进「每步中位数」的 `partial`，不会被当成「走完整条路线图」的曲线样本。别再给它补完成日。
- **进度那一行的老 bug 顺手修了**：五步都完成/跳过后 `currentStepId` 是 null，页面原来落到 else 分支写
  「当前步骤还没排期」，现在显示 **「路线图已走完（N / N 步都已完成或跳过）」**（`li[data-project-overdue]`）。
- **表单不能放在 `<p>` 里**：第一版写成 `<p data-project-close>`，浏览器一看到 `<form>` 就把段落关掉，
  按钮被甩到段落外面、页面上根本不出现（服务端输出是对的，只有 DOM 里没有）——现在是 `div`。
- 验法：`%TEMP%\jup\check-close.ps1`（**13 项**，ASCII，`-base` 指哪套实例都行）：建 PCB 项目（计划上市日已过）
  → 完成面包板一步 → 页面有结项按钮且在超期 → 结项 → `closedSteps=4`、状态 `MFG_DEV_CLOSED`、
  `data-project-closed` / `5 / 5` / `data-project-overdue="0"`、按钮消失 → 再结项一次 `closedSteps=0` →
  已量产的项目被拒且状态不变。测试实例实测 13/13。
- 回归：单测 **275**（新增 `closesOnlyTheStepsNobodyHasWalked`）、`verify-m13` **54/0**、
  `smoke-dev-pages` **28/28**、`check-prod-237` **27/27**，`mfg.css?v=52`。三套实例已发版。

## 换 B1 打标签：纸型 40×30、384 点打印头与两套流程（Step 285/286）

用户的 B1 到了，纸是 **40mm 宽 × 30mm 高**。**B1 是 203dpi、打印头 384 点（48mm），不是 300dpi**
（那是 B1 Pro）——真机诊断日志（B1-IA22170502，2026-11-04）里看得很清楚：

| 探针 | 回什么 | 说明 |
| --- | --- | --- |
| `0x40[08]` 型号 | `48 10 00` | 0x1000 = B1 |
| `0xDC[03]` 心跳 | `de 06 01 06 13 01 80 02 02 01 00` | 里面的 `01 80` = **384 点**，384 / 48mm = 8 点/mm = 203dpi |
| `0xA5[01]` 状态 / `0x40[01]` 浓度 / `0x40[0b]` 序列号 / `0x40[09]` 固件 / `0x1A[01]` 耗材 | 都答 | 这台机器**握手是答的**（D11 不答） |

所以纸与点数：40mm 纸 = **320 点**宽、30mm 高 = **240 行**，位图按**整条打印头 384 点**画、
内容在纸宽（320 点）里居中（打印机把位图靠左还是居中都对得上纸）。

- 页面（`outboundLabel.ftl` 的蓝牙那一块）：「纸长」换成 **「纸型 `#d11Paper`」**
  （B1 40×30 / B1 50×30 / D11 12×22 / 12×30 / 12×40，默认 40×30），加 **「码里 `#d11Code`」**
  （`mid` 单号 + 项目名 + 件数 / `big` 整份清单 / `small` 只有单号）与 **「流程 `#d11Flow`」**
  （`auto` 按纸型 / `v1` D11 那种 / `v4` 9 字节开始包）——流程那个下拉是**给真机试错用的**，
  什么时候验通了就把它拿掉、直接按纸型定。
- **第一次（Step 285）按 300dpi 发，打出来是空白条**：位图 472 点比打印头 384 还宽、行数 354 也超过
  30mm 纸的 240 行，打印机什么都没印。教训：**点数要拿打印机自己报的打印头宽度算，不要按型号猜 dpi**。
- 驱动（`niimbot.js`）：`print(bits, w, h, {family})`——`v1`（默认）就是 D11 那条（`0x03` 开页、PrintStart 1 字节）；
  `v4` 是 300dpi 那一代（PrintStart 9 字节、没有 `0x03`）。**B1 现在走 v1**。
- **行包的黑点数是 4 个字节**（`rowFrames(bits, w, h, countBytes)`，`width > 96` 时传 4）：
  一字节版本在 384 点上会溢出（320 个黑点写成 64），B1 每行 48 字节位图、
  整包 = 7 + 2 行号 + 3×4 点数 + 1 + 48 = **70 字节**；D11（96 点）仍是一字节、25 字节一包。
- 单测：`niimbot-test.js` **53 项**（B1 那组：有 `0x03`、PrintStart 1 字节、240×384、每行 70 字节、
  320 个黑点不被截成 64；v4 那组仍在，钉 9 字节/354×472/81 字节）；`d11-page-test.js` **27 项**
  （多 40×30 那一步：240 行 × 384 点、第一列是白的=内容居中）。**页面测试的夹具是渲染出来的页面**
  （`%TEMP%\jup\js-check\d11-label-test.html`）——改了 `outboundLabel.ftl` 就要重新取一份
  （`f:\build-ofbiz\fixture3.bat`：登录 → `outboundLabel?outboundId=…&label=small` → 存成那个文件），
  否则跑的还是**旧脚本**（Step 285 就被它骗过一次：旧脚本用 `d11Length`，新页面已经没有那个下拉）。
- **真机进度**：握手、型号、浓度、序列号都通了；打出来还是空白/位置不对时，把「流程」换成另一个再点一次，
  并把日志（`→` 我们发的 / `←` 打印机回的）发我。下一步可能要调的：`0x13` 要报打印头宽还是纸宽、
  以及 `0x23` 标签类型。
- **第二份真机日志（Step 287）：所有命令都应答、进度报 1/1，纸还是空白** —— 说明尺寸、份数、开关页都对，
  问题在**行包**。所以把三段黑点数改成「这一行的前 / 中 / 后**各三分之一**」，默认一字节：
  `third = ceil(stride / 3)`，96 点（12 字节）→ 4/4/4 = 32/32/32（与老实现完全一致，D11 不受影响），
  384 点（48 字节）→ 16/16/16 = 128/128/128，567 点 → 189，一字节（255）都装得下。
  以前按「每 4 字节一段」切，在 48 字节的行上第三段会算成 320（溢出成 64）。
- **新增「试打四种组合」按钮**（`#d11Try`，`data-d11-try`）：一次打四张测试条，分别是
  `v1 + 1 字节` / `v1 + 4 字节` / `v4 + 4 字节` / `v4 + 1 字节`，每张前在日志里写明是哪种，
  中间停 2.5 秒等纸出来——真机上「哪张印出来了」就是答案，不用我改一版再试一版。
  `print()` 因此多了 `countBytes` 参数（默认 1）。
- 单测：`niimbot-test.js` **53 项**（B1 那组改成 61 字节一包、三段 128/128/128；v4 那组显式传 `countBytes: 4`，
  钉 81 字节与 160/160/152）、`d11-page-test.js` **27 项**、`gatt-retry-test.js` 11 项。
- **真机第二轮（Step 288）：4 字节黑点数才是这台 B1 要的**。用户按「试打四种组合」打了 4 张：
  **第 2、3 张（4 字节）印出来了，第 1、4 张（1 字节）是空白**。所以 `countBytes` 的默认值改成
  **宽头（>96 点）4 字节、D11（96 点）仍 1 字节**，`试打` 的四种组合也把 4 字节的两种排到前面。
- **内容压在标签最上沿**：黑带印成了最顶上的一条细线（一部分落到间隙上），所以另外两件：
  ① 位图顶上补 **12 行空白**（`leadRows`，1.5mm，只对宽头做）——内容整体下移，标签上沿留出余量；
  ② **测试条改成印满整张标签**（上下各一条黑带 + 刻度 + 尺寸文字），一眼就能看出上下边界对不对。
- **开页后先停 150ms、前 16 行按 30ms 慢慢发**（`WARM_UP_ROWS` / `WARM_UP_PACE_MS`）：
  一口气灌行包时最上面几行容易被吞（真机上黑带没出来就是这么来的）。
- 单测：`niimbot-test.js` 53 项（宽头默认 4 字节 → 70 字节一包、三段 128 大端）、
  `d11-page-test.js` **28 项**（测试条改成 240 行满页、顶上 12 行是空白）。
- **Step 289：试打拆成 ①②③④ 四个按钮**（`#d11Try1..4`，`data-d11-try`）——
  上一版「一次打四张」把三样改动（满页 240 行、顶上补 12 行、慢发）一起上了，结果**四张全空**，
  分不清是哪一样坏的事。现在一个按钮一张、只改一个变量：
  ① 88 行（Step 287 打出来过的尺寸）+ 不补白 + 快发 → ② 满页 + 不补白 + 快发 →
  ③ 满页 + 顶上补 12 行白 + 快发 → ④ 满页 + 补白 + 慢发。`print()` 因此多了 `slowStart`（默认 true）。
  **别再一次改三个变量**：真机上「空白」和「位置不对」是两回事，一次一项才能定位。
- **Step 290：这台 B1 要「整页高度 + 第 0 行有墨」，所以加了点火线（primer）**——四个按钮的实测结果
  （2026-11-04）是 **② 打出宽黑带、①③④ 全是空白**（而且空白的那几张打印机还是空跑一页）。
  对上了三件事：① 页高必须等于纸高（88 行的那个就不印）；② `countBytes` 必须 4；③ **第 0 行全白时它整页作废**
  ——③（满页 + 顶上 12 行白）也是空白，而 ②（满页、内容从第 0 行起，二维码/单号本来就画在第 0 行）能印，
  所以差别就在「第一行有没有墨」。
  - 新函数 `withPrimer(bits, widthPx, heightPx, rows)`：把顶上 `rows` 行整行涂黑；`settings()` 多给
    `primerRows = paper.head > 96 ? 1 : 0`（宽头 1 行 = 0.125mm 头发丝，D11 不加，它本来就没有这个毛病）。
    正式打印与测试条都过一道 `withPrimer`，所以纸上最上沿会有一条极细的黑边——**别为了好看把它删掉**，
    删了整页就白打。
  - 试打 ①②③④ 重新分成「只改点火这一个变量」：① 满页、无点火（对照，已知空白）→ ② 12 行白 + 第 0 行 1 点高点火线
    → ③ 12 行白 + 顶上 6 行黑带（更强） → ④ 12 行白、无点火（对照，已知空白）。
    四个都用 `countBytes: 4` + `slowStart: false`，把「4 字节黑点数」和「慢发」这两个变量钉住。
  - **内联脚本先做语法检查**：`outboundLabel.ftl` 里的脚本由浏览器直接跑，一处语法错（曾经插入过字面 `\n`）
    页面照样渲染、点按钮才抛 `SyntaxError`，用 `servedjs.bat`（取渲染出来的页面 → `node --check`）先过一遍，
    再跑 `run-js-tests.bat`（53 + 29 + 11）与 `d11-page-test.js` 的夹具刷新（`fixture1.bat` + `fixture3.bat`）。
- 回归：单测 275、`verify-m13` **54/0**、`smoke-dev-pages` **28/28**、`check-prod-237` **26/27**
  ——少的 1 项是「jar 是刚编的」：这几轮**没改 Java**，生产 jar 的时间戳没变，属于预期。
- **Step 291：行包必须是 total 模式（一条黑块的真凶），Step 287/288 的「4 字节黑点数」结论作废**——
  点「蓝牙打印」印出来的是一条**巨大的黑块**（同一行重复几十次）加左边一条细竖线，不是二维码和文字。
  对着协议文档一看就明白：`0x85` 的数据是
  **`[行号高, 行号低, 0x00, 总黑点数(低), 总黑点数(高), 重复次数, ...stride 字节位图]`**
  ——头只有 **6 个字节**，黑点数是**一个 16 位的总数**（原文：*both tasks use total mode*，
  `[00, total_lo, total_hi]`）。我们发的是「三段各一个计数」的 4 字节版，头有 15 个字节：
  打印机于是把**多出来的 9 个字节当成了位图的开头**，像素整行左移 72 点；更糟的是
  **`run`（重复次数）被读成第一个计数**（常常几十），于是同一行被重复几十次 → 那条黑块。
  三个字节都能对上，所以「三段计数也能印出东西」这条实测结论是**假象**：字节流里有内容而已。
  - `rowFrames(bits, width, height)` 现在只发 total 模式，`countBytes` 选项**删掉**
    （包括页面 `tryOne` 里的 `countBytes: 4`）。D11 与 B1 都是 `b1` 任务，同一套布局。
  - 出处是 `iscarelli/niimbot-web-bluetooth` 的 **`docs/protocol-v4.md`**（和 AGENTS Step 261 引的是同一份）：
    里面还写着 B1 = 型号 `0x1000` / 协议 3 / **203dpi / 384 点**（与我们 `0x40[08]`、`0xDC[03]` 的实测一致）、
    B1 Pro = `0x1001` / 300dpi / 567 点、`0x13` 的 b1 版是 **6 字节**（`H, W, 00, 01`，最后两位是份数）、
    `0x01` 的 b1 版是 **7 字节**。这几条我们还没改（现在发 4 字节 / 1 字节，机器照样接受并出纸），
    要改的时候知道去哪儿查。
  - **教训**：判定“哪种写法对”不能只看“印出来有没有东西”——错位的字节流也能有墨。
    先按协议文档对一遍字段长度，比一轮一轮试快得多。
  - 单测：B1 每行 **61** 字节（7 + 2 + 1 + 2 + 1 + 48）、全黑行 total = **384 (0x0180)**；
    v4 每行 **72** 字节、472 点行 total = `0x01D8`；D11 仍是 25 字节，但头变成 `00 00 00 60 00 01`。
- **Step 292：B1 走协议里的 `b1` 任务（开始 7 字节 + 尺寸 6 字节），空跑 5 张纸的毛病在这**——
  Step 291 的行包改对之后，同一台 B1 的日志显示：设置命令全部应答、`0xD3`（收到的行数）报到 239、
  关页有 `0xE4`、进度 `0xB3` 报 `page=4`，**但纸上是空的**，而且**空跑了 5 张**。
  两个诊断点合起来指向同一条命令：`0x13` 的应答是 `14 0100`（两个字节，D11 只有一个），
  说明这一代固件读的是**长格式**；再加上「份数 1 却出 5 张」，就是 `0x01` 也只发了 1 个字节、
  页数被读成垃圾。
  - 于是按 `docs/protocol-v4.md` 的 `b1` 序列补出第三套流程（`family: 'b1'`）：
    `SetDensity` → `SetLabelType` → **`PrintStart` 7 字节 `[页数高, 页数低, 0,0,0,0,0]`** →
    `PageStart 0x03` → **`SetPageSize` 6 字节 `[H, W, 0x00, 份数]`** → 行包 → `PageEnd` → 轮询 → `PrintEnd`。
    **不发 `0x20`（允许清除）与 `0x15`（份数已经在 `0x13` 里）**。
  - 页面：`40x30` / `50x30` 两个纸型改成 `family: 'b1'`（D11 的 `12x22/12x30/12x40` 仍是 `v1`，
    那条路已经印对过，别动）；「流程」下拉多了 `b1` 一项；试打按钮现在把 `job.family` 一起传下去
    （以前漏传，所以试打一直走的是 D11 那套，和正式打印不是同一条路）。
  - 还没验证的：`0xDC[03]` 回的是 `0xDE`（Basic 心跳），按文档「Basic 不解字段」，我们读的
    `bytes 4-5 = 01 80 = 384` 只能说与文档一致，不算独立证据；`0x40[08]` 的型号 `48 1000` 同理。
  - 单测：`niimbot-test.js` **54** 项（B1 那组换成 `family: 'b1'`：7 字节开始、6 字节尺寸带份数、
    不发 0x20/0x15）、`d11-page-test.js` **29** 项（纸型 40×30 就是 b1 任务）。
- **Step 293：B1 打出来了（2026-11-04，同一台 B1-IA22170502）**——`b1` 任务 + total 模式行包之后，
  40×30 的纸印出完整标签：二维码 + 单号 + 项目名 + `13行/16件`，位置正确、**只出 1 张纸**。
  - **这台机器的完整可用序列**（照 `docs/protocol-v4.md` 的 b1 分支）：
    连接包 `03 55 55 C1 01 01 C1 AA AA` → 握手（`0xA5[01]` / `0xDC[04]` / `0xDC[03]` 三条都答）→
    `0x23[1]` 标签类型 → `0x21[2]` 浓度 → **`0x01` 7 字节 `[页数高, 页数低, 0,0,0,0,0]`** →
    **`0x03[1]` 开页** → **`0x13` 6 字节 `[H_hi, H_lo, W_hi, W_lo, 0x00, 份数]`** →
    每行一个 `0x85`（**total 模式**：`[行号(2), 0x00, 总黑点数(2), 重复(1), ...位图]`）→
    `0xE3[1]` 关页 → 轮询 `0xA3` 到 page == 份数 → `0xF3[1]`。
    **不发 `0x20`（允许清除）与 `0x15`（份数在 `0x13` 里）**。
  - 成功那次的日志特征（下次出问题就拿这几行比）：
    `开始打印（b1 7 字节，页数 1）已应答 02`、`开页 已应答 04`、`页面 240 行 × 384 点 已应答 14`、
    `← d3 00c701` / `← d3 00ef01`（收到的行号，最后一个是 239）、`← e4 01`、
    `← b3 000164…`（进度 **1 / 1**）、`← f4 01`。
  - 纸型：`40x30` / `50x30` 走 `b1`；D11 的 `12x22` / `12x30` / `12x40` 仍走 `v1`（那条路早就印对过，别动）。
    位图仍按**整条打印头** 384 点宽画、内容居中：40mm 纸 = 320 点，居中算在 384 上还是 320 上都落到同一点，
    实测左右各留约 4mm，1mm 以内看不出来。
  - **这几个读数不算证据**（文档也不认）：`0xDC[03]` 回的是 `0xDE`（Basic 心跳，「不解字段」），
    我们读的 `bytes 4-5 = 01 80` = 384 只能说与文档一致；`0x40[08]` 的 `48 1000` 同理。
  - 排查路径（三轮，每轮只改一个变量，全靠真机日志定案）：页面与内容位置（满页 / 点火线）→
    行包布局（三段计数 → total 模式）→ 打印任务变体（1 字节开始 → b1 的 7 字节开始 + 6 字节尺寸）。
    **看应答的字节数最省事**：`14 0100` 两个字节说明是长格式，`b3 …0004…` 说明页数被读成垃圾。
- **Step 294：收尾——删掉排查用的按钮，「码里」默认整份清单，码画到最大**：
  - 页面上**只剩**「蓝牙打印 / 打印测试条 / 诊断」，`试打①②③④` 与「流程」下拉都删了：
    流程现在**由纸型决定**（`40x30` / `50x30` → `b1`，`12x22` / `12x30` / `12x40` → `v1`），
    `settings()` 不再读 `#d11Flow`。要再排查就按 Step 290~293 的四个变量一个一个加回来，
    **一次只改一项**（注释里留了这句话）。
  - 「码里」默认改成 **整份清单**（原来默认「单号 + 项目名 + 件数」）：那种码只有 43 字节，
    扫出来看不到料。整份清单时纸上只印**二维码 + 项目名**，码占满可用高度——
    40×30 的纸边长 **203 点 ≈ 25mm**、每模块 0.35mm（手机在 0.3mm 上下就是极限，别再把字塞回去）。
    实测 `OUT-261101-01` 的码里是 12 行明细 + `12 行 / 共 15 件`（名字按 24 字截断，预算 420 字节）。
  - 画码时 **`ctx.imageSmoothingEnabled = false`**：缩小时模块边缘不再变灰，阈值一判就是一团糊（码越密越明显）。
  - 单测：`d11-page-test.js` **30** 项（新增「整份清单的码画得够大（≥ 190 点、正方形）」，
    靠假 canvas 记下 `drawImage` 的框来判断）。
- **Step 295：标签二维码去掉中心 logo，并把码撑到整张纸**（用户报「识别略困难」）：
  - **logo 去掉**：OFBiz 的 `generateQRCodeImage` 会在码正中间盖上 `qrcode.default.logoimage`
    （默认是 OFBiz 自己的图）。现在把这条系统属性写成**空字符串**——服务里
    `UtilValidate.isNotEmpty(...)` 一判就整个跳过 logo。
    40×30 的纸只有 73 个模块，中间那块白底 logo 吃掉 3 个，正好压在手机上找**对齐图案**的地方。
    `MfgDevBomEvents.ensureNoQrLogo`（原名 `ensureOurQrLogo`）传空路径；`qrLogoEnsure` 改成
    「IN 里有 `logoPath` 但为空 = 不画 logo」（以前空值会被当成没传、直接返回不改）。
    `webapp/mfg/images/logo-qr.png` 与 `tools/make-qr-logo.ps1` 留着没删，想恢复就传回那个路径。
  - **码撑满**：顶部留白 12 行 → **8 行**（1mm）、码在画布里的顶偏移 2 → **0**、项目名 13px → **11px**，
    40×30 的纸上码从 **203 → 210 点（26mm）**，每模块 **0.36mm**；项目名仍在码下面居中。
  - **物理上限**（别再指望“再大一点”）：30mm 高的纸给一个正方形码最多约 **28mm**。
    现在的文本（12 行、名字截 24 字）是 QR v12 → **73 模块**（含 8 模块静区）= 210 点 / 73 = 2.88 点。
    要让每模块到 0.45mm（手机很稳）**只能减字数**：名字截到 16 字 ≈ 65 模块 → 0.40mm；
    截到 12 字 ≈ 61 模块 → 0.43mm。名字长度候选在 `MfgDevBomServices.labelTextOf`（24 / 16 / 10）。
  - 验法：`outboundQr?size=big` 取回来的 PNG 从 14 KB 降到 12.6 KB（没有 logo 了）；
    `d11-page-test.js` **30** 项（码 ≥ 205 点、正方形）；单测 **275**、`check-prod-237` **27/27**
    （这次动了 Java，jar 时间戳那一项也过了）。
- **Step 296：项目上的「备注」改成「说明」，并且能给几句话**（`dev.ftl` 的立项表单）：
  `<textarea name="note" rows="3" cols="56" data-project-note="Y">`——**字段名仍是 `note`**，
  所以 `mfgDevProjectSave` 一个字都没改。换行能存能回显（textarea 里是 `&#xa;`）。
  两个小注意：① `${project.note!''}` 已经是转义过的字符串，**不要再 `?html`**；
  ② `<textarea ...>` 的 `>` 与值之间**不能有换行**，否则存回来的值开头会多一个换行。
  验法（test 实例）：表单里是 textarea、旧的「备注 <input」不见了；POST 两行说明 → 回显两行；
  `verify-m13` **54/0**、`smoke-dev-pages` **28/28**、`check-prod-237` **27/27**。
- **Step 297：说明的标签放框上面，项目详情里把它显出来**（同一天的追加要求）：
  - 表单里 `说明<br/>` + textarea：标签贴着框的左下角时看着像框自己的脚注，放上面才读得对。
  - 项目详情那段 `<ul>` 末尾多一行 `li[data-project-note]`：`说明：<span class="note-text">全文</span>`，
    没写就显示 `—`（让人知道这一格是空的，而不是页面漏了字）。
  - **换行用 CSS 保**：`mfg.css` 加 `.note-text { white-space: pre-line }`——值里的换行是 `&#xa;` 实体，
    浏览器解码后是换行字符，默认会被压成空格；`pre-line` 才把每一行照原样断行（`mfg.css?v=53`，五处 `<link>` 一起加）。
  - **验页面别用 `findstr /C:"中文"`**：`.bat` 里写中文时 cmd 按 ANSI 读，搜索串变乱码、永远匹配不上
    （这次两条断言都是这么“假不存在”的）。用 `data-project-note="Y">` 这种 ASCII 特征，
    或者用 `.ps1` 以 UTF-8 读进来过滤再写到 txt 看。
- **Step 298：「保存项目」按钮跟 textarea 底边对齐**：`textarea` 的基线是它**最后一行**的基线，
  和按钮排在同一行时按钮会被顶高一截（看着像浮在框的中间）。外面套一层 `span.note-row`
  （`display: inline-flex; align-items: flex-end; gap: .8em`），两者底边就齐了——
  在浏览器里量到的差是 **0 像素**（`textarea` 底 232.47 / 按钮底 232.47）；
  用户把框拖高时按钮也一直跟着底边走。`mfg.css?v=54`。
- **Step 299：手工添加的元件能补位号、能删掉**（用户报「自己添加的元件无法编辑和删除，忘了填位号就再也填不上」）：
  - **位号改成可编辑**：`dev.ftl` 的「位号」那一格从 `${r.designators}` 换成
    `<input name="designators" form="bomRowN">`；`mfgDevBomItemSave` 多一个 IN `designators`，
    **只有表单真的带了这一项才写**（`context.containsKey`）——整表保存走的是同一个 `applyItemEdit`，
    它不知道位号，不能被清空。
  - **手工添加的行可以删**：`mfgDevBomItemSave` 多一个 IN `delete=Y` → `deleteTypedInItem`：
    只认 `sourceId = MFG_BOM_MANUAL` 的行，**先把它锁的料放回货架**（`releaseProjectReservation`，
    数量取这一行的 `lockedQty`），再删行、再 `updateHeadCounts`；库存本身不动（这一行只锁过料）。
    **导入的行一律拒绝**并说明原因——sketch 里有它，删了下次导入还会回来（要真不要就去改 sketch）。
  - 页面：`<button type="submit" form="bomRowN" name="delete" value="Y" data-bom-delete="行号">删除</button>`
    （只在手工行出现，`confirm` 里写清「它锁的 N 个会放回货架」）；
    删完目标行已经不在了，所以跳转落到 `#devbomitems`（`parameters.deletedLine` 那条分支），
    并在表格上方显示绿条 `p[data-bom-deleted]`（「已删掉第 N 行（料号 X）」）。
  - 巡检脚本 `F:\build-ofbiz\check-bom-edit.ps1`（**10 项**，test 实例）：加一个手工件 →
    位号是输入框、行上有删除按钮 → 事后填 `U1` 能存 → 导入的行没有删除按钮、服务拒绝删它 →
    删掉手工行后行消失且页面有 `data-bom-deleted`。**断言「删完的绿条」要读 POST 的重定向结果**，
    再 GET 一次（不带 query）是拿不到 `parameters.deletedLine` 的。
- 回归：单测 275、`verify-m13` **54/0**、`smoke-dev-pages` **28/28**、`check-prod-237` **26/27**
  ——少的 1 项是「jar 是刚编的」：这几轮**没改 Java**，生产 jar 的时间戳没变，属于预期。
- **Step 300：型号编码写错了可以改、没用过的型号可以删**（用户报「如果型号写错了，无法修改。能修改吗？能删除吗？」）：
  型号编码是 `MfgProduct` 的主键、同时是**十张表的外键**，所以不能就地改，两条服务都放在
  `MfgProductServices`（描述符 `servicedef/product-services.xml`，两个都是 `use-transaction="true"`）：
  - **`mfgProductRename`（IN `oldCode` / `newCode`，OUT `productCode`=新码、`renamed`=搬了几行，String）**：
    **先按新编码复制一行**（`GenericValue.create(old)` 改主键再 `create`），再把引用一处一处搬过去，
    最后才 `delegator.removeValue(old)`——就地改主键会在两边各撞一次外键。
    搬的清单就是 `renameProductWhere` 那一串：`MfgProductStageReview` / `MfgBomItem` / `MfgBomVersion` /
    `MfgRouting` / `MfgProductImage` / `MfgWorkOrder` / `MfgSn` / `MfgDevProject` / `MfgDevEco` /
    `MfgSoftwareProject` / `MfgSalesOrderItem`，加三类特殊行：**别的型号的 `previousProductCode`**、
    **成品批次**（`MfgMaterialLot` 里 `lotKindId = MFG_LOT_PRODUCT` 的行，料号就是型号编码）、
    **型号的附件**（`MfgAttachment` 的 `ownerTypeId = MFG_ATT_PRODUCT` + `ownerId`），最后 `moveStockSetting`
    （安全库存那张表主键是料号）。**加新表存型号编码时，这张清单要跟着加**，漏一张就是“点不看”的死链接。
  - **有 BOM 版本的型号拒绝改名**：版本号是 `型号-Vn` 拼出来的，改名等于连版本号一起迁移（还要重指版本行、
    工单、ECO 和型号的当前版本）。话术让人**把旧型号改「停用」再按新编码建一个**——写错编码一般发生在
    导第一个 BOM 之前，所以这条限制实际很少碰到。
  - **`mfgProductDelete`（IN `productCode`，OUT `deleted`）**：先数一遍谁在用它（BOM 版本 / 旧 BOM 表 / 工序 /
    工单 / SN / 开发项目 / 变更单 / 软件项目 / 销售单行 / 成品批次 / 安全库存），**有就拒绝并把数量和表名点出来**；
    一个都没有才删“属于型号自己”的东西：阶段评审、老的商品图、附件、别人指向它的 `previousProductCode`（置 null，
    别人的行留着），最后删型号行。**「暂时不用」用状态「停用」，删除只给那些本来就不该存在的行**。
  - 页面 `products.ftl`：顶部多了 `<fieldset>` 「改编码 / 删除型号」（改名表单的旧编码从当前选中的型号预填，
    旁边一行小字说明 BOM 版本的情况）；列表每行多一个「操作」列（`button[data-product-delete]`，
    `confirm` 里写清“被引用的型号删不掉”），BOM 明细行那个嵌套表的 `colspan` 从 12 加到 13。
    两条服务的 notice 用 `p.ok[data-product-renamed="新编码"]` / `p.ok[data-product-deleted="编码"]` 显示，
    巡检照这两个属性断言，不碰中文。
  - 巡检 `F:\build-ofbiz\check-product-edit.ps1`（**11 项**，test 实例）：建一个空型号 → 改成新编码
    （旧编码查不到、新编码在列表里、页面有 `data-product-renamed`）→ 改到一个已占用的编码被拒、模型还叫原名
    → 导一行 BOM 后再改名被拒且新编码没被建出来 → 有 BOM 的删不掉 → **建一个开发项目指着的型号也删不掉**
    → 空型号删得掉且页面有 `data-product-deleted`。
    **两条断言写法上的教训**：① 判“型号还在列表里”要匹配**编码那一格**的链接
    （`/mfg/control/products?productCode=X">X<`），只用 `>X<` 会命中同一行的 **SN 前缀格**——改名后 SN 前缀还是旧的，
    于是“旧编码还在”这个假失败；② **别用 `class="error"` 判断“被拒绝”**：几个页面上常驻着带这个类的小提示，
    用它断言等于永远为真（本次就因此把“删一个在用型号”当成通过，其实那型号真被删掉了）。
    被拒与否一律看**数据有没有变**（型号还在不在、编码有没有换）。
  - 回归：单测 275、`verify-m13` **54/0**、`smoke-dev-pages` **28/28**、`check-prod-237` **27/27**；
    `verify-m11` 是 **54 OK / 1 FAIL**，那一项是 `search narrows the list -> 0 vs 0`——开发库 Step 239/240 清过测试数据后
    **工单列表本来就是 0 条**，与本次改动无关（脚本假设列表里至少有单才比得出来）。
- **Step 301：软件项目的备注也换成 textarea**（用户报「软件项目的备注，希望是 textarea」，截图指的就是
  `/mfg/control/software` 的「新建 / 更新项目」表单）：
  `software.ftl` 里「实际工时 / 实际成本 / 对外报价」留在原来那一行，**备注单独一行、标签在框上面**
  （`备注<br/>` + `<textarea name="note" rows="3" cols="56" data-software-note="Y">`），
  外面套 `.note-row`（`inline-flex; align-items: flex-end`），**「保存项目」挪进这一行**，
  于是按钮底边跟 textarea 底边齐（在测试实例里量到差 **0 像素**：912.26 / 912.26）——与 Step 298 的项目表单同一套。
  台账那一列的 `${x.note}` 加 `class="note-text"`（`white-space: pre-line`），否则存进去的换行会被压成空格。
  两个注意：① `<textarea>` 的 `>` 与值之间**不能有换行**；② 表单其它字段读的是 `parameters.*`，备注也跟着读
  `parameters.note`（这页的表单是“新建”口径，不回调型号那一行的旧值）。
  验法（测试实例，Playwright）：表单里是 `textarea[name=note]`（3 行 × 56 列）、外面有 `.note-row`、
  旧的 `input[name=note][type=text]` 不见了、按钮底边差 0 像素；存一条两行备注 →
  台账那一格是 `note-text`、`white-space: pre-line`、文本里保留 `\r\n`。
  回归：`verify-m34`（软件项目那一页）**30/0**、`verify-m13` **54/0**、`smoke-dev-pages` **28/28**；
  `check-prod-237` **26/27**——少的 1 项是「jar 是刚编的」（这一轮只改模板，`gradle jar` 判定 UP-TO-DATE、
  jar 时间戳没变，与 Step 299 那次同一原因）。三套实例已发版。
- **Step 302：点台账里的编号就能改这一条软件项目**（用户报「没有方便地编辑已有软件项目的方法」）：
  以前编号只是个链接，点过去还是那张**空表单**（表单读的是 `parameters.*`，只有编号被隐藏域带过去）。
  - 数据：`mfgSoftwareProjectList` 多一个 IN `projectCode`、多一个 OUT `selected`（`java.util.Map`），
    命中的那一行原样交出去；行里另加 **`ufpInput`**（见下）。屏幕 `software` 把它从
    `parameters.projectCode` 传进去（**IN / OUT / `<field-map>` 三处都要加**，漏一处筛选或回填就静默失效）。
  - 模板：`editing`（`sel.projectCode` 有值）时标题变「修改项目 SW-…」，下面一行小字说明 + 「先清空表单」的链接；
    所有输入框与下拉都回填（`sel.*` 优先、退回 `parameters.*`，`fld()` 统一把数字写成三位小数、日期写成 `yyyy-MM-dd`），
    备注 textarea 也跟着回填。台账那一行的编号链接带 `#swForm` 与 `data-software-edit`，被改的那一行加
    `class="saved-row"`（淡绿底，Step 201 的样式）。
  - 保存成功后 `softwareProjectSave` 本来就重定向到 `?projectCode=<新号>`，于是页面重新渲染成“这一条”，
    模板末尾一小段脚本 `jumpUnderNav(#swForm)` 把表单顶到导航条下面（重定向丢锚点，靠它回到刚才那一块）。
    **只有 `editing` 时才输出那段脚本**：直接打开 `/software` 不跳（`scrollY` 仍是 0）。
  - **别把算出来的功能点回填进输入框**：`toSoftwareProjectMap` 里 `map.putAll(cost)` 的 `ufp` 是**按 ILF / EIF 算出来**的
    （原表 `ufp` 为空时），回填再存回去就等于把“算的”冻成“填的”——实测 ilf=3 时功能点列仍是 0、金额 0.00，
    再改 ILF 也不动了。所以行里另给 `ufpInput` = 表里那个值，表单只读它。
  - 验法（测试实例，Playwright）：直接打开 `/software` 不跳、标题「新建 / 更新项目」；点编号 →
    `?projectCode=…#swForm`、标题「修改项目 SW-…」、名称 / 两行备注 / 类别 / 状态 / 功能点耗时率 40 / 日费率 1760 /
    计划结束日都回填、台账那一行 `saved-row`、表单顶在 87px（导航条下面）；改负责人 + 实际工时 + 内部逻辑文件后保存 →
    仍停在这一条、台账 功能点 **105**、实际人天 **1.5**、含税报价有值、功能点框仍是空的；
    `?projectCode=` 写一个不存在的号 → 回到新建口径、无 FTL 报错。
  - 回归：单测 **275**、`verify-m34` **30/0**、`verify-m13` **54/0**、`smoke-dev-pages` **28/28**、
    `check-prod-237` **27/27**；`verify-m11` 仍是那条 `search narrows the list -> 0 vs 0`（开发库工单列表本来就是 0 条，
    与本次无关）。三套实例已发版。
- **Step 303：软件项目也有「在做哪一步」，于是能挂到产品的那一步下面**（用户报「软件项目缺少了【在做哪一步】，
  导致软件项目挂不到产品下」）：
  - 实体 `MfgSoftwareProject.stageId`（`id`，可空）——与开发项目的 `stageId` **是同一个指针**，指向型号的五道阶段。
    **三套实例启动时自己补列**（日志 `[addColumn] sql=ALTER TABLE OFBIZ.MFG_SOFTWARE_PROJECT ADD STAGE_ID VARCHAR(20)`），
    不用跑手工 SQL。
  - `mfgSoftwareProjectSave` 多一个 IN `stageId`，只认那五个 `MFG_STAGE_*`（不认就回中文错误）；
    表单「软件项目」的型号后面多一个 **「在做哪一步」** 下拉（（不指定）+ 概念 / 设计 / 打样 / 试产 / 量产）。
    **选空会真的清掉**：空值确实传到了服务（实测把两个下拉都选空保存，台账回到「未挂型号」）。
  - 软件台账多一列 **「型号 · 在做哪一步」**（行上 `data-software-hangs="型号|阶段"`，没挂型号显示「未挂型号」）。
  - **产品页「阶段与项目」表现在也列软件项目**：`projectsOf` 除了 `MfgDevProject` 还读 `MfgSoftwareProject`
    （`kind=software`、`plannedLaunchDate` 取 `plannedEndDate`），所以 `projectsByStage` 自然把它们按阶段分进去；
    行上 `data-project-kind`，链接指 `/mfg/control/software?projectCode=…#swForm`，路线图那一格写灰字「软件」。
    **甘特图仍然只画阶段评审与开发项目**（软件项目有自己的状态与页面，混进图里要么颜色说谎、要么图例得再加一档），
    页面小字写明了这一点。
  - 顺手补：`projectStatusLabel` 原来没有 `MFG_DEV_CLOSED`（已结项的项目在表里显示成「进行中」），并加了四个 `MFG_SW_*`。
  - 验法（测试实例，Playwright）：表单里「在做哪一步」是六个选项；给 `SW-261104-04` 选型号
    `AuroraTessellation-NFC` + 打样保存 → 台账那一格「AuroraTessellation-NFC · 打样」，产品页 `#productProjects`
    出现两行（`DEV-261029-02` 设计 / `SW-261104-04` 打样，`data-project-kind` 分别是 dev / software，软件那行链回软件页），
    甘特图仍是 5 个评审 + 1 个开发项目，页面无 FTL 报错；再把两个下拉选空保存 → 台账回到「未挂型号」。
  - 回归：单测 **275**、`verify-m34` **30/0**、`verify-m13` **54/0**、`smoke-dev-pages` **28/28**、
    `check-prod-237` **27/27**；`verify-m11` 仍是那条老项。三套实例已发版；**prod 的 `admin` 口令改过（登录 401）**，
    所以 prod 只验了启动日志里的 `addColumn` 与部署副本的 `entitymodel.xml`（脚本
    `F:\build-ofbiz\check-sw-column.ps1`），页面用 dev 与 test 两套看。
- **Step 304：软件项目的备注从 255 字放宽到 2000 字，并在框下面显示「已输入 N / 2000 字」**（用户贴了一段
  700 字的项目说明，保存回 `A truncation error ... shrink VARCHAR ... to length 255`，问「备注字数限制是多少？
  能显示当前字符数和限制字符数吗？」）：
  - 字段原来是 OFBiz 的 `description` = VARCHAR(255)。**想用 `very-long`（CLOB）走不通**：Derby 拒绝把 VARCHAR
    改成 CLOB（实测 `ERROR 42Z15: Invalid type specified for column 'A'. The type of a column may not be changed.`）。
    所以 `entitydef` 里写成 **`type="url"`（stock 的 VARCHAR(2000) 文本类型）**，上限常量是
    `MfgConstants.MAX_NOTE_CHARS = 2000`。**旧库要跑 `tools/software-note-2000.sql`**
    （脚本 `F:\build-ofbiz\apply-note-2000.ps1 -instance … -stopScript … -deployScript …`，停实例 → ij → 起实例；
    test 201 / dev 6 / prod 3 行都在，三套都跑过）。
  - 页面：标签写「备注（最多 2000 字）」，框下面一行 `<span class="hint" data-note-counter="2000">已输入 N / 2000 字</span>`，
    JS 实时更新，超了这一段变红、title 写「超出 N 个字，存不进去」。**上限从服务来**
    （`mfgSoftwareProjectList` 的 OUT `noteLimit` = `MAX_NOTE_CHARS`），别在模板里另写一个数。
  - 服务：超过 2000 字直接返回中文错误「备注最长 2000 个字（现在 N 个），删掉一些再存」，不再让 Derby 的
    truncation 原文跑到页面上。
  - **`note` 必须 `allow-html="any"`**：用户的说明里带 `<br/>`，默认 `allow-html="none"` 会回
    `In field [note] less-than (<) and greater-than (>) symbols are not allowed.`（Step 175 的老问题）。
    加上以后 `<br/>` 能存进去，但**备注不渲染 HTML**，页面上看到的就是字面的 `<br/>`——要在备注里换行就直接按回车。
  - **被拒时不清空表单**：模板里 `fX` 的取值顺序是 **`parameters.*` 优先、`sel.*` 兜底**。之前写反了，
    服务返回 `error` 视图时 `selected` 有值，刚粘进去的 2100 字会被库里的旧备注盖掉（实测）。
  - 验法（测试实例，Playwright）：打开就是「已输入 0 / 2000 字」；粘 323 字（带 `<br/>`）→ 实时「323 / 2000」、
    保存成功、台账那一格就是全文；粘 2100 字 → 计数变红 + title「超出 100 个字，存不进去」，保存被拒、
    **2100 字原样留在框里**、红条写「备注最长 2000 个字（现在 2100 个）…」。
  - 回归：单测 **275**、`verify-m34` **30/0**、`verify-m13` **54/0**、`smoke-dev-pages` **28/28**、
    `check-prod-237` **27/27**；`verify-m11` 仍是那条老项。三套实例已发版并跑过这次的 ALTER。
  - **顺带确认的安全口径（2026-11-05 用户定：先不开 CSRF）**：备注这种能带 `<`/`>` 的自由文本**不会被脚本注入**——
    实测把 `</textarea><script>…</script><img onerror=…><svg onload=…>` 存进备注，页面上是字面的
    `&lt;script&gt;`，三个回调一个都没跑（服务返回值由 `StringHtmlWrapperForFtl` 转义，模板里没有 `?no_esc`）。
    **但全站的 CSRF 没开**：`security.properties` 的 `csrf.defense.strategy` 是空的（= `NoCsrfDefenseStrategy`），
    理论上第三方页面能诱导已登录的浏览器提交 `/mfg/control/*` 的表单。要开的话：填
    `org.apache.ofbiz.security.CsrfDefenseStrategy` + 所有 POST 表单补 `csrf` 隐藏域（`script/signIn.groovy`
    已经在登录/改密表单里补了，策略不打开就不校验），两个组件的表单与巡检脚本要一起改——**先记在这里，别重复论证**。
- **Step 305：项目开发的「说明」也放宽到 2000 字并显示字数**（用户问「硬件项目的说明，也是 2000 字了吗？」——
  没有，还是 255；他说「做吧」，于是照 Step 304 那一套做了一遍）：
  - `MfgDevProject.note` 同样从 `description`（255）改成 **`type="url"`（VARCHAR 2000）**；
    旧库跑 `tools/dev-project-note-2000.sql`（脚本 `F:\build-ofbiz\apply-devnote-2000.ps1`，停实例 → ij → 起实例），
    test 367 / dev 68 / prod 6 行都在，三套实例已跑过。
  - `devProjectSave` 超过 `MAX_NOTE_CHARS` 回中文错误「说明最长 2000 个字（现在 N 个），删掉一些再存」；
    `note` 的 IN 加 `allow-html="any"`（说明里常要贴 `<br/>` 之类）。
  - `mfgDevProjectList` 多一个 OUT `noteLimit`，`dev.ftl` 的标签写「说明（最多 2000 字）」，框下面一行
    `[data-note-counter]`「已输入 N / 2000 字」，JS 边打边更新、超了变红并把 title 写成「超出 N 个字，存不进去」。
    **JS 用 `textarea[data-project-note]` 定位**，别用 `textarea[name=note]`——这一页以后再放别的 note 框就会选错。
  - **被拒时保留已输入内容**：`fNote = (parameters.note)!((project.note)!)`（先 POST、后库里），
    否则服务回 `error` 视图时详情服务里的旧值会盖掉刚粘进去的一大段（实测：2300 字变成 528 字）。
  - 验法（测试实例，Playwright）：打开是「已输入 0 / 2000 字」；粘 528 字 → 实时「528 / 2000」、保存成功、
    详情「说明：…」那行是全文；粘 2300 字 → 计数变红 + title「超出 300 个字，存不进去」，保存被拒、
    **2300 字原样留在框里**、红条「说明最长 2000 个字（现在 2300 个），删掉一些再存」。
  - 回归：单测 **275**、`verify-m13` **54/0**、`verify-m34` **30/0**、`smoke-dev-pages` **28/28**、
    `check-prod-237` **27/27**；`verify-m11` 仍是那条老项。三套实例已发版并跑过这次的 ALTER。
- **Step 306：附件的备注可以改（六个附件块都生效）**（用户报「硬件项目中的图片等的备注无法修改」，截图是项目资料那张表）：
  - 新服务 **`mfgAttachmentNote`**（`MfgAttachmentServices.attachmentNote`，IN `ownerTypeId` / `ownerId` / `seq` / `note`）
    + 事件 `MfgAttachmentEvents.note` + request-map **`/mfg/control/attachmentNote`**（`response type="none"`）。
    **只改 `MfgAttachment.note`，文件本身一个字节都不动**——重传一遍只会多出一行同样的图。
    备注上限还是 `MfgConstants.MAX_NOTE_CHARS`（2000），超了回中文错误；`note` 的 IN 加 `allow-html="any"`。
  - `attachmentBlock.ftl`（产品 / 开发项目 / 工单 / 出货 / 售后 / 元件资料六个 owner 共用）里「备注」那一格
    从纯文本换成**行内小表单**：`<input name="note" size="26">` + 「存备注」按钮（`data-att-note="seq"`），
    `back` 仍旧带 `#attachments`，所以改完停在附件这一块（UI 规则：改完停在原地）。
  - 验法（测试实例，Playwright）：给 `DEV-261029-02` 传一个 `logo-64.png` → 行里出现「存备注」→ 改成
    「改过的备注：正面（已确认）」→ 保存后仍在 `#attachments`、文件名与 seq 不变、无报错；
    产品页同样有一行可改（证明这块对六个 owner 都生效）；验完把两条探针附件删掉。
  - 回归：单测 **275**、`verify-m28b` **43 OK / 0 FAIL**（3 条 SKIP：清过测试数据后开发库没有 claim / delivery / 工单）、
    `verify-m13` **54/0**、`smoke-dev-pages` **28/28**、`check-prod-237` **27/27**；`verify-m11` 仍是那条老项。
    **`verify-m28b.ps1` 的日志是 `F:\build-ofbiz\mfg-m28.txt`**（不是 m28b.txt），而且它的条数会随数据变化
    （有 claim / delivery / 工单时才做那几项，否则写 SKIP）——别拿固定条数当判据，看 FAIL 数为 0。
- **Step 307：附件备注整段显示、要改再展开（用户报「看不到完整信息，不舒服」）**：Step 306 把备注做成了
  `<input size="26">`——**一行输入框，长一点就只看得到前面几个字**，而备注本来就是“记一句话”，看不全等于没记。
  - 表格那一格现在是**两段**：上面 `<div class="note-text" data-att-note-text="seq">` 按原文完整显示
    （`white-space: pre-line` 保留换行，`max-width: 26em` + `overflow-wrap: anywhere` 让它自己折行、
    不把整张表撑到窗口外；没写备注显示 `—`），下面 `<details class="att-note-edit">` 里的「改备注」
    展开才是 `textarea`（3 行 × 32 列）。**默认收起**：只读页面不该布满输入框。
  - **上限是 255 不是 2000**：`MfgAttachment.note` 仍是 `description`（VARCHAR(255)），而 Step 306 的服务
    拿 `MAX_NOTE_CHARS`（2000）去校验——**校验比列宽大，等于让 Derby 的 truncation 错误跑到页面上**。
    新增 `MfgConstants.MAX_ATTACHMENT_NOTE_CHARS = 255`，服务按它校验并回中文话术；要真放宽得先 ALTER 这一列
    （`type="url"`，照 Step 304/305 那套 `apply-*-2000.ps1`）。
  - **上限只有一个来源**：`toAttachmentMap` 多给一个 `noteLimit`，模板的字数提示与
    `data-att-note-counter` 都读它，不在模板里另写 255。
  - **超长当场拦下**：框下面「已输入 N / 255 字」实时更新、超了变红（`class="error"` + `title` 写超出几个）；
    提交时脚本先拦（`alert` + 光标回到框里）——服务端拒绝是 302 回本页，**刚打的字会没**，
    所以宁可在这里拦住。真被服务端拒了页面也会说（`err=note` → 「备注最长 255 个字，删掉一些再存」），
    不再只是写一行日志（`MfgAttachmentEvents.note` 现在把 error 翻成 `err=note` 带回去）。
  - `test` 上这条链路好验（`%TEMP%\jup\check-att-note-view.ps1`，16 项，全 ASCII）：
    给 `PROBE-ATT-NOTE-307` 传一个 0.2 KB 的 PDF → 页面有 `data-att-note-text` / `textarea[data-att-note]` /
    `data-att-note-counter="255"`、**旧的 `name="note" size="26"` 不见了**、`mfg.css?v=55`；
    300 字被拒（`Location` 里带 `err=note`）、247 字收下且页面读得到尾部；css 里有 `overflow-wrap` 与
    `pre-line`；最后删掉探针附件。浏览器里看过：两行备注整段折行显示，「改备注」展开后
    「已输入 204 / 255 字」。
  - 回归：单测 **276**（新增 `refusesANoteLongerThanTheColumnHolds`）、`verify-m28b` **0 FAIL**（3 条 SKIP，
    同上）、`verify-m13` **54/0**、`smoke-dev-pages` **28/28**、`check-prod-237` **27/27**；`mfg.css?v=55` 五处 `<link>` 一起改。三套实例已发版。
- **Step 308：蓝牙秤探测页（先看清协议，再决定要不要接进正式功能）**（用户「买了个蓝牙电子秤，想试试能不能通过浏览器的
  蓝牙读到读数」）：`/mfg/control/scaleProbe`（导航在「系统设置」后面，`canManageAccounts` 才看得到），
  **只读、不写库、不碰任何单据**。
  - **两个前提必须先说清**：① 浏览器只做 **BLE**（Web Bluetooth），经典蓝牙 SPP 的串口秤**完全没有接口**；
    ② 要 **Chrome / Edge** 且地址是 `http://localhost:端口`（自签证书的 https 不算安全上下文，`navigator.bluetooth` 直接没有）
    ——与标签机那页同一条规矩，页面上也写着这两句。
  - **为什么做通用探测而不是写死型号**：标准体重秤服务（`0x181D` / 特征 `0x2A9D`）只有少数几家在用，国产称重模块
    多半是厂商自定义服务（`fff0` / `ffe0` / Nordic 透传），帧格式只能从真机字节里认。所以这一页只做三件事：
    **连上 → 把 GATT 树列出来 → 把收到的通知按十六进制 + ASCII 打出来**。
  - 驱动 `webapp/mfg/js/bleprobe.js`（纯 ES5、无依赖，和 `niimbot.js` 一个路子）：`Probe.connect()` 用
    `requestDevice({acceptAllDevices: true, optionalServices: [...20 个常见 UUID]})`——**`optionalServices` 是硬约束**，
    没列进去的服务页面根本拿不到（浏览器报 `No Services`），所以页面把这个清单做成可编辑的 `textarea`，
    短写法 `0x181d` 会补成 128 位；`onTree` 交出服务/特征值/属性，`subscribe()` 订阅 notify/indicate，
    `receive()` 打日志 + 拼缓冲 + 认读数，`read()` 读一次（有些秤只支持读），`send()` 写一条命令
    （有的秤要先收「开机 / 换单位 / 连续传输」）。
  - **实测出来的读数只有两条路，别自己加第三条**：① `0x2A9D` 按规范解——flags 的 bit0 是单位
    （0 = 公制，分辨率 **0.005 kg**；1 = 英制，0.01 lb），bit1/2/3 表示后面还跟时间戳 / 用户号 / BMI 与身高
    （详情里会写出来）；② 其余一律当**文本帧**扫 `数字 + 单位`（`ST,GS,+  1.234kg`、`250g`、`3.5斤`），
    `g` / `斤` / `公斤` 都折成 kg。二进制自定义协议**不猜**——猜错比不猜更糟，看原始字节。
  - **文本要按 UTF-8 解**（`textOf`）：只用 `asciiOf` 的话中文字节被画成 `.`，`3.5斤` 永远认不出来
    （第一版就这么错的）。全是 ASCII 时走 `asciiOf`（不可打印画成 `.`，一眼看出是文本帧），有高位字节才试 `TextDecoder(fatal)`。
  - 页面：`webapp/mfg/scaleProbe.ftl` 三段（连上 / 它有什么 / 它推什么），`#bleLog` 是 `<pre>`，
    `.ble-log:empty::before` 显示「（还没有数据）」；断言用 `data-ble-scan` / `data-ble-state` / `data-ble-tree`
    / `data-ble-has-scale` / `data-ble-reading` / `data-ble-log`，不碰中文。能推送的**一律自动订阅**（踩一下就该出数），
    能写的特征值进 `#bleChar` 下拉。`mfg.css` 加了 `.ble-*` 与**通用的 `button.secondary`**（页面上只能有一个蓝按钮，
    原来只有 `table button` 与 `signin` 那一套有次要样式），版本 `mfg.css?v=56`（五处 `<link>` 一起改）。
  - 验法（没有真秤也能跑）：`%TEMP%\jup\js-check\bleprobe-test.js` **13 项**（短 UUID、hex/ASCII、
    公制 72.315 kg / 英制 155.32 lb、带时间戳的 flags、文本帧四种写法、`g`/`斤` 折 kg、
    认不出就不给数、`parseReading` 只对 `0x2A9D` 硬解、十六进制输入的四种写法与两种报错、
    默认清单全是合法 128 位 UUID 且含 `0x181D`）与 `bleprobe-driver-test.js` **9 项**
    （假设备走一遍 connect → 列服务 → 订阅 → 收到一帧 72.315 → 读一次 → 写一条 → 只读特征值被拒 → 断开）；
    页面这一半用 `%TEMP%\jup\check-scale-page.ps1`（**20 项**，dev 与 test 都跑，全 ASCII——
    PS 5.1 按 ANSI 读没 BOM 的 `.ps1`，中文断言要用码点拼出来，`[string]::Join` 对 `int[]` 会拼成十进制数字）。
    真机那一步只能由人点「搜索蓝牙设备」，所以页面把日志（`←` 秤推的 / `→` 我们发的）留给下一步定协议。
  - 回归：单测 **276**、`smoke-dev-pages` **28/28**、`verify-m12` **94/0**（导航与装饰器断言）、
    `check-prod-237` **26/27**——少的那 1 项是「jar 是刚编的」：这一轮**没改 Java**，生产 jar 的时间戳没变。
  - 导航项在「系统设置」后面（`canManageAccounts` 才看得到）；`mfg.css?v=56` 五处 `<link>` 一起改。
    三套实例的 `js/bleprobe.js`、`scaleProbe.ftl`、`css/mfg.css` 逐文件哈希一致。
  - **还没做的**：把读数接进正式功能（报工数量 / 来料数量）。等真机日志出来、哪几个字节是重量定了再做，
    别提前猜。
- **Step 309：秤是厂商二进制协议，于是页面加了一张「两字节窗口」解读表**（用户连上了秤、贴了截图问
  「我不知道怎么读取重量」）：真机是 `fff0` 服务 / `fff1` 特征值，**每 1 秒推一包 9~10 字节**，
  内容形如 `a7 00 1e 10 00 00 01 1a 87`（无人站立时 `00 00` 是 0 重）——**没有标准体重秤服务**，
  所以自动读数那一路永远出不来。与其猜布局，不如把每个窗口的几种算法都摆出来让人对着看。
  - `lib.byteWindows(bytes, previous)`（纯函数，单测钉住）：把相邻两个字节组成的窗口按
    **小端 / 大端**各算一次整数，再给 ×0.01、×0.1、×0.005 三个 kg 分辨率，并标出「与上一包比变了没有」；
    最多 24 行。**这就是“怎么看重量”的答案**：站上去以后哪一行的数变成 60~100，那两个字节就是重量，
    「小端×0.01」那一列通常就是公斤数。
  - 页面：`#bleBytes` 写最新一包的十六进制（带 `data-ble-bytes`，一个字节两位），
    `#bleWindows` 是解读表（行上 `data-ble-window="4-5"`），**变化次数**在页面里累加（`changedCount`），
    变了的行淡蓝底（`.ble-windows tr.changed`）——只印时间／状态的窗口不会涨，重量窗口会一直涨。
    `Probe.onPacket` 是新增的**收包钩子**（`receive()` 每包都调），读数解析之外的东西挂在它上面。
  - 顺手加的两个按钮：**复制日志**（`data-ble-copy`，`navigator.clipboard` 不可用时退化成全选 + Ctrl+C）与
    **清空日志**（`data-ble-clear`）。截图看不清十六进制，粘成文字最省事。
  - **没有真机也能验页面**：`window.mfgScaleFeed('a7 00 1e 10 64 1b 01 1a 87')` 直接喂一包给同一段显示逻辑
    （只动显示，不写库、不发蓝牙），Playwright 里用它断言表长什么样。**别拿它当“实现了协议”**——
    真正的解码要等真机在体重变化时的日志。
  - 单测 17 项（多 4 项：窗口两种端序、三种分辨率、变了的行、行数上限）；`check-scale-page.ps1` 25 项 25/0；
    `mfg.css?v=56` 不变（同一版里加的规则）。
  - **Step 310：单位改成克（用户说明「这不是体重秤，是最大 5kg、精度 0.1g 的桌面小秤」）**：
    体重秤那套 kg 列（×0.01 / ×0.1 / ×0.005）对它没意义——**5 kg ÷ 0.1 g = 50000，正好是两个字节
    （0..65535）装得下**，所以重量几乎肯定按 **0.1 g 为单位**放在某个两字节窗口里。
    - `byteWindows` 的列换成 `little` / `littleTenthGrams`（原值 ÷10 = 克）/ `big` / `bigTenthGrams`，
      去掉三个 kg 列（模板里也把表头换成「小端 / 按 0.1g（克） / 大端 / 大端按 0.1g（克）」）。
    - 新增 **「对照」输入框**（`#bleTarget`，`data-ble-target`）：把**秤上显示的克数**填进去，
      表里对得上的那一行变绿、打 ★（`tr.match` + `data-ble-match="Y"`，容差 0.05 g / 0.5 g）——
      「哪两个字节、什么单位」当场就有答案，不用再对着十六进制猜。
    - 计数与绘制拆开（`changedCount` 只在 `onPacket` 里累加，`drawWindows()` 只读它），
      否则输入对照值时重画会把变化次数重复累加。
    - 做法写进页面提示：**放一件已知重量的东西（砝码、一瓶水）上去，等稳定，把克数填进对照框**。
    - 单测改成克口径（`a desktop scale weight is shown in grams at both resolutions`：1234 → 123.4 g，
      50000 = 5 kg 也装得进两个字节）；`check-scale-page.ps1` **27 项 27/0**（多「对照框」「变绿的行」两项），
      dev 与 test 都跑过。
  - **Step 311：秤还能切盎司（产品图：小白秤/烘焙营养秤，蓝牙款，Max. 5000 g / d = 0.1 g，多单位转换）**：
    用户指出「除了克做单位，还有个盎司」。秤切到 oz 时显示值变，所以表格要同时给盎司口径，
    而且**要能判断协议是“一直推克”还是“跟着当前单位推”**。
    - `byteWindows` 每行多给 `littleHundredthOz` / `bigHundredthOz`（原值 ÷ 100 = 盎司）；
      表头换成「小端 / 按 0.1g（克） / 按 0.01oz（盎司） / 变化」，去掉大端两列（对这个用途是噪声）。
      5 kg = 176.37 oz → 按 0.01 oz 是 17637，同样装得进两个字节。
    - **对照框旁边加了单位下拉**（`#bleUnit`，`data-ble-unit`，克 / 盎司）。匹配规则：
      克 → `|little/10 − 值| ≤ 0.05` 或 `|little − 值| ≤ 0.5`；盎司 → `|little/100 − 值| ≤ 0.005`
      或**按克推送再换算**（`gramsToOunces(little/10)`，容差 0.02 oz）。两条都写，是因为两种实现都见过。
    - `lib.ounceGrams`（28.349523125）/ `gramsToOunces` / `ouncesToGrams` 放驱动里，页面与单测共用。
    - 页面提示写明**判据**：先切回克测一遍、再切盎司测同一件东西；两遍 ★ 都对得上 = 协议就是个整数
      （不随单位变）；只对盎司那遍 = 秤按当前单位推送。
    - **顺手加的护栏**：单位下拉是后加的，若模板缓存里没有它，`unitBox` 会是 null、`addEventListener`
      把整段脚本带崩（`mfgScaleFeed` 也就没了，看着像“页面没更新”）。现在 `if (unitBox) { … }`。
    - 单测 18 项（新增 `an ounce reading is shown too`：17637 → 176.37 oz、5000 g ↔ 176.37 oz 互算）；
      `check-scale-page.ps1` **28 项 28/0**（多「单位下拉」一项），dev 与 test 都跑过。
  - **Step 312：这秤是「大端 + 0.1 g」，于是把大端列恢复、并加一行结论**（用户发现「秤上读数 14.5，
    没有对应行」）：真机一包是 `c7 07 02 11 01 00 00 91 14 57`（10 字节），位置 **6-7 的 `00 91`
    按大端读 = 145，×0.1 g = 14.5 g** —— 与我 Step 311 删掉大端列是同一件事：**只试小端永远对不上**。
    - `byteWindows` 恢复 `big` / `bigTenthGrams` / `bigHundredthOz`；表头是
      「位置 / 原始 / 小端 / 大端 / 小端 0.1g（克）/ 大端 0.1g（克）/ 变化」。
    - **`lib.matchWindow(row, value, unit)`**（纯函数，单测钉住）三种读法都试：
      克 → 小端/大端 × (0.1 g / 1 g)；盎司 → 小端/大端 × 0.01 oz，以及「按克推送再换算」。
      容差 0.05 g / 0.02 oz。
    - **结论行** `#bleVerdict`（`data-ble-verdict="6-7 大端 按 0.1 g"`）：直接写
      「★ 重量在位置 6-7（00 91）：大端序、按 0.1 g → 14.5 g（原值 145）」，并把它同时写进「当前读数」。
    - 单测 **20 项**（新增 `the real frame is read as a big endian weight`——用真机那 10 个字节钉住
      `00 91` = 145 = 14.5 g，且 `matchWindow` 返回 `大端 / 按 0.1 g`；`a comparison finds nothing …`）；
      驱动 9 项；`check-scale-page.ps1` **30 项 30/0**（多「结论行」「两种字节序都是列」）。
      浏览器里喂那 10 个字节、填 14.5 → 行 6-7 变绿打 ★、结论行与「当前读数」都是 14.5 g，无 pageerror。
  - **还没定的事**：重量字段是 2 字节还是 3 字节（14.5 g 时高位是 0，`6-7` 与 `5-7` 都成立）、
    有没有「稳定」标志位、去皮后负值怎么写、切盎司时数值是否跟着变。**放一件 500 g 以上的东西再测一次**
    就能把前两个定下来（1000 g = 10000 = `27 10`，一眼看出起点）。
  - **Step 313：负值（去皮后 −14.5 g）对不上——负号不在重量字节里**（用户贴图：`c7 07 02 11 81 00 00 91 14 d7`，
    秤上 `-14.5`）：把两包并排看，**只有第 4 字节从 `01` 变成 `81`**（最高位置 1），重量那两个字节
    `00 91` 一个没变 —— 所以重量永远是**绝对值**，负号是状态字节的 bit7（和标签机那种「状态位」一个思路）。
    之前 `matchWindow` 只认正数（`value > 0`），于是负数一行都对不上。
    - `matchWindow` 改成**按绝对值比**（`Math.abs(value)`），0 / NaN 仍然不匹配。
    - 对照框去掉 `min="0"`（浏览器原本会把负数判成非法），提示写清「负数照填，重量按绝对值比」，
      结论行在对照为负时补一句「负号在状态字节的高位里——实测第 4 字节 `01` → `81`」。
    - 单测 21 项（新增 `a negative reading matches on its absolute value`，用真机那两包钉住：
      `00 91` 不变、`4-5` 的原始字节是 `81 00`、`matchWindow(-14.5)` 返回 `大端 / 按 0.1 g`）。
    - **顺带发现（还没用上，等正式解码时再确认）**：`c7 …` 这帧的**最后一字节 = 前面 9 个字节的异或**
      （`c7^07^02^11^01^00^00^91^14 = 57`，负值那包 `… ^81 … = d7`，两包都成立）；但空秤那种
      `a7 00 1e 10 …` 的帧对不上，所以只有当 `0xc7` 帧成立，**别当整族协议的结论**。
  - **Step 314：协议定案，写进解码（四组真机数据都对上）**：用户补了两张重物截图
    （`c7 07 02 11 01 00 45 f7 14 74` = 1791.1 g、`c7 07 02 11 81 00 31 c5 14 b2` = −1274.1 g），
    四组数据（±14.5、+1791.1、−1274.1）把每一段都对上了，于是新增 `lib.parseScaleFrame`：
    ```
    b0      0xc7          帧头
    b1..b3  07 02 11      固定（含义未定）
    b4      01 / 81       状态：最高位 = 负号
    b5..b7  00 45 f7      重量，3 字节大端，单位 0.1 g（17911 → 1791.1 g）
    b8      0x14          固定（含义未定）
    b9                    b0..b8 的异或校验
    ```
    - `parseReading` 先试它、再试标准体重秤、最后才文本兜底；`source` 写「桌面秤（0xc7 帧）」，
      `detail` 写「3 字节大端 × 0.1 g（原值 N）」+ 负号 + **校验对 / 校验不对**。
      校验不对时**仍然给读数但标出来**（丢掉就等于静默失效；现在也不往任何业务字段写）。
    - **2 字节还是 3 字节这件事不用再纠结**：量程 5000 g = 50000 < 65536，第 5 字节永远是 0，
      按 3 字节（b5..b7）解在量程内永远正确；`a7 …` 那种 9 字节空秤帧不认，交回文本兜底。
    - `window.mfgScaleFeed` 改成走**真实的收包路径**（`probe.receive`，含日志 + 认读数），
      以前只调 `onPacket`，所以喂数据时「当前读数」不动、看着像解码没生效（踩过一次）。
    - 单测 **24 项**（新增 `the four real frames decode on their own` 四组真机包 + 校验、
      `a frame with a broken checksum is still read but flagged`、`other frames are left to the fallbacks`）；
      驱动 9 项；`check-scale-page.ps1` **31 项 31/0**（多「驱动里有 parseScaleFrame」）。
      浏览器里连喂四包：读数依次 `14.5 g / -14.5 g / 1791.1 g / -1274.1 g`，来源行写明编码与「校验对」。
  - **下一步（还没做）**：把读数接进正式功能（报工数量 / 来料数量）。要用之前先跟用户确认接到哪个页面、
      以及「稳定才收数」的判据（目前 b4 的低 7 位一直是 `0x01`，没有观察到单独的变化位）。
  - **Step 315：稳定 1.5 秒才采用，并接到「入库称重」（到货单行的数量）**（用户确认「需要稳定 1~2 秒才采用」，
    用途是「称重在入库出库时使用，有些商品是按重量的」）：
    - **`lib.StableWatcher(windowMs, tolerance)`**（纯函数，单测钉住）：最近 1.5 秒内的读数波动 ≤ 0.2 g
      才算稳定，而且要求**这个窗口真的被覆盖到**（时间跨度 ≥ 窗口的 80%）——不然两包挤在 100 ms 里也会被当成“稳了”。
      `feed(grams, now)` 返回 `{value, spread, count, stable}`；`reset()` 换东西 / 重连时清空。
    - 新增 **`webapp/mfg/js/scale.js`**（页面用的一层薄封装）：`mfgScale.weigh({onLog, onValue, onStable})`
      连上秤（`fff0` / `fff1`）、把 0xc7 帧的读数喂给 StableWatcher，**稳定那一刻回调一次**，
      返回 `{stop()}`。`weigh` 认不出 `fff0/fff1` 的设备会明确报错，不会静默失败。
    - **到货单（`receipts.ftl`）明细行**的数量格多一个「称」按钮（`data-weigh="<行表单 id>"`）：
      点一下 → 连秤 → 读数稳定后把**克数**（0.1 g 分辨率，不自己加位）填进那一行的数量，
      **仍是草稿，点「保存」才写进单据**。状态写在同一块下面的 `#weighHint`（`data-weigh-hint`）。
      监听**挂在 document 上**（列表块会被 fetch 整块换掉，直接绑按钮会丢）。
    - **模板位置踩过一次**：第一版把 `<script src>` 和那段脚本放在页尾，而页尾整体在一个
      `<#if>`（只有详情页才渲染）里面——**列表页根本拿不到**，表现是按钮在、`window.mfgScale` 是 undefined。
      现在放在 `#weighHint` 后面（列表一渲染就带上）。
    - 单位口径**先按克**（`qty` 就是秤显示的克数）。若要按公斤记，改 `scale.js` 调用处一个换算即可。
    - 验法：单测 **25 项**（新增 `a reading is only used once it has been steady for a second and a half`：
      一包不算稳、1.4 g 跳变不算稳、连续 5 包在 0.2 g 内且跨 1.6 s 才算稳、跳一下立刻不稳、`reset` 从头算、
      100 ms 的两包不算稳、非数字不污染窗口）；`check-scale-page.ps1` **35 项 35/0**（多 4 项：到货单页有「称」按钮、
      两个驱动都引入了、有状态行）；`smoke-dev-pages` **28/28**。
      浏览器里点第一个「称」→ 状态行变成「正在打开系统的蓝牙设备列表…」、按钮置灰，无 pageerror。
  - **还没接的**：出库侧（工单发料 `issueSave` / 出库单 `outbound`）同样可以照这一段接；
    以及「按重量计量」这个属性目前没有记在料号上，所以按钮对每一行都显示——要不要按料号显示，等用户定。
  - **Step 316：秤切到盎司时整数换了个意思——第 9 个字节是单位（`0x14` 克 / `0x28` 盎司）**：
    用户把秤切到 oz 读了 −18.20，帧是 `c7 07 02 11 81 00 07 1c 28 61`，程序按 0.1 g 算成 **182 g**（错）。
    把五组实测帧并排看，**只有第 9 个字节（b8）从 `14` 变成 `28`**，而且它参与异或校验（`…^28 = 61`，
    校验对），所以那是真字段、不是坏字节。含义就是「秤当前用的显示单位」：
    **b5..b7 那个整数永远是“秤上显示的数字去掉小数点”**——克这一档是 0.1 g（145 → 14.5 g），
    盎司这一档是 0.01 oz（1820 → 18.20 oz = 515.96 g）。两档混着用会差近三倍。
    - `parseScaleFrame` 认 `0x14` / `0x28` 两档，**返回的 `value` 一律折成克**（`unit` 恒为 `'g'`），
      另外给 `shownValue` / `shownUnit`（秤自己显示的数字）；没见过的单位字节按克算但 detail 里写
      「单位字节 xx 没见过（按克算，可能不对）」。S 名也分了两种（`桌面秤（0xc7 帧 · 盎司）`），
      `scale.js` 的过滤仍靠 `0xc7`。
    - **稳定判据的分辨率跟着单位走**：克 0.1 g → 容差 0.2 g；盎司一档 0.01 oz ≈ 0.28 g → 容差 **0.6 g**
      （`watcher.tolerance`，探测页与 `scale.js` 都设）。不这么做，盎司档永远判不成“稳”。
    - **入账仍按克**：到货单的数量框填 `516.0`，提示写「已填入 516.0 g（秤上显示 -18.2 oz）」——
      单位换算写在提示里，免得以为填错。
    - 探测页「当前读数」两档都写：`-18.2 oz = -515.961 g`，来源行写「3 字节大端 ÷ 100 = 18.20 oz
      （原值 1820）= 516.0 g」。
    - 验法：单测 **26 项**（新增 `the scale reports its own unit in the ninth byte`：盎司帧 → `shownUnit=oz`、
      `shownValue=-18.2`、`value=-515.961`、`checksumOk`；克那档仍是 14.5；没见过的 `0x20` 会写「没见过」）；
      驱动 11 项；`check-scale-page.ps1` **37 项 37/0**（多「到货单页有“列出全部设备”的退路」「驱动里按名字找秤」）；
      `smoke-dev-pages` **28/28**。
      浏览器实测：探测页喂盎司帧 → `-18.2 oz = -515.961 g`、喂克帧 → `14.5 g`；
      到货单点「称」→ 数量填入 `516.0`、提示带「秤上显示 -18.2 oz」。三套实例已发版。
    - **还没验证的**：`0x28` 只有一组样本（同一件东西切回克再读一次就能确认 `b8` 回到 `0x14`）；
      磅（lb）那一档没测过，遇到未知字节时的行为按上面那条走。
  - **Step 317：`b8` 这组补全了，并且发现静态 js 被浏览器缓存**（用户又贴了两张）：
    秤在**克**档显示 516.7 → `c7 07 02 11 01 00 14 2f 14 fd`（b8 = `14`，原值 5167 × 0.1 g）；
    秤在**盎司**档显示 7.45 → `c7 07 02 11 01 00 02 e9 28 11`（b8 = `28`，原值 745 ÷ 100）。
    于是两档各有两个样本、校验都对得上，`0x14 / 0x28` 这个判据可以定案了。
    - **但那张盎司截图里「当前读数」还是 `74.5 g`**——页面跑的是**缓存里的旧 `bleprobe.js`**：
      `<script src="/mfg/js/bleprobe.js">` 没有版本号，OFBiz 又允许缓存静态文件，于是重启+重新部署之后
      浏览器仍在用旧的解码。**静态 js 一律带 `?v=N`**（现在是 `bleprobe.js?v=2` / `scale.js?v=2`，
      改文件就把 N 加一），两个模板（`scaleProbe.ftl` / `receipts.ftl`）都改。
      `check-scale-page.ps1` 里那条「驱动已加载」原来精确匹配 `src="/mfg/js/bleprobe.js"`，
      加版本号后会红——已改成匹配前缀 + 必须有 `?v=`。
    - 三帧解码（单测钉住）：`7.45 oz = 211.204 g`、`516.7 g`、`-18.2 oz = -515.961 g`，`checksumOk` 都是 true。
  - **Step 318：称重接到出库侧（工单「登记发料」），按钮接线收进 `js/scale.js`**（用户要「出库侧也加上」）：
    - 工单详情页的**登记发料**表单里，数量框有了 id（`#issueQty`），右边一个「称」按钮
      （`data-weigh-target="issueQty"`），下面一行提示 `#issueWeighHint`（`data-weigh-hint="1"`）+ 退路按钮
      `#issueWeighAll`。采用后提示写「点「发料」才写进工单」。
    - **接线不再写在模板里**：`js/scale.js` 多了 `weighButtons({hint, text, all, done})`，它把点击委托挂在
      document 上（列表块会被 fetch 换掉）、管状态行、管“名字没命中 → 列出全部设备”、采用后断开蓝牙。
      模板只要一行 `scale.weighButtons({ hint: '…', text: '…', all: '…', done: '点…才写进…' });`。
      **两个属性任选**：`data-weigh-target="<输入框 id>"`（输入框在同一张表单里，发料就这样）或
      `data-weigh="<表单 id>"`（输入框在表单外，靠 `form="…"` 绑过去，到货单行是这样）。
    - 顺手修的老问题：模板里原来那个 `session` 变量**从来没赋过值**，所以采用之后蓝牙链一直开着——现在
      `weigh()` 的 promise 一 resolve 就存进 `active`，`stop()` 会 `session.stop()`；已经采用/取消时才 resolve
      的，立刻断开。
    - `check-scale-page.ps1` **42 项**（测试实例；从 `/mfg/control/main` 抓第一个 `workOrderId` 再验那页，
      开发库清过数据所以那里只跑前面的 38 项并写一行 `info: no work order on this instance, skipped …`）。
    - 三套实例已发版；浏览器实测（测试实例）：发料数量填 `211.2`（喂的是 7.45 oz 帧）、提示
      「已填入 211.2 g（秤上显示 7.45 oz），点「发料」才写进工单」；到货单那行仍是 `516.7`（克帧）。
    - **出库单（/mfg/control/outbound）没有可编辑的数量**（领多少由「这一版需求 − 已出库」算出来），
      所以那一页没有可称的地方；库存「手工登一笔」（`stockMoves`）与出货单（`delivery`）也可以照这一行接，
      等用户说要不要。
  - **Step 319：出货单与库存「手工登一笔」也接上称重**（用户「好的，接上」）：
    - **出货单**（`delivery.ftl` 新建出货单）：数量框 `#deliveryQty` + 「称」按钮，提示 `#deliveryWeighHint`，
      采用后「点「创建出货单」才写进出货单」。
    - **库存 → 出入库流水的手工登一笔**（`stockMoves.ftl`，**只在筛了料号 / 批次时才出现那个框**）：
      数量框 `#moveQty` + 「称」按钮，提示 `#moveWeighHint`，采用后「点「登记」才写进流水」。
    - 两处都只是「一个 id + 一个按钮 + 一行提示 + 一行 `scale.weighButtons(...)`」，因为接线在
      `js/scale.js` 里只有一份（Step 318 抽出来的）。
    - `check-scale-page.ps1` 现在 **48 项**（测试实例）：多验出货单 3 项、手工登一笔 3 项；
      开发库没有工单所以工单那 4 项自动跳过（44 项）。
    - 浏览器实测（测试实例）：出货单数量填 `516.7`（克帧）、手工登一笔填 `211.2`（7.45 oz 帧），
      提示分别写「点「创建出货单」才写进出货单」/「点「登记」才写进流水」。
    - 顺手改了措辞：`蓝牙称` → `蓝牙秤`（当“设备”讲时用秤，`蓝牙称重` 这个动作词保留）。
  - **Step 320：个的不用称、克的才称（计量方式记在料号上）**（用户：「单位是个，也不影响称重吧？」→
    讨论后定「个的不用称，克的才秤」，称重数数与拍照数数**先不做**）：
    - **存在哪**：`MfgStockSetting.unitOfMeasure`（这张表本来就是按料号的档案，单位字段一直在，
      库存页的「安全库存 / 料号档案」表单早就能填）。值就是 **`克`** / **`个`**（`MfgConstants.UOM_GRAM` /
      `UOM_PIECE`，也认 `g` / `gram`）；**空值或别的字（盘 / 米…）一律按个算**，所以老数据不用补。
    - 判定只有一份：`MfgStockServices.weighsByWeight(String)`，单测钉住（`weighsOnlyThePartsMeasuredInGrams`）。
    - **页面**：元件资料页（`partDocs`）多一块「计量方式」（按个 / 按克 + 保存），表头那一列也写当前值；
      库存页的单位输入框提示改成「写「克」才有称重按钮」。
    - **到货单明细**：`mfgPurchaseReceiptList` 用**一次** `unitOfMeasureByComponent` 查询，给每行塞
      `weighs`，模板 `<#if (l.weighs)!false>` 才渲染「称」按钮（按钮上带 `data-part="<料号>"`）。
    - **手填料号的地方**（工单「登记发料」、库存「手工登一笔」）页面上判不出来，所以**点的时候问服务**：
      `js/scale.js` 的 `weighButtons` 先 `GET /mfg/control/partUom?componentCode=…`，`weighs` 为假就
      「X 是按「个」计量的，不用称（要按克称，去它的「资料」页把计量方式改成按克）」并且**不弹蓝牙**；
      料号来源两个属性：`data-part`（固定）/ `data-part-from="<输入框 id>"`（料号是手填的）。
      查不到（接口失败）时**不拦人**，照老办法称。
    - **出货单没有了「称」**：那里的数量是台数（按 SN 出货），不是重量——Step 319 接上去是错的，
      现在连同提示与脚本一起删掉。
    - 服务与事件：`mfgPartUom`（`servicedef/stock-services.xml`，读 / 写同一个服务，
      `unitOfMeasure` 传空串就是清回按个），JSON 出口 `/mfg/control/partUom`（`MfgStockEvents.partUom`），
      表单出口 `/mfg/control/partUomSave`（302 回 `partDocs`，带 `uomSaved=Y` 显示「已保存」）。
      新类 `MfgStockEvents`（第一个库存页事件类）。
    - **两个踩过的错**：① 在 `controller.xml` 里用了 `<#-- -->` 注释（那是 FreeMarker 的写法），
      整份描述符解析失败、`ControlServlet.init()` 抛异常 → 所有页面 500；XML 注释是 `<!-- -->`。
      ② 服务描述符里 `userLogin` 的 `type` 必须是 **`GenericValue`**（写 `raw` 会报
      `Cannot find and load the class of type: raw`）。
    - 验法：单测 **277**；`check-scale-page.ps1` **50 项**（测试实例；新增：出货单页没有 `data-weigh`、
      元件资料页有 `data-part-uom-field`、**设成克 → 到货单那行出现 `data-part="<料号>"`**、
      表单保存后回显 `data-uom-saved="1"`、清回按个后按钮消失；脚本用 `%E5%85%8B` 传中文，文件保持 ASCII）；
      `smoke-dev-pages` 28/28。浏览器实测（测试实例）：料号填按个的料点「称」→ 提示「是按「个」计量的，
      不用称」且 `requestDevice` **一次都没调**；在该料「资料」页改成按克并保存 → 到货单出现 1 个「称」、
      工单里点「称」能弹设备列表；改回按个后按钮消失。三套实例已发版。

## 标签机：D110 与「纸型 / 机器不符」的拦截（Step 321）

用户的第二台机器是 **精臣 D110**（与 D11 同代同规格：**203dpi / 打印头 96 点 / 12mm 胶带**，
出厂蓝牙名以 `D110-` 开头），所以它**不需要另一套协议**：`12x22 / 12x30 / 12x40` 这三档本来就是
96 点 + `v1` 流程，D110 直接走。

- **纸型的名字改成「D11 / D110 12×30mm」**（`outboundLabel.ftl` 的三个 12mm 选项），让人看得见 D110 能用。
  设备过滤 `NAMES = ['D1', 'D11', 'D110', 'B1', 'B2']` 早就把 D110 列进去了，不用改。
- **新增派生前置检查**：`niimbot.js` 的 `headDotsOfName(name)` 与 `paperProblem(name, widthPx)`——
  名字推出打印头点数（D11 / D110 / D1 → 96、B1 / B21 / B2 → 384、B1 Pro → 567、认不出来 → null），
  纸型的点数与它不一致时**在发位图之前就拦住**并说清「这台是 D110（96 点），纸型却按 384 点画」。
  这是 Step 285 的教训（按 300dpi 画给 203dpi 的 B1 → 一条空白），也是第二台机器最容易踩的错：
  默认纸型是 B1 的 40×30，插上 D110 直接点打印会白跑一张纸。
  **认不出名字时不拦人**（老机器/改过名的机器照旧打）。
- 纯函数，单测钉住：`D11-B3180030` / `D110-B3180030` → 96、`B1-IA22170502` → 384、`B1 Pro-xxxx` → 567
  （不会被 B1 抢走）、`Fake Scale` / 空 → null；`D110 + 96` 不提示、`D110 + 384` 与 `B1 + 96` 都拦住。
- `check-outbound-pack.ps1` **56 项**（多 3 项：驱动里有 `headDotsOfName` / `paperProblem`、
  标签页仍有 12x30 / 40x30 / 50x30 三档）。
- **页面测试的等待要给足**（`%TEMP%\jup\js-check\d11-page-test.js` 里第一段 7 秒不够）：240 行的标签在
  假打印机上要跑 7 秒以上（真机约 3 秒，假设备每条写都要走一遍 Promise 队列），已把第一段改 20 秒、
  第二段 15 秒。**机器忙的时候这套测试会假红**，别以为是代码坏了。
  另外它现在会给假设备**按纸型改名**（B1 那段 `device.name = 'B1-IA22170502'`），否则新加的拦截会把
  按 384 点画的位图挡下来——这正是它该做的事。
- 回归：驱动单测 **63**（原 53 + 10 项 D110 / 拦截）、页面测试 **30**、`check-outbound-pack.ps1` **56/0**、
  单测 **277**。三套实例已发版。
- **还没做的**：真机日志。D110 与 D11 同规格是按社区文档与实际型号规格对齐的结论，**没有实测过 D110 本体**；
  第一次连上先点「诊断（只问不打印）」把日志发我，对一遍 `0x40[08]` 的型号字节（D11 是 `48 02` = 0x0200）。

### Step 322：D110 真机日志（2026-11-16）——它要 `b1` 那一套，而且第一行得有墨

用户连上 `D110_M-H909011339`、打测试条：**所有命令都应答、进度报 1/1、空跑两张纸、纸上一片空白**。日志里三条关键读数：

| 探针 | 应答 | 含义 |
| --- | --- | --- |
| `0x40[08]` 型号 | `48 09 10` | 型号 **0x0910**（D11 是 `02`、B1 是 `10 00`） |
| `0xDC[03]` | `de 04 01 04 1e 00 60 …` | 第 4~5 字节 `00 60` = **96 点** → 96 点的几何是对的 |
| `0x13` | `14 0100` | **两个字节**，与 B1 一样（D11 只有一个）→ 这一代读的是**长格式** |

所以「96 点」不等于「老流程」：**D110 的打印头与 D11 一样，固件却是 B1 那一代**。

- 新增 **`flowOfName(name)`**：`D110` → `b1`、`D11` / `D1` → `v1`、`B1` / `B21` / `B2` → `b1`、
  `B1 Pro` → `v4`，认不出来返回 null（仍由纸型决定）。**前缀有包含关系，长的先判**（D110 在 D11/D1 前、
  B1 Pro 在 B1 前）。
- **页面顺序改了**：`wire()` 现在是「先连 → 按机器名定流程与点火 → 再画位图」。
  原来先画位图后连接，画的时候还不知道连的是哪台机器。
- **b1 / v4 这两代一律补上「顶上留 8 行白 + 第 0 行一条点火线」**（原来按 `paper.head > 96` 判，
  D110 是 96 点所以两项都是 0）。二维码自带静区，**第 0 行本来是全白的**，而这一代固件会把
  第一行没墨的整页当空页丢掉（B1 就是这么查出来的）——这很可能就是「全白」的另一半原因。
- 日志多一行 `蓝牙打印：D110_xxx，流程 b1，96 点宽 × 176 行`，**下次排查先看这行**。
- 回归：驱动单测 **68**（多 5 项 `flowOfName`）。页面测试与真机复测待用户回来再补。

### Step 323：D110 印出来了（2026-11-16）

同一台 `D110_M-H909011339`，按 Step 322 的改法点「打印测试条」——**印出来了**，二维码与文字都在。

- **定案**：D110 = **96 点打印头 + `b1` 那一套命令**。判据是 `0x13` 的两字节应答（`14 0100`），
  与 B1 同代；点数则来自 `0xDC[03]` 的 `00 60`。**「96 点」和「老流程」不是一回事**，别再按打印头宽度
  推流程（D11 96 点走 v1，D110 96 点走 b1）。
- **两处改动是一起上的**（流程按机器定 + b1/v4 补「顶上留白 + 点火线」），所以没有单独验证点火线在
  D110 上是否必需。**别为了“简化”把点火线删掉再去试**：B1 早就验证过「第 0 行没墨整页作废」，
  二维码自带静区、第 0 行本来就是白的，这一代固件很可能正是因为这个才全白。
- 成功那次的日志特征（下次出问题就拿这几行比）：`流程 b1，96 点宽 × 176 行`；
  应答 `33 01` / `31 01` / `02 01` / `04 01` / `14 0100`（6 字节尺寸）/ 若干 `d3 …` / `e4 01` / `f4 01`；
  **不发 `0x20` 与 `0x15`**（份数在尺寸里）。
- 两台机器现在共存：D11（`v1`）与 D110（`b1`）都按**蓝牙名**自动分流，纸型都选 12mm 那三档。
- 回归：驱动单测 **68**、页面测试 **30/30**（D11 的 240 行、B1 的 240×384 都仍然对）。

### Step 324：标签机也能打印“自己写的文字”（2026-11-16）

用户要「除了出库单打印二维码，还可以编辑文字，使用标签打印机打印成标签」。位置在出库单标签页
（`/mfg/control/outboundLabel`）的蓝牙控件里，二维码按钮下面多一块「文字标签」：
`textarea#d11FreeText`（`data-d11-free-text`）+「打印这段文字」按钮（`#d11PrintText`，`data-d11-print-text`）。

- **走的是同一条路**：`wire()` 里连蓝牙 → 按机器名认打印头点数与流程 → 补白 / 点火线 → 发位图。
  新按钮只是换了一个 `build(job)`，所以纸型、份数、浓度、D11 / D110 / B1 的差异全部与二维码标签共用一份；
  它**不取二维码**（页面测试断言这一次没有请求 `outboundQr`）。
- **`textBits(text, widthPx, heightPx, scale, innerPx)`**：白底、左对齐、整体上下居中；原文一行一句，
  超出纸宽用 `wrapLines` 折行；字号从 `22×scale` 往小试到 `max(7, round(9×scale))`，
  第一个「行数 × 1.3 行高 ≤ 纸高」的字号就用它；最小字号也放不下时按最小字号画、超出去的行不画
  （宁可少几行，也别印成一团）。
- **框里先填一个小样**（单号 / 项目名 / 行数件数），由脚本从 `#d11Text`、`#d11Project` 的文本读出来写进
  `#d11FreeText`——**不在模板里拼字符串**：那两个值已经转过一次义，再拼再 `?html` 会变成 `&amp;amp;`，
  拼了不转义又会被型号名里的 `&` 搞坏。
- 样式 `.d11-freetext`（框与按钮同一行，`vertical-align: top`）；它在 `.tools` 里，打印时跟着一起隐藏。
- 页面测试（`js-check\d11-page-test.js`）多一组：把 `paintTextInk` 打开（假 canvas 的 `fillText` 才真的画墨，
  否则老断言「下面几行是白的」会失效），点「打印这段文字」→ 12×30 发了 240 行、有黑点的行多于 5 行、
  **没有取二维码**、画布上写的正是框里那几行。
- 回归：驱动单测 **68**、页面测试 **35/35**（多 5 项文字标签）、`check-outbound-pack.ps1` **58/58**
  （多 2 项：页面有 `data-d11-free-text` / `data-d11-print-text`、驱动里有 `textBits`）、
  `smoke-dev-pages.ps1` **28/28**、`check-prod-237.ps1` **26/27**（这一轮只改模板，`gradle jar` 是 UP-TO-DATE，
  jar 时间戳没变，与 Step 299/301 同一原因）。三套实例已发版。
- **还没做的**：文字标签只挂在出库单标签页上。要脱离单据单独打一张（给货架、盒子、样品写个字），
  得另开一个入口（比如标签页允许不带 `outboundId`），等用户说要不要。

### Step 325：文字标签“框里一行 = 纸上一行”（2026-11-16）

用户贴两张图：框里是两行（`OUT-261103-01` / `NFC Pixel中文测试`），纸上却印成五行
（`OUT-26` / `1103-01` / `NFC` / `Pixel中` / `文测试`）——折行让打印结果和框里看到的不是一回事。

- **根因**：`textBits` 原来是「先按 22px 折行、再看总高放不放得下」。折完 5 行才 145 点，而 30mm 纸有 240 点，
  于是「放得下」就采用了 22px——等于**默认允许折行**。
- 现在分两轮选字号：① 第一轮只试**不折行**（每行原文都能单行放下、且行数 × 1.3 行高 ≤ 纸高）；② 一行实在太长、
  最小字号仍放不下时才退一步允许折行，仍从大往小试；③ 还放不下就按最小字号折行画、超出的行不画。
- **物理上限要记住**：12mm 胶带 96 点宽、左右各 3 点边距 → 可用 90 点。汉字一个字占一个字号宽，
  ASCII 约 0.55 个字号宽，所以 **一行大概 13 个字符或 7 个汉字**（`OUT-261103-01` 这种要降到 10~12px）。
  想字更大只能换宽纸（40×30 / 50×30）或把内容写短——**别再靠折行去凑大字号**。
- 页面测试加一条：点「打印这段文字」后画布上必须是**三行、逐行与框里一致**
  （`drawn.length === 3` 且每行原文相等），一旦折行就红。
- 回归：页面测试 **36/36**、`check-outbound-pack.ps1` **58/58**（测试实例）、`smoke-dev-pages.ps1` **28/28**。
  只改模板，用 `jup\push-label-text.bat` 把这份 `.ftl` 拷进三套部署副本并重启（`gradle jar` 是 UP-TO-DATE，没重编）。


## 测试与巡检

**要点死按钮的地方用测试实例（http 8095）**：`deploy-test.bat` 部署一份把 `https` 关掉的副本，
浏览器（含编辑器的内置浏览器 / Playwright）用 `admin` / `ofbiz` 登录后可以直接点、可以截图，
不碰自签证书。`verify-m*.ps1` 仍旧打开发实例的 8443。

**集成测试打哪套实例**：`mfg-it.bat` **默认打测试实例 8095**（`-Dofbiz.url=http://localhost:8095`），
要打别处先 `set OFBIZ_IT_URL=https://localhost:8443`。原因见下面「测试数据把开发库灌满了」那一条：
它写的是 `ITMFG` / `COSTM` 这些**固定名字**的型号与单据，跑在开发实例上等于往开发库里倒垃圾。

| 脚本 | 覆盖 | 断言数 |
| --- | --- | --- |
| `MfgFormatRulesTest` | CSV / BOM 解析、编号格式、翻页算术、到货单汇总、订单行文本（27 个用例） | 27 |
| `MfgOrderReadRulesTest` | 识图规则：答案解析、切段、重叠合并、取整与金额、按钮与块数（69） | 69 |
| `MfgClaimRulesTest` | 保修与淘宝窗口、买家键与风险、百分比、账龄、售后成本、坐标轴标签（20） | 20 |
| `MfgProductRulesTest` | BOM 版本编号、开发三线与阶段阶梯、ECO、附件类型、BOM 格式、型号甘特图与按阶段分组（21） | 21 |
| `MfgAuditRulesTest` | 登录跳回、审计动作中文名、单据请求名、行号与保留期（6） | 6 |
| `MfgDomainRulesTest` | 来料检验、单台成本、软件报价、趋势、库存流水与原因、销售单算术、库位、外协费、账号名与导入失败话术（37） | 37 |
| `MfgDevBomRulesTest` | Fritzing `bom.html` 解析（两表合并、表头认列、位号合并、数量取 Amount）、HTML 实体与标签清理、料号取法（MPN / MN / 元件号 / 单词型号 / 型号+参数拼 / 哈希兑底）、版本间的 新增/变化/不变/停用、同料行合并、版本号从文件名取（9） | 9 |
| `MfgServiceIT` | 全链路服务调用（含 BOM 版本、Fritzing BOM 导入、三条开发线、ECO、附件、来料检验、成本、告警、软件报价与台账、成本细化与外协费明细、步骤问题清单、良率/工时趋势、库存流水与盘点、工单预留/发料释放、完工入库与出货扣减、销售订单两级预留与核销、库位与移库、用户账号） | 398 |
| `verify-m11.ps1` | 列表页搜索/过滤/翻页/编码 | 55 |
| `verify-m12.ps1` | 装饰器布局（1 个 html、1 条导航、1 个高亮、样式表、无内联 style、无 FTL 报错） | 102 |
| `verify-m13.ps1` | 项目开发 + 阶段评审（在产品页）+ BOM 版本 + 三条路线图 | 54 |
| `verify-m28b.ps1` | 通用附件（上传/列表/原图/缩略图/错误码/删除/PDF，覆盖产品/开发项目/工单/售后单/出货单） | 59 |
| `verify-m29b.ps1` | 网站图标与导航标志（favicon、brand 图、四个尺寸、全站渲染，两个 webapp 各登一次） | 43 |
| `verify-m31.ps1` | 来料检验：四个状态、建批次 → 判不合格 → 发料被拒 → 让步接收 → 放行 | 21 |
| `verify-m32.ps1` | 成本核算：产品页成本块（材料/工时/合计/目标成本/毛利）、标准工时来源标记、批量重算、BOM 单价与金额列、无单价告警、工单成本块（标准 vs 实际，发料后实际材料跟批次单价走） | 39 |
| `verify-m33.ps1` | 看板告警与 CSV 导出（告警区、三个导出链接、`text/csv` + 下载头、表头列数、行内容） | 30 |
| `verify-m34.ps1` | 软件项目：估算试算、保存与编号、台账计划 vs 实际、实测耗时率、超期进告警 | 30 |
| `verify-m35.ps1` | 报表与成本细化：报表页（卡片/趋势表/日周月切换/未知口径回落/喂进学习曲线的链接）、三份 CSV（良率/工时/采购运费，BOM + 列数 + 合计行）、采购运费块（卡片/表/合计行/周标签）、产品页按工序分摊、工单页工序成本与外协费、开发页问题清单登记→关闭→重开 | 57 |
| `verify-m36.ps1` | 库存：结存页与卡片、流水页与余额、报废入账与超量被拒、盘点单号与差异、安全库存低于阈值标红与建议采购、告警 CSV、工单预留按钮与两次 POST、成品链路（完工入库 → 成品批次 → 出货扣减 → 重复发货被拒，出货单号从成品流水里读，别按「当天最大号」猜）、**变动原因（8 项 OFBiz 原因、按原因筛、方向冲突被拒、只给原因时类型自动跟随、盘点差异也能带原因）** | 84 |
| `verify-m37.ps1` | 销售订单：列表与新建表单、详情（行明细/三个按钮/出货表单）、先锁在库、排产生工单、关单转 CLOSED | 26 |
| `verify-m38.ps1` | 库位与移库：库位页与两个表单、建库位、到货指定库位、按库位看结存、移库两边余额、流水同单号、超量被拒 | 24 |
| `verify-m39.ps1` | 外协费按单分摊：工单页三个表单、加一条按台明细、金额与对账单号、删除后消失、非法计价方式被拒 | 16 |
| `verify-m40.ps1` | 用户账号页：渲染与高亮、建账号（行上的 `data-account` / `data-enabled` / `data-default-password` / `data-groups`）、非法名校验、大小写重名不新增行、重置密码、停用/启用、不能停用自己 | 24 |
| `verify-m41.ps1` | 角色权限：用 `MFG_WAREHOUSE` 账号登进来看菜单/成本/BOM 单价是否隐藏、BOM 导入与销售订单写入被拒、账号页只读；管理员仍看到全部 | 22 |
| `verify-m42.ps1` | Fritzing BOM 导入：格式下拉、粘贴导出后 9 种料合并、`Amount` 给用量、`Label` 给位号、无物料号用名称、本系统格式仍可强制导入、料号超长被拒 | 18 |
| `verify-m43.ps1` | 改密码与退出：新建账号登录、导航有 logout、错当前密码/新旧相同/两次不一致/太短都被拒、改成功落到登录页且会话关闭、旧密码失效新密码可用、logout 结束会话 | 15 |
| `verify-m44.ps1` | BOM 导入选文件（Step 54）：表单是 multipart、有 `file` 字段、上传 Fritzing 文件后合并 9 种料、**文件优先于文本框**、GBK 文件能解码、料号超长被拒、空提交有提示、20 位型号编码也能导入（日志 `mfg-m43b.txt`） | 31 |
| `verify-m45.ps1` | BOM 行就地编辑（Step 56/57）：标题带版本号、每行有自己的表单（`form="bomLine<n>"` 的 qty/designators/isKeyPart/unitPrice）、保存后数量与金额重算、手加一行、删除一行、用量 0 被拒、`#bomBlock` 与 JSON 出口（保存/拒绝/删除三种回答）（日志 `mfg-m45.txt`） | 34 |
| `verify-m46.ps1` | 采购到货单（Step 58）：汇总表与 `data-allocation`、建单与运费、批次下拉、挂批次后的行与金额、合计含运费、同一批次不能挂两张单、负运费被拒、行可以移出、**整单优惠（红包 / 满减）四项断言**、列表翻页、行内展开与就地改行、删行、料号重命名（日志 `mfg-m46.txt`） | 63 |
| `verify-m47.ps1` | 照淘宝订单一步入库（Step 60/65/110）：订单表单、两行明细 → 建单+入库、订单号已存、货款 4.41、便宜料单价 0.0291、重复提交不重复入库、补运费累加、不满四列/数量 0 被拒、**长料号被缩短且全称留在名称里**、识图按钮与 `/mfg/control/orderImage` 降级回答、**淘宝导出的 xlsx 导入块（`#excelForm` / multipart / `#excelNoteTable` / 空提交回 JSON）**（日志 `mfg-m47.txt`；识图那几项要求实例上没配识图，跑完 m48 会清掉） | 42 |
| `verify-m48.ps1` | 系统设置页（Step 61）：识图配置块与状态、密钥不回显、接口必须 http(s)、空密钥保留旧的、保存后状态变 DATABASE、`clear=Y` 恢复未配置、没配/配了两种 scan 回答（日志 `mfg-m48.txt`） | 26 |
| `verify-m52-devbom.ps1` | 研发 BOM（Step 175，测试实例）：导入真工程的 `pixel-flash-v94_bom.html` → 11 个元件与料号、有库存的不进缺货清单、没库存的进；第二版（CSV）1 个数量变化 / 9 不变 / 1 停用 + `VAR_SAMPLE` 离开货架；缺货清单 CSV；改料号重锁；释放锁料后又变缺（日志 `mfg-m52-test.txt`） | 33 |
| `verify-m58-inplace.ps1` | 改完停在原地（Step 181 的 `backTo` 规则）：`jump.js` 有 `jumpBackTo` 且只认 id、`mfg.css` 有 `scroll-margin-top`、打开页面不会自己跳；登记 / 撤掉退款单、清理操作记录都带 `backTo=<块>` 回到那一块；盘点带 `backTo=countList`；附件 `back` 带 `#attachments` 且块有 id；外协费行带 `backTo=outsourceTable`；买家名单行带 `backTo=buyerTable` | 18 |
| `verify-m57-arrival.ps1` | 到货日 = 下单日 + 3 天（Step 180）：2018-12-01 的单入库后单据与批次都是 `2018-12-04`（不是今天）、今天下的单就是今天、没读到下单日退回今天、**再导一次带上日期能把原先记成今天的旧单改回当年**、人填的到货日优先、核对表有 `data-scan-arrival` 且页面 `arrivalOf()` 与服务端同算法、导入带 `o<i>.date` | 15 |
| `verify-m56-shots.ps1` | 订单商品图（Step 179）：核对表有「图」列并带上 `o<i>.shot`、明细行 `data-line-shot` 与 `img.shot`、图走 `MFG_ATT_ORDER_SCAN` 的附件地址（**自己上传一张 8×8 PNG 并断言 `image/*` 能取回**）、同一单重导换上一张图、没带图导入时一行都不显示、**指针在但图不在了的行不显示**、`shots.js` 已加载、**一张单两件商品时两行各拿各的图（单条与批量两个入口）**、展开行里每行有 `data-scan-line-shot`、**十张图在核对表里换行排（`div.shots`）**、**拆包出来的子批次继承父批次的图（`data-split-child` + `data-lot-shot`，台账与料号页各一条）**、**同一个 `scanShotId` 还要出现在库存结存 / 出入库流水 / 产品 BOM / 研发 BOM / 齐套预警 / 工单齐套表 / 盘点页（`data-part-shot`）** | 69 |

## 设计决策

- **一件里有好几块（PCB 打样）：到货后按点数修正（`mfgLotRecount`）**：店铺页写 `¥21.00 x1`，实际发 3~5 块，
  几块要拆包才知道。按 1 件入库 → 库存 1 块、单价 21/块，研发 BOM 那一行也锁不上、成本算成 5 倍。
  所以物料批次页每行有「点数修正」：填点数后的数量即可。
  **它做三件事**：① 追加一条 `MFG_MOVE_ADJUST` 流水（差额），**不改到货那笔**（那笔是“当初写了什么”）；
  ② 把 `receivedQty` 改成实际数量、`unitPrice` = `receivedAmount ÷ 数量`（21 元 5 块 = 4.20）；
  ③ 到货单行一起改（`restateReceiptLine`：qty / unitPrice / goodsAmount，**作废单不改**）。
  **别用「补入库/盘点」去救数量**：那两条只改在库、不动 `receivedAmount ÷ receivedQty`，单价还是 21/块，
  材料成本会错（README 里写清了）。成品批次（`FG-…`）不能这么改。
  坑：`<redirect-parameter>` 只吃 String，所以 OUT 用 `recountQty` / `recounted` 这种字符串，
  页面用 `${parameters.recounted}` 显示；巡检 `verify-m55-recount.ps1`（54 项，断言流水里的 `4.2000` / `+4` / `21.0000`，
  以及四个行内动作改完回到的地址是 `search=<批次号>`，见下面 ⑲）。
  **名称 / 备注 / 供应商 / 批号用 `mfgLotEdit`**（批次台账行内改，`context.containsKey` 只写传了的字段）；
  **一包里是很多种料（电阻包 130 种 × 20 只）用 `mfgLotSplit`**：台账每行批次号后面有个「拆」，点了把
  批次号带进上面的「拆包」框；框里一行一个 `料号,名称,数量`（名称可空、可只写 `料号,数量`，Tab 也行），
  一次事务里**每个料号建一个批次**（单价/供应商/供应商批号/到货日/检验状态都沿用原批次，子批次金额 =
  数量 × 单价）、原批次记一条 `MFG_MOVE_ADJUST −合计`（流水号 `SPLIT-<原批次>`）、子批次各记到货流水，
  原批次的 `receivedQty` / `receivedAmount` 一起减掉拆走的部分（否则之后点数修正会把单价重算错）。
  **合计不能超过可用量**，但**账面只有 1 件的整包例外**：`restatesTheParcel`（`total > 在库 && 在库 ≤ 1 && 没预留`）
  为真时，先 `restateLot` 把它按清单件数修正（调整流水 + 数量/单价/到货单行，跟点数修正同一套），再拆——
  淘宝整包写 `x1`，不这么做这个包永远拆不开（用户报过）；其它情况仍拒绝并提示“先用点数修正”。
  **只拆一部分时**页面上的 `packQty`（这一包实际多少件）优先：填了就按它修正（`packQty > 在库` 就重述），
  拆完剩余留在原批次；不填 = 清单就是全部（原批次归 0）。`packQty < 清单合计` 直接报错。
  **原始文件也存一份（Step 178）**：选文件导入时，事件把字节 base64 后放进 `sourceBase64`，服务解码后写
  `MfgDevBom.sourceData`（blob）+ `sourceSize` + `sourceContentType`；`/mfg/control/devBomSource`
  （`MfgDevBomEvents.source`）把它取回来（blob 可能以 `ByteBuffer` 返回，要 `blobBytesOf` 兼容两种）。
  **默认是“浏览”不是“下载”**：`Content-Disposition: inline`，CSV 用 `text/plain` 发（用 `text/csv` 浏览器只会下载），
  HTML 带 `Content-Security-Policy: sandbox`（别人写的文件内联渲染，不能让它在本站源里跑脚本）；`&download=Y` 才 `attachment`。
  页面上是「浏览」（`target="_blank"`）+「存」两个链接。
  **两个坑**：① 读导入记录的地方（`lastImport` / 历史列表）必须 `.select(HEAD_FIELDS)` **把 blob 排除**，
  否则每打开一页都会把几百 KB 的文件拉进内存；② 这种“部分字段”的 `GenericValue` **不能直接 `store()`**——
  没读出来的字段会写成 NULL，把文件冲掉；改计数用 `storeByCondition`（只写计数器），见 `updateHeadCounts`。
  **父子关系不是备注**：子批次 `MfgMaterialLot.splitFromLotId` 指向原批次（台账里显示「拆自 …」并可点回去），
  流水里另有 `referenceNo = SPLIT-<原批次>`；两道都有，不要只靠 note。
  被预留的不能拆；子批次料号不能等于原批次；同一次里料号重复的**自动去重**（见下）；成品批次不能拆。
  解析是纯函数 `splitRowsOf`（`料号,名称,数量` / `料号,数量` / 名称里带逗号 / `#` 注释 / 空行），单测钉住；
  **全角逗号 `，`、顿号先归一成半角**再切（中文键盘打的就是全角，用户报过“读不出数量”）；
  表头行（`料号` / `part number` 之类）跳过；**重复料号自动去重**（`withoutRepeatedRows`，留第一行，
  把“第 N 行和第 M 行重复”回给页面 `splitDropped` / `splitDroppedNote`），别退化成“整张清单被拒”。
  页面表单的字段叫 `lines`、批次的 IN 叫 `lotId`——**别再叫 `componentCode`**（见下面 redirect-parameter 那条）。
  **料号不能用它改**——那是各表之间的键，走 `mfgPartCodeRename`（一次改全）。也**别拿 `lotSave` 改老批次**：
  它只给新批次写 `receivedQty`，且没传 `unitPrice`/`amount` 时会把单价写成 null。
  **料号有两条路，别混**：`mfgLotCodeChange`（台账「元件料号」格，**只改这一个批次** + 它的发料 + 它的到货单行）；
  `mfgPartCodeRename`（上方那个框，**按料号改所有行**，还带 BOM / 售后换件 / 安全库存）。用户就是被后者坑过：
  想改一行，结果“已把 46 行料号改成 …”，两块不同的板子混成一个料号。所以页面上前者在行里、后者加了提醒文字。
  **Step 205 起**：行内那条在**旧料号已经没有别的批次**时，会把“只写着这个料号”的地方（产品 BOM / 研发 BOM /
  售后换件 / 安全库存）一起改过去；还有别的批次就只提醒不改（见下面 Step 205 那条）。
  **行内四个动作（料号 / 名称 / 点数修正 / 来料检验）要回到当前那一页**：`materials.ftl` 的 `<@keepView/>` 宏
  在每张行表单里放 `backSearch` / `backPage` / `backPageSize` / `backComponentCode`，服务用 `keepView(...)` 原样回写，
  controller 的 `<redirect-parameter>` 带上 `search` / `page` / `pageSize` / `componentCode`。少一个就会被甩到台账第一页。
  **只还原页面提交过的状态，不许自己发明筛选**：`postedAView(context)` 为真（有任何一个 `back*`）时就不再往
  OUT 里塞 `search` / `componentCode`，否则“搜索里写 NFC、改了某行”会连带把**元件料号**筛选填成刚改出来的代码，
  两个条件一与就是 0 条（这是用户报过的 bug）。只有页面什么都没提交（老链接、脚本直调服务）才退回
  “收窄到这个料号”，好让刚改的那一行还在页面上。`mfgLotCodeChange` 另有一条：读者本来就是按**这个料号**筛选/
  搜索时，那两个值都要跟着改成新料号（还原旧的就一定是空页）；新料号在 OUT **`newCode`** 里。
  **表单字段不能和 redirect-parameter 同名**：`RequestHandler.makeQueryString` 是
  `value = request.getAttribute(name)`，**取不到就退到 `request.getParameter(name)`**（框架里就这么写的）。
  所以行里的输入框原来叫 `componentCode` 时，就算服务没往 OUT 写这个键，重定向也照样把**你刚输入的料号**
  当成「元件料号」筛选带回去 → 与搜索词相与成 0 条。现在那个 IN 叫 **`partCode`**（`mfgLotCodeChange`），
  OUT 仍是 `newCode`；以后给行内表单起名时，先看这张 `success` 的 `<redirect-parameter>` 清单里有没有同名。

- **研发 BOM：Fritzing 的 `bom.html` 直接进开发项目（Step 175）**：一块板从面包板开始，所以「研发 BOM」挂在
  **开发项目**（`/mfg/control/dev?projectCode=…` 的 `#devbom` 一段）而不是型号上。一次导入 = 一条
  `MfgDevBom`（`projectCode` + `importSeq`）+ 每版每个元件一条 `MfgDevBomItem`（带 `changeId`
  NEW/SAME/CHANGED/DROPPED）。三件事：
  ① **锁库存**：写 `MfgInventoryDetail` 的 `MFG_MOVE_RESERVE`（`devProjectCode` = 项目），可用量与工单预留同一套；
  ② **缺货外购清单**：`缺口 = 需求 − 已锁`，实时按库存算，买回来入库就自动消失，可导 CSV；
  ③ **版本差异**：新元件 → 新增并锁料；数量变大 → 补锁；数量变小 → 不退回；不再出现 → **释放该料全部锁料 +
     记一笔 `MFG_MOVE_SCRAP` + `VAR_SAMPLE`（研发消耗）**，于是可用量不变、在库减少——这就是用户要的
     “不退回库里，作为研发消耗品处理”。
  料号取法是 `MfgCsv` 里的分层次（MPN → MN → `元件号` → 单词型号 → 型号+参数拼 → `P-<哈希>`），
  **同一颗料每次导入必须得到同一个料号**，否则每晚一个新料号、库存永远对不上；页面每行可改料号/数量
  （改料号会把锁一起挪过去）。参数 `allow-html="any"`、先父后子、勾选框三件事见上面的「约定与坑」。
  **BOM 料号 ↔ 库存料号要能对上**：Fritzing 写 `C-100NF-16V-0603`，淘宝那单记的是 `100NF`，两边不一样的料号
  就是「在库 0 / 缺 2」。所以每行料号输入框带 `list="stockCodes"`，`mfgDevBomDetail` 多返回一个 `stockOptions`
  （`componentStockOptions`：**只给在库 > 0 的料号**，`料号 + 名称 + （在库 N）`，**本版 BOM 的料号排在最前**、
  其余按料号排序，最多 `MAX_STOCK_OPTIONS` = 300 条），模板里 `<datalist id="stockCodes">` 一次渲染；
  **料号比对不分大小写**（`lotsOfComponent` 用 `equalsIgnoreCase`、汇总与锁料按 `upperCode` 归组），
  但只差大小写的才自动对上，差在别的字符上仍要改料号或改批次的料号。
  **排序 + “本版优先”那两句别删**：开发库里在库料号早超过 300 个（测试/巡检的历史数据），
  按插入顺序或单纯按料号排，`C-100NF-16V-0603` 会被挤出名单——“stock codes are offered”就是这么红了一次
  （`offerOrder`：先放这一版的料号，再放其它，然后才截断；单测钉住了）。
  **`componentStockOptions` 里要给 `onHandQty == null` 的批次补 `ensureLotLedger`**（跟 `componentStock` 一样）——
  刚建好、还没汇总过的批次否则不会出现在下拉里，人正要选的时候偏偏看不到它。
  **整表保存（`mfgDevBomSaveAll`，页面上的「保存全部料号与数量」）**：一行一行的「保存」照旧能用（每行自己的
  `<form id="bomRowN">`），整表那条是页面上另外一张表单 `#devBomAll`，提交时脚本现场往表单里塞一行一个
  `input[name=row]`（`行号|料号|数量`），事件 `MfgDevBomEvents.saveAll` 用 **`request.getParameterValues("row")`**
  读（**不能用 `UtilHttp.getParameterMap`**：它会 trim，料号里的空格和重复的键都不保险），
  `MfgDevBomServices.rowEditOf` 拆成行（`|` 只取首尾两个，中间可能还有 `|`）。
  单行保存与整表保存共用 `applyItemEdit`（挪锁 → 补锁 → 写行），**整表保存跳过没改动的行**（料号与数量都比过），
  所以整表保存不会在流水上乱写；返回 `savedLines` / `keptLines` / `goneLines`。
  **图里没有的件手工加（Step 177）**：面包板上的转接板、电池盒不在原理图里，`mfgDevBomItemAdd`
  （表格下面「加一个元件」）往**最新一版**里插一行：料号 `partCode`（**不能叫 componentCode**，见上面
  “表单字段不能和 redirect-parameter 同名”）、名称 `partName`、数量、位号；同一版里同一个料号**拒绝重复加**；
  插完按 `applyItemEdit` 同一套锁料，再 `updateHeadCounts` 把 `MfgDevBom` 上的计数缓存改回去。
  **关键：行的 `sourceId = MFG_BOM_MANUAL`，`devBomImport` 把它从上一版搬进新版**（`withManualParts`，
  文件里已经有这个料号就以文件为准）——不搬的话每次导出都会把它挤掉、锁料与缺货清单跟着丢。
  搬迁是纯函数（`withManualParts(rows, typedIn)`），单测钉住；`DevBomRow.typedIn()` 负责把它标成“不变 + 手工”。
  **保存完要停在这一段**：`dev.ftl` 末尾那段跳转脚本按回来的参数决定跳 `#devbom`（`componentCode` / `savedLines` /
  `releasedQty`）还是 `#project`（导入等），别把 `toBom` 那句删掉——不然每按一次保存都被甩回项目说明段。
  **点项目号、保存任何表单、导入 / 改行 / 释放锁料之后，页面都会滚到项目说明段**（列表里的项目号链接自带
  `#project`；`dev.ftl` 末尾一小段脚本再调 `jump.js` 的 `jumpUnderNav(#project)` 把标题摆到导航条下面，
  只在地址里带 `projectCode` 时跑）——开发页上面是立项表单和项目列表，不滚的话人以为“没反应”。
- **会话过期后登录，要回到原来那一页（Step 176 修的老 bug）**：用户报“重启实例后点『产品开发』跳登录，
  登录完却落在工单页”。根因在 `MfgLoginEvents.pageOf`：框架 `LoginWorker.checkLogin` 存的是
  `request.getPathInfo()`，而本 webapp 挂在 `/mfg/control`，所以存进去的是 **`/dev`**（不是 `/control/dev`）；
  旧代码把“以 `/` 开头”当成完整地址，拼成 `/mfg/dev` → `safeReturnTo` 判定不是本组件的页面 → 返回 null →
  `afterLogin` **把 `_PREVIOUS_REQUEST_` 删掉了**，框架的“登录后重放上次请求”就永远没机会跑。
  现在 `pageOf` 三种形状都认（`/dev`、`/control/dev`、`dev`），`afterLogin` 也只删**不是页面**的那种
  （`Json`/`Csv` 之类的端点），是页面就**原样留给框架**——框架自己会 `makeLink` 成 `/mfg/control/dev` 并 302 过去。
  两处配套：① `rememberReturn`（Ajax 那条路）里显式 `removeAttribute(_PREVIOUS_REQUEST_)`，否则框架会把浏览器
  送到 JSON 端点上去；② `login` 的 success 从 `view main` 改成 **`request-redirect main`**，这样
  `main` 的 `backAfterLogin` 才能在登录后立刻把 `RETURN_TO` 用掉（原来是“下次点工单时才跳”）。
  **不用改 `security.properties` 的 `login.uris`**：被比较的是请求名（`login`），stock 值已经匹配；
  试过加 `control`，无效（`getRequestUri` 取的是第一段 `/dev` 里的 `dev`）。巡检：`verify-m53c.ps1`（6 项，
  测试实例；flow 1 用 curl 的 cookie jar，因为 PS 的 `Invoke-WebRequest` 会吞掉 401 上的 `Set-Cookie`）。
- **三个实例：开发 8443 / 生产 8453 / 测试 8095（只有 http）**：`verify-m*.ps1` 用 `Invoke-WebRequest` +
  `ServerCertificateValidationCallback` 能过自签证书，但**浏览器自动化不行**，所以另起一个不用 TLS 的测试实例。
  端口：开发 http 8080 + https 8443（admin 10523）、生产 http 8090 + https 8453（admin 10623）、
  测试 http **8095** + https 8444（admin 10723），AJP 也错开（测试 8139/8140）。
  **光把 connector 改成 http 不够**：`ConfigXMLReader.RequestMap` 的 `securityHttps` 字段默认 `true`，
  而 `no.http=Y` 时只有 `http.request-map.list` 里的 uri 才重新赋值，所以 `https="true"` 的请求一律被
  `RequestHandler` 302 到 https（Location 里的端口来自 `WebSite.httpsPort`，看着像“莫名其妙回到 8443”）。
  测试实例要**两处一起改**：`framework/webapp/config/url.properties` 的 `no.http=N` + `port.http=8095`，
  再把**所有** controller（含 `framework/common/webcommon/WEB-INF/common-controller.xml`，`logout` 在那里）的
  `https="true"` 改成 `false` —— 仓库里保持 `https="true"` 不变，只有部署副本被改，所以 `deploy-test.bat`
  每次 robocopy 之后都要重跑 `relax-test-https.ps1`
- **浏览器能点了（Step 81）**：`http://localhost:8095/mfg/control/{main,products,delivery,salesOrders}` 用
  `admin`/`ofbiz` 登录后可以真的点开「3 ▸」、改销售订单行的数量；销售订单那条链路的三个风险点
  （`form="soLine_…"` 绑定的输入框会被 `new FormData(form)` 带上、fetch 成功后只换 `#orderListBlock`、
  被拒时提示变红且不动块）都是这样在真浏览器里确认的

- **系统设置放页面，不靠 -D（Step 61）**：`/mfg/control/settings`（导航在「用户账号」后面，`canManageAccounts` 才看得到）
  用 `mfgSettingsView` / `mfgSettingsSave` 读写 `SystemProperty`（`systemResourceId = "mfg"`，propertyId 就是原来的
  `org.langhua.mfg.vision.*`）；`MfgSettingsServices.setting()` **先读库、再退回 `System.getProperty`**，所以老启动脚本照旧有效。
  密钥只存不回显（表单 `value=""`，留空=不修改），`clear=Y` 删掉三行；管理员判定复用 `accountAdminProblem`。
  页面靠 `data-configured` / `data-source`（DATABASE / JVM）两个属性给巡检断言；m48 结束时必须 `clear=Y`，
  否则 m47 的“未配置时的回答”会挂。**m48 会清空识图配置（包括密钥，密钥不回显也读不回来），
  所以跑完 suite 要重新填**；正式入口是页面上的「测试连接」（`/mfg/control/visionTest`，拿 1 像素图调一次）。
  地址不写全很常见：`OirOrders.normalizeVisionEndpoint` 在**保存时和调用时**各补一次
  （只写域名 → `/v1/chat/completions`，已到 `/v4` 这类版本号 → `/chat/completions`），
  `describeVisionError` 把 404/401/400/429/5xx 翻成人话（404 = 地址没写全）
- **识图返回空明细的四个原因（Step 63/64 都修了）**：① 地址只写域名（靠上面那个 normalize 补）；
  ② **thinking 模型把 token 全用在思考上**——请求现在带 `max_tokens: 4000`；
  ③ 明细可能在 `reasoning_content` 而不是 `content`——`orderFieldsFrom` 两处都读；
  ④ **模型把换行转义了两次（`\\n`）**——旧的链式 replace 会先把它变成「反斜杠 + 真换行」，
  而 `jsonStringField` 的 `\\.` 匹配不到「反斜杠+换行」→ 整条 `lines` 变 null（**真凶就是这条**，
  真实 DeepSeek 回答里就是 `2.91\\n1/4W10K`）。现在用一遍扫的 `jsonUnescape`（支持 `\uXXXX`）代替链式 replace；
  并且**在原始回复上抓 `content`**（先 unescape 再抓会截断字符串）。
  空明细时的提示会**引用模型的原话**（`OirOrders.visionReplyExcerpt`，160 字），
  否则「这不是订单」「模型看不见图」在页面上长得一模一样
- **别拿本系统页面的截图当订单截图**：用户两次都把带报错的自家页面截下来发进来，模型只能回空
  **`deepseek-flash` 是支持看图的**（官方文档 Vision ✓），`deepseek-v4-pro` 不支持——别把"DeepSeek 没有视觉模型"写进文档；
  设置页的例子列表与 m48 的断言按 `deepseek-flash` / `deepseek-v4-pro` 写；
  **只实测过 DeepSeek**，所以页面上**只给这一条路**（接口地址 + `deepseek-flash` 默认就填好，用户只需粘密钥），
  别的服务商（qwen-vl-max / glm-4v-plus / gpt-4o-mini / ollama）**一律不在页面上列**——列一串没验证的候选，
  用户试错又修不好，比没这个功能更糟（Step 88，用户明确要求）
- **「测试连接」测的是页面上的值，成功就顺手保存（Step 88）**：`MfgOrderScan.test` 先读表单的
  `visionEndpoint` / `visionModel` / `visionKey`，空着才回退到库里存的；成功后 `runSync("mfgSettingsSave")`，
  页面把三张卡片就地翻成“已配置 / 已设置 / 本页保存”（`visionStateCard` / `visionKeyCard` / `visionSourceCard`），
  不用刷新。以前只读库，于是“填完不保存就点测试”会回“还没配置”，用户完全不知道错在哪
- **识图未配置的回答带 `"code":"UNCONFIGURED"`**：`answer(...)` 多了个 code 参数，消息里**不出现系统属性名**
  （以前写 `org.langhua.mfg.vision.endpoint / ...`，给工位上的人看毫无意义）；巡检按 code 断言，不匹配中文
- **单价只能存 2 位小数，所以按“实付金额”记（Step 60）**：`currency-amount` 在 Derby 上是 `NUMERIC(18,2)`，
  淘宝一百个电容实付 2.91 的单价是 0.0291，存进去变 0.03（一百个多算 9 分）。所以 `MfgMaterialLot.receivedAmount`
  存实付总额（2 位、精确），单价由 `lotUnitCost()` = 金额 ÷ 数量 算（无金额时回退 `unitPrice`），
  工单实际材料成本用它；到货单行同样 `unitPriceExact = goodsAmount ÷ qty` 给页面显示 4 位。要改列精度得手工 ALTER，先不动
- **订单日期不是到货日；到货日 = 下单日 + 3 天（Step 68，Step 180 改口径）**：截图与导出里那个日期叫 `orderDate`
  （旧回答里的 `date` 也读），**到货日由服务端算**：`MfgSupport.arrivalDateOf(orderDate, today, MfgConstants.ARRIVAL_DAYS=3)`
  —— 下单日 + 3 天，**但不晚于今天**（今天下的单货就在手上，不能算成 3 天后到），下单日没读到就用今天。
  调用方把下单日当 **`orderDate`** 传（`mfgReceiptFromOrder` 的 IN，截图批量走 `o<i>.date`，Excel 走导出里的
  「订单提交时间」），**`receiptDate` 只在人真的填了到货日时才传**；两个都给时 `receiptDate` 优先。
  **补历史时别再退回“今天”**：用户报了“8095 上导入 2018 年的订单，到货日填成了今天”，
  那样批次、到货单、运费占比全挤进本月。页面 `receipts.ftl` 的 `arrivalOf()` 是同一套算法的 JS 副本
  （核对表日期格下面写“到货 xxxx-xx-xx”，`data-scan-arrival` 给巡检断言），**改一边必须改另一边**；
  展开行里的「下单日」输入框可以就地改（`data-scan-day`，别用 `data-scan-date`——那是日期格的）。
  `MfgOrderExcel.dateOf` 顺手放宽成 `2018/12/1`、`2018年12月1日` 都认（读不出来就退回今天，等于又错一次）。
  **已经导错的老单不用手工改库**：同一张单再导一次（批量那条永远带 `overwrite=Y`），
  单头的 `receiptDate` 跟着这次的下单日改回来——条件是这次**真的给了** `orderDate` / `receiptDate`，
  否则“同一张单第二批货也记在这张单上”会被改成今天。
- **同一订单再次导入会先问（Step 77）**：`receiptFromOrder` 对**同料号**不再新增行（以前只跳过完全相同的
  qty+金额，改过数字就会加成两行）；新增 IN `overwrite`：`Y` 时走 `mergeOrderLine` ——
  改单行 qty/unitPrice/goodsAmount **以及那个批次的 receivedQty/receivedAmount/unitPrice 和它的 RECEIPT 流水**
  （再 `recalcLotStock`），所以库存与可追溯性不会跟单据脱节；不是 `Y` 就只 skip。
  页面在提交前先打 `/mfg/control/orderPeek?supplierOrderNo=…`（服务 `mfgReceiptLinesOfOrder`）拿“这单已有哪些料”，
  有重叠就 `confirm()`：确定 → 填 `#overwriteField=Y` 再 `form.submit()`；取消 → 什么都不改
- **明细里就地改数量/单价（Step 76）**：子表每行一个空 `<form data-receipt-line id="receiptLine_<单号>_<行号>">`
  （放在 `</table>` 之后，不能放在表里），单元格的 qty/unitPrice 输入框用 `form="…"` 绑定；
  `submit` 拦截后 POST `/mfg/control/receiptLineJson`（`MfgReceiptEvents.saveLineJson` → `mfgPurchaseReceiptLineSave`），
  成功后 **重新 fetch 当前 URL**、只把 `#receiptListBlock` 的 innerHTML 换掉（所以合计/页脚都跟着变），
  再把之前展开的单重新展开；提示放在块外的 `#listHint`（块被替换也不会丢）。
  **脚本必须放在 `#receiptListBlock` 外面**：innerHTML 插入的 `<script>` 不会执行，toggle 会整个失灵（踩过）
- **到货单列表可直接展开明细（Step 75）**：一个到货单通常就一两个商品，所以列表里把「行数」做成可点的 `1 ▸`，
  点开就在下面展开一张子表（行号/批次/料号/名称/数量/单价/货款），再点收起。
  服务 `mfgPurchaseReceiptList` 多返回 `linesByReceipt`（map：receiptId → 行，**只带当前页的行**，OUT 已声明）；
  模板里**要从 `rl.linesByReceipt` 取**（屏幕把服务结果放在 `receiptList` 下，写成 `linesByReceipt[...]` 会永远取不到，踩过）。
  子表的行用 `data-receipt-line-seq`（不能用 `data-line-seq`，否则详情页的“两行明细”断言会被列表的子表干扰）。
  翻页对断言的提醒：列表按 `-receiptDate, -createdStamp` 排，**新建的单不一定在第一页**，巡检要按 `search=<单号>` 找
- **料号可以重命名（Step 74）**：`mfgPartCodeRename`（IN `oldCode`/`newCode`，OUT 各类行数 + `renamed`/`search`）
  一次改全：`MfgMaterialLot` / `MfgMaterialIssue` / `MfgPurchaseReceiptLine` / `MfgBomItem` /
  `MfgBomVersionItem` / `MfgReplacement` / `MfgStockSetting`（后者是主键：新号不存在就复制一行再删旧的，
  已存在就直接删旧的，等于合并）。页面在「物料批次」页的「料号重命名」框（POST `partCodeRename` →
  redirect `materials?search=<新号>&renamed=<行数>`，模板用 `${(parameters.renamed)!}` 显示成功行——
  OFBiz 的 FTL `parameters` 可以直接取值，不必 `?first`）。没有找到旧料号时返回错误而不是默默不改
- **料号里的空格要留着（Step 73）**：`fittingComponentCode` 只压缩连续空白、**不删词间空格**——
  `5.5V1.5F C型 21*7.5` 以前会被挤成 `5.5V1.5FC217.5`（F / C型 / 21*7.5 连在一起看不出），
  现在原样保留；`codeFromName` 也直接拿名称（含中文与空格）当料号，只有 >100 字符才截前 ~93 位 + hash。
  空名称给 `P-000000`
- **订单上没有料号时（Step 72）**：模型常给一个**空的首列**（`,名称,数量,金额`）。`parseOrderArticleLines`
  不再把这种行丢掉，而是用 `codeFromName` 从名称里造一个：取名称里的可打印 ASCII
  （`5.5V1.5F C型 21*7.5` → `5.5V1.5FC217.5`），实在没有 ASCII 就给 `P-` + 6 位 hash（同名同结果）；
  提示词也加了一句“没印料号就填型号文字，不要留空”。**`checkOrderTotals` 在货款为 0 时直接返回**
  （否则会拿实付去当运费，踩过：空料号 → 行被丢 → 运费变成 9.28）
- **运费要跟实付对账（Step 69）**：模型现在还要给 `paidTotal`（实付款），`OirOrders.checkOrderTotals`
  用「货款合计 + 运费 = 实付」校一遍：对不上就把运费改成 `实付 − 货款` 并在 message 里说清楚，
  没给运费也这么补；实付缺失或明细比实付还大就不碰（让人看）。提示词里把“含运费: ￥2.00 = 2.00，
  免运费/包邮才写 0”和“行金额 = 实付 − 运费”写明白了——之前模型把 2.00 报成 4.00 就是这句话含混
- **截图可以 Ctrl+V / 拖进来（Step 67）**：`receipts.ftl` 的 `#orderBlock` 脚本在 `document` 上挂 `paste`，
  从 `clipboardData.items` 里取 `image/*` 的 `getAsFile()`，再用 `new DataTransfer()` 把它塞回
  `input.files`（老浏览器不行就只用内部变量 `chosen`，按钮发 `chosen || file.files[0]`）；
  **带了 `text/plain` 的粘贴不动**（人是在往明细框里贴文字），只有纯图才拦；`drop`/`dragover` 同理，
  拖动时给 `#orderBlock.drop` 加虚线框（样式在 `mfg.css`）。
  页面脚本可以用 node 离线验：`check-page-js.js`（语法 + 引用的 id 都存在）与 `paste-test.js`
  （假 DOM 跑一遍：粘贴 → input.files → 按钮 → fetch）。**自签证书下 Playwright 打不开 8443**，所以只能这样测
- **照订单一步入库（Step 60）**：`mfgReceiptFromOrder`（IN `lines`：`料号,名称,数量,实付金额`，逗号或 Tab）
  一次完成建批次 + RECEIPT 流水 + 到货单行；**订单号做幂等键**（同号复用单据、重复行跳过、后来补的运费累加到单上）；
  页面上是到货单页的 `#orderBlock`，提示“数量按个填、金额填实付”
- **料号列加宽到 100 字符（Step 66）**：`componentCode` 从 `id`（VARCHAR(20)）改成 `name`（VARCHAR(100)），
  涉及 `MfgBomItem` / `MfgBomVersionItem` / `MfgMaterialLot` / `MfgMaterialIssue` / `MfgReplacement` /
  `MfgPurchaseReceiptLine` / `MfgStockSetting`（这张的 `componentCode` 是主键，Derby 也允许 ALTER 加宽）。
  `MAX_COMPONENT_CODE` 改成 100，`fittingComponentCode` 只对 >100 的保底缩短（规则不变，带 hash）。
  **旧库要手工加宽**：`tools/part-code-100.sql`，先停实例，再用 ij
  （`java -cp "derby.jar;derbyshared.jar;derbytools.jar" org.apache.derby.tools.ij 脚本`，jar 在
  `~/.gradle/caches/modules-2/files-2.1/org.apache.derby/*/10.16.1.1/`）；
  **`connect` 必须带 `user=ofbiz`**——表在 `OFBIZ` schema 下，ij 默认连 `APP`，否则报
  “ALTER TABLE cannot be performed on 'MFG_…' because it does not exist”（实际是 schema 不对）。
  物理表名是 `MFG_MATERIAL_LOT` 这种下划线大写、列名是 `COMPONENT_CODE`。
  巡检 m47 改成断言“长料号被接受且**不被缩短**”
- **截图识别（Step 60）**：`MfgOrderScan.scan`（`/mfg/control/orderImage`，multipart `image`）把图发给兼容 OpenAI 的
  视觉接口，配置项是系统属性 `org.langhua.mfg.vision.endpoint` / `.model` / `.key`；没配时返回 `{"ok":false,"message":…}`
  提示手工填（**绝不报错页**），识别结果只**填入可编辑表单**、人不提交不写库。回答解析在 `OirOrders.fieldsOfOneOrder`
  （纯函数，单测覆盖裸 JSON / ```json 围栏 / chat envelope / `reasoning_content` 四种形状），所以不联网也能测。
  请求体是 OpenAI 的 content 数组（`text` + `image_url` 的 data URL）+ `max_tokens: 4000`；
  端到端可以不用真密钥验证：起一个 `TcpListener` 假接口回一段固定回答（脚本 `mock-vision.ps1`）
- **重复导入不能留下孤儿批次（Step 82）**：`mfgReceiptFromOrder` 原来是 `use-transaction="false"`，
  于是「先建批次 + 流水、再插到货单行」中间一旦失败（比如同一张单被点了两次，两个请求都读到同一个
  `lineSeq`，第二个撞 `MfgPurchaseReceiptLine` 的主键），**批次与到货流水已经提交，行却没写进去**：
  库存多出一份、到货单上看不见，页面上还甩出一大段 Derby SQL。
  现在三件事一起改：① 服务改成 `use-transaction="true"`，失败整单回滚，不留半截数据；
  ② 插行前用 `freeReceiptLineSeq()` 找**真正空着的**行号（并发下也不会撞主键）；
  ③ 失败走 `receiptImportFailure(e)`，把 duplicate / truncation 翻成人话（“这单正在入库（可能重复点了一次）…”），
  其余只留第一句，SQL 用 `Debug.logError` 进日志。单测覆盖这三种形态；
  线上留过的孤儿批次只能按 Step 78 的办法冲掉（`mfgInventoryMove` + `MFG_MOVE_SCRAP`，备注写清原因）
- **运费按月看（Step 59）**：`mfgPurchaseFreightTrend`（IN `fromDate`/`toDate`/`groupBy`）复用 `periodKey` 与 `receiptSummary`，
  一个期间一行：单据数 / 货款 / 运费 / 采购支出 / 运费占比，合计行由同一套 `round2` 算；报表页 `#freightCards` +
  `#freightTable`（行上 `data-period`）+ `#freightTotalRow`，CSV 走事件 `MfgExportEvents.freightCsv`
  （`/mfg/control/freightCsv`，七列 + 合计行 + UTF-8 BOM）。**报表页加了卡片会把巡检里“六个卡片”的计数弄挂**，
  所以 m35 改成只数 `id="freightCards"` 之前的部分；PowerShell 的 `String.Split('…')` 是按**字符**切的，要用 `[regex]::Split`
- **采购运费是整单的期间费用，不摊进料价（Step 58）**：淘宝一个单混着买电阻和芯片，运费按数量摊会把小件单价抬高几倍，
  按金额摊又让贵料背运费，都会失真。所以新增 `MfgPurchaseReceipt`（`PR-yyMMdd-NN`，供应商/店铺订单号/到货日/`freightAmount`/`allocationId`）
  + `MfgPurchaseReceiptLine`（`receiptId` + `lineSeq`，`lotId` 上有 **unique 索引**，一个批次只能挂一张单）：
  批次单价、BOM 单价、工单实际材料成本全部保持**实付价**，运费在单上合计并给出“运费占货款”比例。
  `allocationId` 先只接受 `MFG_ALLOC_NONE`，`BY_AMOUNT` / `BY_QTY` 两个值先占位，以后打开不用改表。
  页面 `/mfg/control/receipts`（导航在「物料批次」后面），服务 `mfgPurchaseReceiptSave` / `LineSave` / `List` / `Detail`，
  列表与详情共用纯函数 `receiptSummary`（`lineCount` / `goodsTotal` / `freightTotal` / `spendTotal` / `freightShare`，货款为 0 不算除法）
- **列表翻页统一用 `pager.ftl` 宏（Step 71）**：`webapp/mfg/pager.ftl` 的 `<@pg.pager action query page pageCount total unit pageSize/>`
  出「第 x / y 页，共 n 条」+ 首页/上一页/页码窗口（当前页 ±2，带 …）/下一页/末页 + 每页 20/50/100，
  当前页高亮、不可用的按钮变灰 span。`query` 是**已经 `?url` 过的筛选串**（不带 page/pageSize，可空），
  调用方用 `<#assign pagerQuery = ''><#if (x.search)?has_content><#assign pagerQuery = 'search=' + x.search?url></#if>` 拼，
  空筛选不会产生 `?search=&page=2`。靠 `data-page` / `data-pages` / `data-page-link` / `data-page-size` 给巡检断言。
  **Step 79 起 14 个列表页全部换成了它**（products / materials / main / claims / dev / eco / vendors / buyers /
  delivery / shortage / stock / stockMoves / salesOrders / receipts），文件里不再有手写的翻页段；
  换法：`<#import "pager.ftl" as pg>` + 把筛选拼成 `'search=' + ((lr.search)!'')?url` 这样的**字符串加法**
  （单引号字面量里不插值，所以不能直接塞 `${…}`），并**必须给默认值加括号** `((x)!'')?url`，
  否则 `!` 的优先级低于 `+`，整句会解析成 `(a + b)!c`；
  `mfgPurchaseReceiptList` 补了 `pageSize` IN，否则换每页条数被静默丢弃
- **一张截图里好几张单（Step 86）**：识图的 prompt 现在要求**永远**回答
  `{\"orders\":[{orderNo,shop,orderDate,paidTotal,freight,refunded,lines}]}`（列表页 `x2` 是数量、`合计` 是实付）；
  `OirOrders.orderListFrom(reply)` 拆成 `List<Map>`（`orderAnswerText` 先看 chat envelope 的 `content` /
  `reasoning_content`，`objectTexts` + `matchingBrace` 手写扫花括号，字符串里的 `{}` 不计数），
  `orderFieldsFrom` 就是「取第一条」，老形状照旧能用。1 张单走原来的填表流程；>1 张返回
  `count` + `orders[]`（带每条 `note`），页面渲染 `#scanOrders` 核对表（`data-scan-order`），
  点「导入这些单」POST `/mfg/control/receiptFromOrdersJson`（`MfgReceiptEvents.ordersJson`，
  参数 `count` + `o<i>.orderNo/shop/freight/lines/refunded`），服务里**每张单一次 `runSync(..., -1, true)`**，
  一张失败不影响别的；结果里 `new` = `importedCount + updatedCount`，所以**重复导同一张截图**时
  `imported=0`、页面显示“之前已入过（这次没新增）”，不会重复建批次。退款单在 `scan` 里就登记进
  `MfgRefundedOrder`，页面上过滤掉不发（服务端还有 `refunded=Y` 与黑名单两道）。
  **真实淘宝「我的订单」截图实测通过（2026-10-24，3 单含 1 单退款）**：订单号/店铺/日期/`x5` 数量/
  `合计` 与 `实付款`、`含运费` 都读对，退款那单 `refunded=Y` 且金额按 实付 − 运费 算；
  料号列优先取标题里的型号（`ATECC608B-SSHDA-T`），如果没有型号就用规格行/商品名
- **核对表每行一个勾，只有打了勾的才导入（Step 326，用户提的“私人物品不入库”）**：
  表格最左多一列「导入」，行里是 `<input type="checkbox" data-scan-pick="scan-<i>">`，默认全勾；
  状态存在 order 对象上（`order.picked = 'N'`），所以**「保存这一行」/「删掉这一行」重渲染后勾还在**；
  没勾的行状态写「不导入（没勾选）」（原来的状态存在 `data-status`，重新勾上会还原），
  表头 `#pickAllOrders` 是全选 / 全不选（三态：部分选中给 `indeterminate`），退款 / 关闭的行勾是 `disabled`、
  不参与全选；摘要行写“已勾选 N 张，M 张没勾选、不导入”，导入完成后还多一句“M 张没勾选、没导”。
  发请求时没勾的单**根本不进 `o<i>.*` 参数**（`count` 也跟着少），所以**服务端不用改**。
  巡检/自动化断言用 `data-scan-pick`、`data-scan-key`（行上的键，用来找那一行的状态格），不要断言中文
- **1688 的采购单不能被标成淘宝（Step 327）**：用户贴 1688 采购订单截图，核对表「店铺」列却是
  「淘宝 · 深圳市顺顺科技有限公司」——识图的 prompt 只写了 `platform: 淘宝 / 天猫`，模型按习惯答了淘宝。
  修法两层：① 长/短两个 prompt 都加上 1688，并写明「页头橙色 1688、列名 采购订单 / 货号 / 已付款金额
  就是 1688，卖家是公司也不改变这一点」；② `OirOrders.platformOf` 归一化（1688 / alibaba / 阿里巴巴 →
  1688，tmall → 天猫，taobao → 淘宝，其余原样、空还是空），单测 `labelsA1688PurchasePageAs1688`。
  `HEADER_PROMPT` 也补了「1688 那一行是 订单号 / 采购时间 / 店铺名称 或 供应商」
- **京东页的缩略图也要抽出来（Step 328 第三半）**：用户问「解析不出商品的小图吗？」——京东那页抽到
  **0 张**。原因：`OirShots.boxesOf` 先按「颜色最左边缘」定图片列，京东的缩略图小、同一行还有红色价格与
  红色角标，一行的彩色游程从图片一直连到文字，几块之间左边缘对不上，`pictureColumn` 返回 -1。
  现在 `column < 0` 时改走 `smallPicturesOf`：按**墨块**（像素值 < `INK`=225）逐行连成块，
  宽高都要 ≥80 且 ≤700、长宽比 2 以内，至少 2 块才算（一块仍不猜）。
  两个坑：① `INK` 用 245 会把浅灰的「子单」条也算成墨，缩略图被并成整页宽的块而丢掉；
  ② 整行宽过 700 的墨块（页面通栏文字/灰条）必须**不参与**，否则同样的合并。
  实测京东那张 3604×3678：6 张缩略图全出，内容就是商品照片（显卡/主板）；单测 281 个
  （新增 `findsTheSmallPicturesOfAPageWithoutAPictureColumn`）
- **缩略图也有分辨率下限**：768px 宽那张 1688 截图里缩略图只有 ~60px，低于 80 的门槛，仍旧抽不出来——
  想要小图就用正常分辨率截图（1600 以上宽）
- **京东拆单（「拆分为以下订单」）算一张单，子单号记进单据备注（Step 328 第四半）**：用户的京东页里有一张
  `3686417002994621`，块头印「订单金额 ¥847.90」、下面两行「子单号：…」（838.51 主板 + 8.89 导热膏）；
  再往下 11-17 那张 `3685417012385539`（622.92）是**另一张单**（用户确认：这页共 5 张单，第 4 张有 2 个子单）。
  模型两次把 622.92 并进父单、还编了个 `优惠 622.42` 把账做平，页面因此不报「实付与明细对不上」。
  修法：① prompt 写明**子单号不是订单号**，并给了一个完整例子（一个 block = 847.90 的订单 + 两行 838.51/8.89）；
  ② 新增字段 `subOrders`（`OirOrders.subOrdersOf` 只留 6～24 位数字、最多 5 个），页面上写在订单号下面
  「子单 3686417012452737、3686417002992764」，导入时 `MfgReceiptEvents.ordersJson` 把它写进到货单
  **note**「拆单：子单 …」。实测：5 张单，第 4 张 `明细2`、货款 847.40、实付 847.90（差 0.5 页面会提示核对）
- **拆单块的图：两行就该两张图（Step 328 第五半）**：用户指出第 4 单有两个子单，就该有两张商品图，页面只有一张。
  原因两层：① 块被两段各读一次时，两次都把**同一张**图存成新 id（内容一模一样），合并没有去重；
  ② `joinShots` 拼两遍的图后一行明细配了两张图。修法：`storeOne` 加 `Map<Integer,String> filed`——
  同一个 `place` 只存一次、返回同一个 id；合并时 `OirOrders.joinShots` 按 id 去重、按合并后的行数截断；
  `OirScan.answer` 出 JSON 前再 `OirOrders.trimShots` 按行数裁一次（去重后行数会变）。
  实测京东第 4 单：明细 2、图 2，两张分别是主板和导热膏（哈希不同，肉眼确认）
- **子单号写在展开的明细里（Step 328 第六半）**：用户要求「子单号放在展开的明细里，方便准确对应」。
  所以：① 订单号下面只写「拆单 N 个子单」；② 每行明细（点开「N ▸」那张小表）最后一列是 **子单号**，
  来自回答里每个 item 的 `subOrder`（`OirOrders.lineSubOrdersOf`，与行一一对应，缺的留空占位，
  存成 `lineSubOrders` 逗号串）；③ 页面用 `td.subno`（小字、`word-break: break-all`）免得 16 位数字被裁；
  ④ `mfg.css` 改了要**把 `?v=` 加一**（这次 56 → 57），否则浏览器用旧样式，列宽与断行都不对
- **立创商城的订单页（Step 329）**：用户贴 `member.szlcsc.com` 的截图，三处不对：① 平台没认出来；
  ② 第 1 单货款读成 20.65（实际 30.65）；③ 商品小图抽不出来。页面口径：块头
  `订单金额：¥29.65（含运费 ¥9）` 是实付，行右侧红字 `¥30.65`（单价 6.13 × 5）/ `5个` 才是货款；
  30.65 + 9 − 29.65 = 10 是没印出来的优惠券，所以 `discount = 货款 + 运费 − 订单金额`。
  修法①：prompt 的 platform 加 `立创`，写明「页头 立创商城、行里有 编号：C1518769 就是立创，绝不是淘宝」，
  并讲清 订单金额 / 含运费 / 行红字 三个数各是什么——**单行明细的 amount 取行红字**，不是
  `paidTotal − freight`（20.65 就是这么来的）；`platformOf` 认 `立创` / `lcsc` / `szlcsc`；
  `HEADER_PROMPT` 补立创那一行（`2026-10-07 09:32:46 订单编号：SO…`，不印店铺）。
  修法②（缩略图）：立创页的列检测给不出列（彩色 run 只有一个），落到 `smallPicturesOf` 墨块兜底；
  旧门槛 `MIN_SQUARE_SIDE` 80 太高（芯片图的墨块只有 126×55）→ 降到 40、宽高比放到 `MAX_ASPECT` 3；
  可这样蓝色的「合并支付」按钮（145×55）也成了图，于是 `twinOf` 收紧成「同一个左边缘（±8）+ 同一个
  宽度（±10）+ 行不重叠」——同一列的缩略图是同一尺寸印出来的，按钮只是碰巧和芯片差不多宽。
  修法③（副产物）：墨块**右边缘贴到搜索列 `xTo` 的直接丢掉**（它被截断，宽度不可信）——页头那条浅色
  号码带截断后宽 321、宽高比 2.9，正好落进新门槛，`keepsThePaleBandOfAnOrderHeaderOutOfThePictures`
  立刻红了。实测：立创 2 框（两张芯片图）、京东 6 框、1688 8 框，单测 285 个
- **单行明细的金额被「实付 − 运费」改小了（Step 329 第二半）**：真机识图后货款还是 20.65。
  原因是 `tidyOrder` 的 Step 132 那条规则——「只印一行明细的块，货款就是实付减运费」——
  它无条件把行金额改成 `29.65 − 9 = 20.65`，而那 10 元是页面没印出来的优惠券。
  修法：`OirOrders.itemsIn` 记下「这一行的钱是价 × 数量算出来的」（`pricedRows`，来自模型给的
  `price` / `times` 两个**页面上印着的**数），`tidyOrder` 里
  `pricedRows >= kept.size()` 时跳过 Step 132 的改写；差价随后由 `checkOrderTotals` 按
  `优惠 = 货款 + 运费 − 实付` 补上（上限 `MAX_DISCOUNT_SHARE` 50%、不超过最贵那行）。
  Step 132 的老用例（`dearer` / `invented`，直接给 `lines` 没有 price/times）照旧夹住，
  单测 `keepsTheGoodsOfA立创BlockThatPaidWithACoupon`。
  prompt 里也补了「立创印 `单价 ¥6.13` + `数量 5个`，所以 price=6.13、times=5」
- **两张重叠切片把同一块读了两遍（Step 329 第三半）**：立创页没有橙色购买按钮，
  `blockCountOf` 给 0（实测这一页其实数出了按钮，但不是块数）→ `foldExtraReads` 没法判断「块数比单数少」，
  同一单号在核对表里出现两行。新增 `OirOrders.foldTheSameNumber`：**单号相同**且（明细一模一样，或
  行数与货款总额都相同）且（两边的下单日相同 / 有一边没读到）才合成一张，保留「明细和实付最接近」的那次读法；
  单号相同但明细不同的仍按两张单留着（那是模型把号读错了，删一张会丢单）。**无条件调用**（不再看 `blocks`）。
  `joinReads` 的备注改成「单号相同的两行已合成一张，请对着截图核对」（不再提块数）
- **宽图被切成一条条又矮又长的薄片（Step 329 第四半，读数噪声的真正来源）**：立创那张 3604×2935 的图
  `blockHeightOf` 量不出块高（两块不够重复）→ `sliceTargetOf` 退回 `SLICE_HEIGHT` 900 → **6 片
  3604×765…1080**；模型端把每片缩到自己的宽度，3604→~1568 后每片只剩 ~380 行高，数字全糊，
  于是「2 张单读成 3 张」「货款读成单价 6.13」。修法：`sliceTargetOf` 里加
  `readable = clamp(width / 2, MIN_SLICE_HEIGHT, MAX_SLICE_HEIGHT)`，取 `max(target, readable)`——
  一片的宽最多是高的两倍。立创那张变成 2 片（1896 + 1539），实测连续三次识别都是 2 张单、
  30.65/29.65/优惠 10.00；1688 那张 3604×4175 的页面（真的只有 4 张单）变成 3 片，4 单 + 6 张图全出。
  窄页（1200 宽）`width/2 = 600 = MIN_SLICE_HEIGHT`，几何一点没变，老测试照旧过
- **立创的「数量」印成 `5个`，没有 x（Step 329 第五半）**：`moneyOfPriceAndTimes` 只认 `x5`，
  模型照页面原话答 `times="5个"` → `toDouble` 得 -1 → 退回模型答的 `amount`（=单价 6.13）。
  修法：解析前先去掉尾部的单位（`COUNT_UNIT`：个/只/件/块/条/包/片/张/套/袋/盒/pcs），
  `SHORT_PROMPT` 也补了一句「立创 数量 印成 5个 没有 x：price 取单价、times 取这个数」
- **一张截图只有一个平台（Step 330）**：淘宝那张 28 张单的长截图里，有 7 张被标成
  `1688 · 深圳市优信电子有限公司` 这种——卖家名是「…有限公司 / …商行 / …科技 / 企业店」，
  模型把“像公司的卖家”当成了 1688（正是 Step 327 那句“卖家是公司也不改变”被过度套用）。
  两层修法：① prompt 里 `platform` 改成**整页属性**：「一张图的所有块同一个词（淘宝页可以混天猫），
  `深圳市…有限公司 / …商行 / 企业店 / …科技` 是卖家不是平台，淘宝页里这种块是 淘宝，绝不是 1688」，
  1688 那段补一句「平台标签从页头读，不从卖家名字读」；② `OirOrders.unifyPlatforms`：
  同一张截图里出现多个**站点**时（淘宝+天猫算一个站点，1688 / 京东 / 立创 各自独立），
  把少数派改回多数派，并在那一行的备注里写「这行原本读成 1688，整页都是 淘宝…」。
  改写的词用**站点本名**（淘宝），不给没看到天猫标的小店安上「天猫」。
  实测同一张图：改前 淘宝 12 / 天猫 8 / **1688 7**，改后 淘宝 16 / 天猫 12 / 1688 0
- **页面标题**：from 淘宝 / 1688 改成 **淘宝 / 1688 / 京东 / 立创**（用户要求）
- **改 prompt / 抽图规则要重编 jar**：`OirScan.PROMPT` / `SHORT_PROMPT` / `OirShots` 都是 Java，
  拷模板不生效，三套都要走 `deploy-*.bat`（单测 281 个，`mfg-tests-all.bat`）
- **京东的订单页也要认（Step 328）**：用户贴京东「订单中心」截图，平台列成了 `淘宝 · 京东`、自营那几块
  店铺干脆写成「京东」。同 1688 的两层修法：① prompt 里 platform 加 `京东`，并写明「页头红色京东 /
  订单中心、列名 订单编号 / 下单时间 / 店铺 / 订单状态 就是京东」；`shop` 补一句「京东自营只印 京东，
  那是平台不是店铺，留空」；`HEADER_PROMPT` 也加京东那一行；② `platformOf` 认 `京东` / `jd.com` /
  `jingdong` / 字面 `JD`（`lower.equals("jd")`，别用 `contains("jd")` 会误伤）
- **窄图先放大再送模型（Step 328 第二半）**：京东那页只有 768 像素宽，模型把订单号/金额读串（一次只认出
  4 张、金额 847.00 这种）。`OirScan.readableImage` 在**发送前**把窄于 `MIN_SLICE_WIDTH`(1000) 的图
  用双三次插值放大 2～4 倍（像素上限 6M，超了就不放），**切片几何不动**——所以
  `cutsALongPageIntoOverlappingSlices` 那些按行数断言的测试照旧过；只有真正上线的字节变了。
  实测同一张京东图：放大前 4 张、金额乱；放大后 6 张全出、状态不再误判成「交易关闭」
- **京东页有两个金额**：块头 `订单金额 ¥647.90` 是订单总额，商品旁边的红字才是实付；prompt 里写明
  `paidTotal` 取红字、不取 `订单金额`。**但 768 像素宽的原图里分位数字仍会读差**（347.98 读成 347.90），
  要准就截更大的图（窗口放大 / 150% 缩放），别指望 prompt 从糊字里抠出数字
- **平台名和店铺名一样时只显示一个**：`receipts.ftl` 里 `platform === shop` 就只写 shop，
  否则自营单会显示「京东 · 京东」；巡检断言用 `data-scan-key` 找行，别指望这格里有分隔点
- **没有“单条识别”这条支路了（Step 90）**：用户要求「单条就是多条的特例」，所以 `scan` 不再有  `orders.size()==1` 的分支——**总是**返回 `orders[]`（加 `count`），页面也**总是**渲染 `#scanOrders` 核对表
  （1 张单就是 1 行，按钮文字自动变「导入这张单」）。原来那条“填进下面的表单 + 红色退款横幅”的支路连同
  `fill()` / `showRefund()` / `#refundBlock` / `wireOrderForm` 里的退款守卫一起删了，`#refundField` 只留隐藏字段（恒为 N）；
  退款信息现在只在核对表里（行上标红「已退款，不入库」），**整张截图都退款时把「导入」按钮藏起来**。
  下单日只显示不落字段：日期格里带 `data-scan-date`（m47 靠它断言“下单日没被当成到货日”）；
  核对表也挪到了识别按钮下面（原来在手填表单下面）
- **到货单行要能删（Step 94）**：用户问“行号 20 那行要删，去哪儿删”—— 服务 `mfgPurchaseReceiptLineSave`
  一直支持 `delete=Y`，只是页面没有按钮。现在明细里每行右边是「保存 + 删除」两个按钮，各绑一个表外的
  隐藏表单（`receiptLineDel_<单号>_<行号>`，`style` 不许内联所以用 `class="secondary"`），
  `onclick="return confirm(...)"` 里写明“只从单据上删掉，批次和库存不动”；
  **删行不动库存**（单据是“买了什么”的凭证，要冲库存走「库存 → 流水」的报废），删完表头的行数/货款/合计自动重算
- **回答被截断要说清楚（Step 94）**：截图一行十几张单/商品名很长时，thinking 模型会把 8000 输出额度用在思考上，
  答案是半截 JSON（`orderCount` 读得到、`orders` 解析出 0 条）。`scanFailure` 现在先看
  `orderCountIn(reply) > 0` 就给“回答被截断，一次只框一两张单”的话术；重试那次**换用 `SHORT_PROMPT`**
  （短提示词 → 想得少、答得快），第一次仍用完整 `PROMPT`
- **红包 / 满减是整单优惠，不是“金额不平”（Step 95）**：用户截图的单子 货款 9.00 + 运费 2.00 = 应收 11.00，  用了淘宝红包 0.27，实付 10.73，旧逻辑报“金额对不上”。现在 `MfgPurchaseReceipt.discountAmount` 记整单优惠，
  口径 **实付 = 货款 + 运费 − 优惠**，`receiptSummary(lines, freight, discount)` 多返回 `discountTotal`，
  `spendTotal` 扣掉优惠；到货单页（建单框 / 汇总 / 列表 / 详情页「优惠」框）、核对表（「优惠」列）、
  报表的采购支出都用这一份。**模型侧**：`PROMPT` 多问 `discount`（优惠 / 红包 / 券），`fieldsOfOneOrder` 带出来；
  读不到时 `checkOrderTotals` 用差额反推（`0 < 货款+运费−实付 < 货款` → 记成优惠），
  `totalsDisagree` 也只在**差额大于货款**时才判“没读全”，否则红包会白白触发一次重试。
  旧库要跑一次 `tools/receipt-discount.sql`（`apply-receipt-discount.ps1` 会停实例 → ij → 起），
  **列是 `NOT NULL DEFAULT 0`：新建单据时必须显式写一次 `discountAmount`**（`purchaseReceiptSave` 曾漏掉，
  Derby 直接 `Error while inserting`，页面只看到一个 200 的建单页跑回自己——m46 就是这样挂了 24 项）
- **库存变动原因借 OFBiz 的 `IID_REASON`（Step 96）**：用户嫌“手工登一笔”只有 报废/退料/补入库/调整 四项、
  问 OFBiz 里那些原因（丢失之类）能不能用。OFBiz 的清单在
  `applications/datamodel/data/seed/ProductSeedData.xml` 的枚举类型 **`IID_REASON`**（8 项：
  `VAR_LOST` / `VAR_STOLEN` / `VAR_FOUND` / `VAR_DAMAGED` / `VAR_SAMPLE` / `VAR_INTEGR` /
  `VAR_MISSHIP_ORDERED` / `VAR_MISSHIP_SHIPPED`），**id 照抄**（导出/对账同一套编号），只在代码里给中文名。
  `MfgInventoryDetail.reasonEnumId`（id 类型，可空）；`movementTypeOfReason()` 给每个原因一个默认类型
  （丢失/被盗/损坏/样品/多发 → 报废，生产领用 → 发料，找到/供方少发 → 补入库），
  `movementReasonProblem(type, reason, qty)` 只校验**方向**（调整看 qty 的正负），方向冲突就报中文错误——
  **不要**改成校验“类型必须完全等于原因暗示的类型”，报废与调整都是出库，硬绑会挡人。
  页面：表单里原因在下拉里、`<option data-type>` 带目标类型，脚本在 change 时把类型拨过去；
  流水表多一列 `data-reason="…"`，过滤器也按原因筛（`mfgInventoryLedger` 的 IN/OUT 都加了 `reasonEnumId`，
  屏幕 `<field-map>` 别漏，否则筛选被静默丢弃）。
  **盘点差异也能登记原因**：`mfgStockCount` 的 IN `reasonEnumId` 写进 `MfgStockCount.varianceReasonId`
  （这一列原来是写死 `MFG_MOVE_COUNT` 的占位，现在放真原因）并带到 `MFG_MOVE_COUNT` 流水上；
  `MOVE_COUNT` 自带正负号，所以 `movementReasonProblem(MOVE_COUNT, reason, variance)` 能直接判方向——
  盘亏配「找到」会被拒；盘点页每行一个原因下拉 + 备注框，历史表多一列 `data-reason`。
  **中文名只在 `webapp/mfg/reason.ftl` 的 `label()` 一份**（`stockMoves.ftl` 与 `stockCount.ftl` 都 `#import "reason.ftl" as rs`），
  以后加原因改这一个文件 + `MOVE_REASONS` + 两处下拉即可。
  旧库跑 `tools/inventory-reason.sql`（`apply-inventory-reason.ps1`：停实例 → ij → 起）——
  **列可空**，所以不像 Step 95 那样必须显式写值。
- **核对表可展开，重新导入是“覆盖”不是“跳过”（Step 93）**：用户发现第一次少读了一件商品，
  改好再导时那件“已经存在”的料号被跳过、数字没更新（到货单上留下 0.0000 单价的行）。
  现在：① `showOrders` 在明细列出「2 ▸」（`data-toggle-lines="scan-<单号>"` + 紧跟一行
  `tr[data-lines="…"]` 里的内表，**复用 `expand.js` 和 `tr[data-lines]` 的折叠 CSS**，
  不要另写一套开关）；② 批量事件 `ordersJson` 传 `overwrite=Y`，所以同料号走 `mergeOrderLine`
  （改行 + 批次 + RECEIPT 流水 + `recalcLotStock`），新料号新增；
  ③ `receiptFromOrder` 在 `overwrite=Y` 时**把运费设成这次的值**（不再是累加，否则上一次写错的运费永远改不掉）；
  ④ 结果消息分开写“新增 N 行 / 覆盖 M 行 / 无变化 K 行”，并且**点名这次没出现的旧行**
  （`leftOverCount` / `leftOverLines`）：不默默删（删会动物流），让人自己判断
- **识图失败就自动重试一次（Step 89）**：真人用下来十次里有一两次识别不出来，重试就好。原因查到两个：① thinking 模型把  `max_tokens` 全用在 `reasoning_content` 上、`content` 是空串（日志里 `carried no lines` 那条 13 KB 的回答就是这么来的）——
  **4000 不够，已改成 8000**；② 模型读漏了列表里的一张单却正常返回。所以 `scan` 现在**最多发 3 次**（`ATTEMPTS`，
  中间 `pause()` 700 ms，第 2、3 次用 `SHORT_PROMPT`），条件是「IOException」或「解析出 0 张单」或「模型说看到 N 张、只读出 M 张」——
  prompt 里因此多了 `"orderCount":"N"`（`OirOrders.orderCountIn`，缺失时按 0 = 不校验）；
  都不行就 `scanFailure(reply, transportProblem)` 分三种情形给话术（连不上 / 输出被截断 / 读不出订单），
  答案带 `"code":"NO_ORDERS"`；页面上失败后按钮文字变成「再试一次」。
  **实测**：同一张 3 单截图连跑 11 次，11 次都读出 3 张单（改之前大约十次里会有一两次失败）
- **淘宝电阻/电容是整包卖的，数量要乘包装量（Step 97）**：用户指着订单详情页说“数量识别有误”——
  9 行里 8 行回 1，其实每行是 `30K（一件100只）` 的 ×1，二极管是 `(50只)` 的 ×4。
  灰色规格行里的包装量有四种写法：`一件100只` / `（50只）` / `100只装` / `1件=100个`，
  **数量 = ×N × 每件只数**，而**金额仍是那一行实付的钱**（1.20，不是 1.20×100），单价于是 0.0120
  （`receivedAmount` 存 1.20、`lotUnitCost` = 金额 ÷ 数量，见 Step 57 的老口径）。
  `PROMPT`/`SHORT_PROMPT` 都写明了这条，并且“包装量不进料号”（`30K（一件100只）;1%精度;0603贴片电阻` 只取 `30K`）——
  不写这条，模型会把整行规格当料号，同一颗料每次买都成新料号。
  **兜底**：`OirOrders.ignoredThePackSize(reply, linesOfOrders(orders))` —— 回答里出现过包装量、
  而每一行数量都是 1，就当作没读好再发一次（钱仍然对得上，人最难发现，比“张数对不上”隐蔽得多）。
  实测同一张 9 行截图 8 次：数量都是 `[100×8, 200]`、金额合计 15.90；导入后到货单 9 行、
  货款/合计 15.90、单价 0.0120 / 0.0300 / 0.0150
- **答案用“一行一个对象”，不是一行一串制表符（Step 98）**：用户发来一张两张单的截图（第二张两件相似电池），
  旧格式 `"lines":"code\tname\tquantity\tamount"` 要模型自己转义 `\t`/`\n`，它经常出错——
  实测出现过一行金额变成 `3.24;402530`（第二件商品被第一件吞掉）、整张单丢掉、某行 code 空着。
  现在 `PROMPT`/`SHORT_PROMPT` 要的是 **`"items":[{"code","name","qty","amount"},…]`**（一件商品一个对象），
  `OirOrders.itemsIn()` 把它读回内部的行字符串；**旧的 `lines` 仍然兼容**（mock 图、老回答照旧能用），
  `matchingBrace` 拆成 `matchingCloser(text, open, opening, closing)` 以便同时支持 `[]`。
  `itemsIn` 遇到 `code` 空着就用 `codeFromName(name)` 补上（和导入那条路同一个函数，核对表里看到的就是会存下去的）。
  另外两处兜底：`anyUnreadable()`（数量 ≤ 0 或金额不是数字 → 当作没读好，重发）、
  `answerScore(orders, seen)` + `scan` 里**保留分数最高的那一份**（第 3 次可能比第 1 次差，不能“最后一份说了算”）：
  分数 = 单数×1000 + 行数×10 + 金额能对上的单数 + （单数等于模型自报张数时 +500）。
  实测同一张两单截图连跑 4 次：4 次都是 2 张单、3 行、金额 77.99 / 3.24+2.94+运费 2.50 = 8.68
- **长图切段识别 + 多平台口径（Step 99）**：用户反馈“一张 5 张单的图往往要识别 2、3 次”。  现在 `MfgOrderScan.slicesOf(image)` 把高于 `SLICE_HEIGHT`（900 px）的图按 150 px 重叠切成几段，
  每段单独问一次（`readPicture(picture, …, partial=true)`，**段里允许金额对不上**，因为一张单可能被切成两半），
  再用 `OirOrders.mergeOrders()` 按订单号合并：同号是一张单，行取并集（重叠区同一行只留一次，键是 `code|qty|amount`），
  字段谁读到用谁的。分数保留逻辑（`answerScore`）从 `scan` 挪进 `readPicture`，每段都一样。
  `ImageIO.read` 解不开的图**原样整张发**，不要因为切图失败让扫描挂掉。
  提示词改成平台中立（淘宝 / 天猫 / 京东 / 拼多多 / 抖音），答案多一个 `platform` 字段，
  核对表里显示成「平台 · 店铺」并带 `data-platform` 属性；**只有淘宝/天猫实测过**，别的平台等真截图再说。
- **模型会把“答案格式”当成答案（Step 91）**：一次真机跑出来 8 个「订单」，7 个的 lines 是模板
  `code\tname\tquantity\tamount`，真正那张单只读了一张。所以：`fieldsOfOneOrder` **要求 orderNo 非空**
  （它本来就是导入去重的键，空号的单子也不该进库）+ `isLineTemplate()` 挡模板行；
  `echoesTemplate()` 命中的回答当作“没读好”再发一次——**只看 `content`（`orderAnswerText`），不看 reasoning**，
  否则 thinking 模型每次都在思考里引用格式，扫描会从 20 秒变成 50 秒（踩过）。
  另外 **prompt 别再往长里写**：之前那条让模型反复权衡（店铺名带不带「天猫」、1.97 与 2.22 哪个是单价），
  最后把输出额度全用在思考上、`content` 空。现在是“当决策写在提示里 + 别权衡、别描述画面”
- **一张单两件商品只读出一件（Step 92）**：真机截图里第二张单有两件商品（3.20×2 与 4.00×2，实付 14.40），
  模型有时只答一件，于是「货款 6.40、运费 0」对不上实付 14.40 —— 而旧的 `checkOrderTotals` 会**把差额
  8.00 改写成运费**，等于把漏掉的商品藏起来。现在：① 只要任一单「货款 + 运费 ≠ 实付」就当作没读全，
  `scan` 自动再发一次（`OirOrders.totalsDisagree`）；② `checkOrderTotals` **只补空缺的运费，不再改写**
  对不上的运费，而是返回一句“实付 X，但明细 Y + 运费 Z 只有 W（差了 D），可能漏了一件商品，请核对”；
  ③ 核对表多了「实付」列，对不上的行标红「实付与明细对不上，请核对」。
  **实测**：这张两单截图连跑 4 次，第二单每次都是 2 行且货款 14.40 对得上；一单两件的行金额 = 行单价 × 数量
  （prompt 里写明了），单件的行金额 = 实付 − 运费
- **`"thinking":{"type":"disabled"}` 是识别质量的分水岭（Step 100）**：用户发来一张 9 张单的淘宝列表图，
  旧逻辑跑出来只有 1~4 张单、耗时 90~300 秒——**日志里看得很清楚：模型把输出额度全用在
  `reasoning_content` 上，`content` 是空串**（`finish_reason:"stop"`，不是 `length`），于是每次都得重发。
  现在 `askVision` 的请求体里带 `"thinking":{"type":"disabled"}`（读页面不是推理任务）：**同一张图 4 秒、9 张单全中**。
  兼容性是「试一次就好」：端点若不认这个字段回 400，`plainAnswerWorks` 置 false 并**去掉它重发一次**，
  之后本进程不再试。**别把这个开关删掉**，它就是 300 秒 → 4 秒的原因。
- **切段后要「收拾」重叠与汇总行（Step 100）**：`OirOrders.tidyOrder(order)` 在金额核对之前做两件事：
  ① 重叠区同一行只留一次——键是 `rowKey(code)|qty|amount`，`rowKey` 会去掉 `[交易快照]` 这类后缀
  （否则同一条会变两行、货款翻倍）；② 明细末尾多出的“汇总行”（金额等于实付或等于其余行合计）会被丢掉——
  **规则是“能对上的那一份赢”**：删掉某一行后 `其余行 + 运费 − 优惠` 能和实付对上（容差 0.06，页面自己会四舍五入）
  就删它。另外 `checkOrderTotals` 里**不许编造优惠**：货款 + 运费已经等于实付时，模型报的 `discount` 一律清零
  （它常把划线价当优惠，实测出现过 4.80）。
  仍然读不准的两处（页面只印 单价、模型把单价当行金额，例如那张单的 0.06/0.11/0.06）会留下红色提示“请核对”，
  **不要为了让提示消失而放宽判据**。
- **`verify-m48` 会清空识图配置**（密钥读不回来），所以它现在**开头先查 `data-configured`，是 Y 就 SKIP 跳过**，
  除非显式 `-Force`；跑这个巡检请指向测试实例，别在配好密钥的实例上跑
- **长得一样的两行可能是两件货（Step 103）**：一块面包板卖六种颜色，页面印六行，料号/数量/金额全一样，
  只有灰色规格行里写 `白色 / 蓝色 / 绿色`。所以**行身份 = 料号 + 数量 + 金额，但不能拿它去重**：
  - 拼段（`joinRows`）只把两段的行接起来，**不去重**；`tidyOrder` 里的 `withoutRepeatedRows` 只在
    “行的金额合计 > 实付”时一次删掉一个“重复最多的行”的最后一份，删到钱对上为止，对不上就原样还回去；
    没有实付金额时**一行都不删**（分不出复制品，宁可让人核对）；
  - 入库（`receiptFromOrder`）里同一个料号可以有好几行：单据的每一行**只能被认领一次**（`claimOne` +
    `Set<String> claimed`，行 id 是 `receiptId#lineSeq`），所以六行建六个批次、重跑同一张单是六次覆盖而不是十二行。
    改这附近时别再写成 `Map<code, line>`（踩过：六行合成一行、后面五次被 skip）
- **切段只在超长页做（Step 104/105/106）**：`SLICE_HEIGHT` 从 700 改成 **2400** —— 普通截图（四五个单）
  **一次读完**，因为淘宝页"块内空行"和"两块之间空行"都是 32~41 像素（实测），切点很容易落在块中间：
  一旦落在块中间，模型就把下段的商品挂到下一张单上——一张 2860×1576 的 4 单截图因此**整体错位一格、第 4 单丢失**。
  真要切时（> 2400）切点滑到空白行（`blankRowNear`，同样空的几行里取离理想切点最近的一行，
  `colourChanges` 每 4 个像素采样一次）。配套五道：
  - `repeatsAnotherOrder`（两张单明细与实付完全相同 → 重发，并在核对表里标“可能抄错了”）；
  - **一段里可能没印订单号**（一张单很高，单号只在第一段）：`orderListFrom(reply, partial=true)` 保留这些行，
    `giveTheRowsAnOrder` 把它们挂到上面最近的单号上（不保留就是“六行面包板只剩 2 行”）；
  - 行身份用 `bareCode`（`黄色（5个）` 与 `黄色` 算同一件）；`withoutRepeatedRows` 删重复行时
    **保留离实付最近的那个状态**，剩下的差距交给 `readingThatAddsUp`（模型凭空多出的行就是这一步丢的）；
  - `roundingSlack`（页面单价四舍五入到分，0.095 印成 0.10，两件 1.20 对 1.19 → 差一两分算对得上，
    `checkOrderTotals` 与 `totalsDisagree` 用同一个额度，别改回 0.005）；模型把划线价当优惠时
    （`0.09` 旁边就是 `0.10 ×2`），`tidyOrder` 会展试“不带优惠”的读法，对上就把优惠清零。
  - **数量口径**：`一件100只` / `（50只）` / 标题里的 `（5个）` / 标题末尾裸写的 `5只` 都算包装量
    （`IC测试板 5只` ×3 → 15）；但**套装 / 组合 / 套餐 算一件**（`实验板（4块组合套装）` ×1 → 1，用户明确要求的）。
  - **金额校验是双向的**：`totalsDisagree` 在“明细 + 运费 − 优惠”与实付**多或少**超过 `roundingSlack` 时都算没读好
    （Step 106 之前只看“少了”，所以“两行各 2.06”那种多读的回答不会重发）。
- **登录后回到原来那一页：用 OFBiz 自带的 `<after-login>` 钩子（Step 107）**：`controller.xml` 顶部的
  `<after-login><event path="…MfgLoginEvents" invoke="afterLogin"/></after-login>` 在登录成功后只跑一次，
  它把“要回到哪一页”定下来（存会话属性 `mfgLoginReturnTo`）；真正跳转是起始页 `main` 的 `backAfterLogin`
  （302）——**不要在 `<after-login>` 里 `sendRedirect`**，那时登录视图还没渲染。
  页面那边：`session.js` 的 `jsonOrLogin` 先请求 `rememberReturn?to=<本页地址>`（它存地址再 302 到登录页），
  因为 401 的是 AJAX 入口，地址栏里那个页面地址只有页面自己知道；`_PREVIOUS_REQUEST_` 只是兜底。
  **两个坑**：① `<after-login>` 的 event 必须是 `(HttpServletRequest, HttpServletResponse)`，
  签名不对会 `NoSuchMethodException`，而框架“忽略 after-login 的错误”，日志里才看得到；
  ② 会话被重启清掉时 `_LAST_VIEW_NAME_` / `_PREVIOUS_REQUEST_` 一并没了，所以页面自己存的那一份才是主路径。
  另外给页面 request-map 开了 `save-last-view="true"`（框架自带的“记住上一个视图”，写入 `_LAST_VIEW_NAME_`）。
- **`jsonStringField` 不能用正则（Step 86 踩坑）**：原来是
  `"name"\s*:\s*"((?:[^"\\]|\\.)*)"`，遇到 thinking 模型那种几千字符的 `content` 会
  **`StackOverflowError` in `Pattern$Loop.match`**（`OrderImage` 请求 23 秒后 200 + **空 body**，
  页面上就是“识别请求失败 / 识别不到”，日志里才有 `Request orderImage caused an error ...
  java.lang.StackOverflowError`）。现在是手写扫描（`indexOf` 找键 → 跳过空白 → `:` → 引号 →
  `closingQuote` 按转义找收尾引号），O(n)、无递归；单测 `readsALongAnswerWithoutBlowingTheStack` 覆盖 4000 段转义
- **`mfg-tests-all.bat`**：`mfg-tests.bat` 只编一个类（老脚本，`MfgServices.java` 已拆掉），所以别的类改坏（少 `import`、private 可见性）
  要等 `deploy-mfg.bat` 里的 `gradle jar` 才炸，已经两次因此部署失败；新脚本用 `@sources.txt` 编**全部源码**再跑测试。
  **javac 的 @argfile 把 `\` 当转义**，所以文件清单要用正斜杠（PowerShell 里 `-replace '\\','/'`）
- **PowerShell 变量名不区分大小写**：画 mock 订单图的脚本里 `$SHOP`/`$shop`、`$PAID`/`$paid` 是同一个变量，
  于是 `$SHOP + '：' + $shop` 画出来是“ShopA Digital： ShopA Digital”；全局标签用 `$L_SHOP` 这种前缀
- **退款/关闭的单列表（Step 85）**：新实体 `MfgRefundedOrder`（`orderNo` 主键 / `shop` / `note` / `recordedDate`），
  服务 `mfgRefundedOrderSave` / `Delete` / `List`；页面在「从淘宝订单建单并入库」下面一块（`#refundedBlock`，
  行上 `data-refunded-order`），可以手工登记、也能一键撤掉。**识图不再自动登记（Step 108）**：
  模型把「退货宝」「7天无理由退货」看成退款，自动登记就等于把一张好单永久拦住（开发库真出现过两条
  这种脏数据）；现在识别到退款只在**这一轮**不入库（`note` 写“显示已退款，这一次不入库；货确实到了就
  手工粘明细建单，确实退了就把它登记到「退款 / 关闭的单」里”），黑名单一律由人在页面上登记。
  `mfgReceiptFromOrder` 开头查这张单在不在列表里（`refundedOrderProblem`），在就拒绝，所以**手粘单也进不来**。
  **踩坑：在会失败（`return ServiceUtil.returnError`）的服务里写“记录”，必须另开事务**——
  `mfgReceiptFromOrder` 是 `use-transaction="true"`，错误返回会把同一事务里的写入一起回退，
  所以登记走 `dispatcher.runSync("mfgRefundedOrderSave", …, -1, true)`（`rememberRefundedOrderInNewTransaction`）。
  旧库要跑一次 `tools/refunded-order.sql`（停实例 → ij → 起），和 `part-code-100.sql` 一样；
  OFBiz 启动时会自己补上漏写的 `CREATED_TX_STAMP` 列（日志里能看见 `[addColumn]`）
- **退款 / 交易关闭的单都不入库，但两者不是一回事（Step 84/108/109）**：prompt 里有 `refunded` 与
  `closed` 两个字段——`refunded=Y` 只认「退款成功 / 已退款 / 退款中 / 退货退款」，
  `closed=Y` 认「交易关闭 / 已取消 / 交易失败」（**用户确认：交易关闭＝这笔交易没成交，通常是一直没付款**，
  货根本没发）；`退货宝` / `7天无理由退货` / `退换货` 是店铺政策、每行都印，两个字段都填 N。
  `isRefunded` / `isClosed` / `notToBookIn` 判断，`scan` 给两种不同的 note；页面 `leftOut(order)` 把两种行
  都标红（「已退款，不入库」/「交易关闭，不入库」）且**都不提交**，整张截图都是这两种时把「导入」按钮藏起来。
  **两种都不写黑名单**：读错一次只是这一轮不入库；`mfgReceiptFromOrder` 只对 `refunded=Y` 硬拒，
  `closed` 不拦——万一包裹真到了，手工粘明细就能入库。
  **19 位订单号可能少一位**（实测同一张图/不同图读出 `…500570` 与 `…00570`），而订单号是导入的幂等键，
  所以“重复导入是覆盖”只在两次读到的号相同时成立——这是已知局限，别拿它去放宽判据
- **整张到货单可以删（Step 111）**：`mfgPurchaseReceiptDelete`（IN `receiptId`，OUT `deletedReceipt`/`deletedLines`，
  `use-transaction="true"`）删单头 + 明细行，**批次/库存/流水一律不动**（单据只是“买了什么”的纸）；
  页面在详情（`receipts?receiptId=…`）右上，`confirm()` 里写清“只删单据”，删完 302 回列表并显示
  `parameters.deletedReceipt` 的绿色横幅。要冲库存请走「库存 → 流水」报废（那里留原因），
  **不要让删单去改库存**——那就把“单据”和“实物”两件事混在一起了
- **整张到货单是“作废”不是“删”（Step 112）**：`MfgPurchaseReceipt.statusId` = `MFG_RCPT_ACTIVE` / `MFG_RCPT_VOID`
  （老行为 null，一律当 ACTIVE）；作废时写 `voidedDate` / `voidedByUserLoginId` / `voidReason`。
  `mfgPurchaseReceiptVoid` / `mfgPurchaseReceiptRestore`（`use-transaction="true"`），**批次/库存/流水一律不动**
  （与 OFBiz 的 `ShipmentReceipt` 同理：那玩意儿连 statusId 都没有，撤销靠 Return + 反向流水；
  它那个 `deleteShipmentReceipt` 只是 entity-auto 的硬删，界面上没有任何入口）。
  连带四处要跟着看：① 列表默认只列 ACTIVE，`includeVoid=Y` 才把作废的也列出来（模板有开关，行上有 `data-receipt-status`）；
  ② 作废单的明细**算自由批次**（`freeLots` 里排掉只属于 ACTIVE 单的行），才能重挂到建对的单上；
  ③ `purchaseReceiptSave` / `purchaseReceiptLineSave` 对作废单直接拒（要改先恢复）；
  ④ `mfgReceiptFromOrder` 命中作废单时**复活它**（订单号还是幂等键，不能变成两张同号单），
  `mfgPurchaseFreightTrend` 与采购支出汇总都跳过作废单。
  **老的开发/生产库不用手工 ALTER**：OFBiz 启动时会把缺的列补上（日志里的 `[addColumn]`）。
- **淘宝导出的「订单数据」xlsx 可以整批导入（Step 110）**：到货单页上传 → `/mfg/control/orderExcel`
  （`MfgImportEvents.orderExcel`，multipart 字段 `file`，带 `ajax=Y` 回 JSON：`imported/lines/skipped/failed/notes`；
  不带就 302 回 `receipts?excelImported=…`）。解析全在 `MfgOrderExcel`：**xlsx 就是 zip + XML，没有 POI**，
  只读 `xl/sharedStrings.xml` 与第一个 `xl/worksheets/*.xml`，`t="s"` / `t="inlineStr"` 都支持，
  解析器关掉了外部实体（上传的东西只当数据）。
  **导出把订单级单元格只印在该单第一行，后面几行是空的**（合并单元格），所以要先**按列名**定位列、
  再**向下带值**、最后按订单号分组；`商品金额` 是**单价** → 行金额 = 单价 × 数量；
  `实付金额 − 运费 − 明细合计` 若为正数就是**整单优惠**（同 Step 95 口径），只记正数不记负数。
  到货日取 `订单提交时间`（用户确认：补历史最接近）；`交易关闭` / `超时未付款，订单已关闭` / `充值成功`
  的单跳过并在 `notes` 里说明；每张单一次 `runSync("mfgReceiptFromOrder", …, -1, true)`（`overwrite=Y`），
  订单号仍是幂等键，所以同一份文件导两次不会重复买料。**别改成一次性大批事务**：坏一单不该连累别的。
- **xlsx 也能拖进来 / Ctrl+V 粘贴（Step 114）**：`#excelBlock` 的脚本照截图那块（Step 67）的做法，
  把文件塞回 `#excelFile.files`（`new DataTransfer()`，老浏览器失败就用内部变量 `chosen`，提交时
  `data.set('file', chosen, chosen.name)` 兜底），所以**服务端一行没改**。两条边界：
  ① `document` 上的 paste 监听**只拿 workbook**（`.xlsx` / `spreadsheetml` / zip），截图留给上面的识别框——
  否则粘一张图会在这里弹“只认 xlsx”；文字粘贴一律不动（`#linesField` 还要用）；
  ② 拖进来的不是 xlsx 才报红（“截图请拖到上面的识别框”），拖对了一律只填文件、**不自动导入**，
  仍要点「导入 Excel」（导入会写单据，不该由一次拖放触发）。样式是 `#orderBlock.drop, #excelBlock.drop`。
- **滚到哪一块由 `jump.js` 算，别再用 `scrollIntoView({block:'center'})`（Step 115）**：
  贴图 / 贴 xlsx / 点单号跳详情三处都要“把那一行顶到导航条下面”，所以算法只有一份：
  `webapp/mfg/js/jump.js` 的 `window.jumpUnderNav(element, gap)`（导航高 + 14px 的偏移，已经在
  舒适区就**不动**页面，尾部按 `scrollHeight − innerHeight` 夹住）。装饰器里紧跟着 `session.js` 加载。
  **`block:'center'` 的坑**：截图核对表或“为什么没入库”表长了以后，`#orderBlock` / `#excelBlock` 比屏幕还高，
  居中会把**按钮那一行顶到屏幕外**（实测视口 395px、块 1832px 时按钮在 −700px）；
  现在锚的是 `#scanTools` / `#excelTools` 这两个 `<p>`，实测落点 68.7 / 68.8px（目标 nav 54.8 + 14）。
- **列表刷新后要把阅读位置按回去（Step 115）**：导入成功后两个块都会 `fetch(location.href)` 换掉
  **上面**的 `#receiptListBlock`（列表高度会从 3 行涨到 20 行，+1260px），于是下面那块整个往下滑。
  做法：换 innerHTML **之前**记 `anchorBefore = hint.getBoundingClientRect().top`，换完
  `window.scrollBy(0, hint.top - anchorBefore)`，再 `jumpUnderNav(hint)` 兜一次——
  浏览器自己的 scroll anchoring 有时只按到一半（实测停在 26px，被导航条压住），这一步把它拉回 69px。
  **别把这两步顺序颠倒**，也别指望浏览器每次都替你做。
- **服务重启后 AJAX 出口必须跳登录页（Step 101）**：会话过期时 OFBiz 对 `auth="true"` 的请求回
  **401 + 登录页 HTML**（实测 `orderImage` / `orderPeek` 都是 401，响应体里带 `USERNAME`），
  于是 `fetch(...).then(a => a.json())` 抛异常、页面只红一句「识别请求失败，再点一次」——再点也是同一个 401。
  现在 `webapp/mfg/js/session.js`（装饰器里在 `once.js` 之前加载）提供全局 `jsonOrLogin(answer)`：
  401/403、被 302 到 `login`、回来的不是 JSON 而是带 `USERNAME` / `forgotPassword` 的页面，三种都
  `location.replace('/mfg/control/login')` 并 `Promise.reject(new Error('login'))`；
  调用方写成 `.then(jsonOrLogin).then(...)`，`catch` 里先判 `problem.message === 'login'` 就直接 return
  （不要再显示“失败了”）。已接：到货单页的识别/批量导入、BOM 行保存（products.ftl）、
  销售订单行改数量（salesOrders.ftl）；到货单页的 `receiptSaveJson` / `receiptLineJson` / `orderPeek`
  失败会退回 `form.submit()`，普通 POST 本来就会落到登录页，不必改。
  **不要在模板里再写一份**，也不要改成 `answer.json()`；逻辑有 5 个用例的 node 测试
  （`%TEMP%\jup\js-check\session-test.js`，不联网也能跑）
- **`receipts.ftl` 里的 `orderForm` 脚本必须在 DOM 之后接**：那个 script 写在表单**前面**，
  `document.getElementById('orderForm')` 永远是 null，于是 Step 77 的“再次导入先问”和 Step 84 的退款守卫
  在浏览器里**都没生效**（服务端测试看不出来）。现在用 `DOMContentLoaded` 后再 `wireOrderForm()`；
  踩过：m47 的「没有错误框」断言被**常驻的** `class="error"` 横幅弄挂，所以退款块平时不带 `error` 类，
  只在显示时加
- **防连点（Step 83）**：`webapp/mfg/js/once.js`（装饰器 `</body>` 前加载，在 expand.js 之前）用捕获阶段的
  submit 监听给每张表单记 `data-last-action`，**同一个表单 1.2 秒内的第二次提交直接**
  `preventDefault + stopImmediatePropagation`（页面自己的 submit 处理器也就跑一次），同时把表单里的按钮加上
  `.busy`（`opacity .55` + `pointer-events: none`）；`[data-once]` 按钮（截图识别）与
  `data-toggle-lines` / `data-toggle-receipt` 链接走 0.6 秒的窗口——双击「3 ▸」以前会开了又关。
  `form.submit()` 不触发 submit 事件，但那些调用点（BOM 行/到货单/销售订单的 fetch 兜底）都只在
  **第一次提交之后**才跑，所以仍然只发一次；识别按钮在 fetch 期间自己 dim 到底（once.js 只挡双击，
  挡不住 3 秒后的第二下）。在测试实例上用 Playwright `page.dblclick` 验过：双击「建单并入库」只发 1 个 POST、
  只建 1 个批次；双击「4 道工序 ▸」展开后不会被关掉
- **列表行就地展开（Step 80）**：工单 / 产品 / 出货单 / 销售订单四页也学采购到货那样，点行上的「3 ▸」展开明细。
  共用 `webapp/mfg/js/expand.js`（装饰器里 `</body>` 前统一加载）：链接上写 `data-toggle-lines="<key>"`，
  明细行写 `data-lines="<key>"`，折叠靠 **CSS**（`tr[data-lines] { display: none }` + `.open`），
  所以 fetch 换回来的块天然是收起的，脚本不必初始化；点击是**委托在 document 上**的，因为 innerHTML 里的 `<script>` 不会执行。
  列表服务把明细放进**当前页每一行自己的 map**（`items` / `shortages` + `operations` / `snList` / `bomItems`），
  用 `rowsOf(result, key)` 取回 `putPage` 刚塞进去的那一页再补，别在分页前给全表算明细（20 条 × N 次查询）；
- **销售订单行就地改数量（Step 80）**：`salesOrderLineQty`（IN `salesOrderId`/`lineSeq`/`qty`）+ 只给脚本用的
  `/mfg/control/salesOrderLineJson`（`MfgSalesEvents.lineQtyJson`）。规则：数量 > 0、不能小于已出货、CLOSED/CANCELLED 拒改；
  预留不动（加量只是欠货变大，靠「预留」「排产」按钮去补）。页面成功后 `fetch(location.href)` 只换 `#orderListBlock` 的
  innerHTML，提示写在外面的 `#listHint`，并把之前展开的行重新点开；fetch 挂了退回 `form.submit()`。
  行上的输入框用 `form="soLine_<单号>_<行号>"` 绑到表外的隐藏表单（跟到货单行编辑器一个路子）。
  **巡检脚本里给 `salesOrderLineJson` 写数据一定要先读原值再改回**，而且**别拿列表页第一行当试验品**
  （第一页常常全是已关闭的单，改了会被拒，看着像功能没生效）
- **到货单头就地保存（Step 70）**：`receipts.ftl` 的 `#receiptSaveForm` 用委托的 `submit` 拦下，
  POST 到 `/mfg/control/receiptSaveJson`（事件 `MfgReceiptEvents.saveJson`，跑 `mfgPurchaseReceiptSave`，
  手写 `{"ok":…,"message":…}`，`<response type="none"/>`），结果写在 `#saveHint`（绿=成功、红=失败原因）；
  **fetch 挂了就 `form.submit()`** 回普通 POST，所以不丢数据。跟 Step 57 的 BOM 行保存一个路子
- **不刷新整页的保存（Step 57）**：BOM 行编辑器保留了普通表单提交（`/mfg/control/bomItemSave`，302 回本页），
  另外加了一个只给脚本用的 JSON 出口 `/mfg/control/bomItemSaveJson`（`MfgBomEvents.saveLine`，手写
  `{"ok":true,"message":…}`，`<response type="none"/>`）。页面底部一小段脚本用**委托的 `submit` 监听**接住
  这些表单，`new URLSearchParams(new FormData(form))` POST 过去，成功后 `fetch(location.href)` 取回页面、
  用 `DOMParser` 只把 `#bomBlock` 的 `innerHTML` 换掉——所以不用把行的 HTML 在 JS 里重写一遍，也就不会
  和服务端渲染的结果打架；`fetch` 不可用或失败时退回 `form.submit()`。要加新的“就地保存”照这个模式：
  块包一层 `id`、下拉/输入框不变、事件里跑服务再把结果写成 JSON
- **BOM 行就地编辑（Step 56）**：服务 `mfgBomItemSave`（`/mfg/control/bomItemSave`）一条龙：不给 `lineSeq`
  就新增（行号 `nextBomLineSeq`，型号没版本时 `currentOrNewBomVersion` 顺手建一个并设为当前版本）、
  给 `lineSeq` 就改、`delete=Y` 就删；用量必须 > 0，单价留空即清空（**先取 `currentBomVersionId` 再找行**，
  否则不带 `bomVersionId` 的表单会被当成新增，踩过）。模板：表格里每行一个「看不见的」
  `<form id="bomLine<n>">`（只有隐藏字段），单元格里的 input/select 用 HTML5 的 `form="bomLine<n>"` 绑定，
  所以整行可改又不嵌套表单；行上 `data-line-seq`、当前版本行 `data-current="Y"`、金额格 `data-amount`，
  巡检靠这三个属性断言（不碰中文）。**改了这个表以后 m13 / m32 / m42 / m44 的断言都要跟着看**
  （它们原本读的是只读单元格的文本）
- **屏幕里无条件调用的服务，OUT 漏一个就会在页面留下窟窿**：`mfgProductDetail` 没声明 `bomVersionId` 的 OUT，
  结果标题变成「当前 BOM（，9 行）」而且版本表里的「当前使用」永远不出现（`currentVersionId` 一直是空串）；
  模板里 `${x!'默认'}` 对**空串**不生效，要判 `?has_content`
- **BOM 导入也能选文件（Step 54）**：`/mfg/control/bomImport` 现在是 **Java 事件** `MfgImportEvents.bomImport`
  （`<response name="success" type="request-redirect" value="products">`，成功靠事件里 `request.setAttribute(productCode/importedCount/bomFormat)`，
  失败把消息放进 `errorMessageList` 再 `return "error"` 渲染 products 视图）——它只转成 `mfgBomImport` 的 context，
  解析/校验仍全在服务里。表单 `enctype="multipart/form-data"`，**选了文件就以文件为准**（同时粘了文本也忽略），
  字节按 UTF-8 解码、出现 `\uFFFD` 退回 GBK（Excel 另存的 CSV），上限 `MAX_BOM_BYTES` = 2 MB；
  URL 编码的表单（巡检 m42 走的就是这条）仍旧可用，因为 `parametersOf` 找不到 `multiPartMap` 时退回 `UtilHttp.getParameterMap`
- **`bomVersionId` 是 `id`（20 字符），型号编码也是 `id`（20）**：两者一样长，`型号-Vn` 直接拼会超
  （踩过：型号 `orpah-client-demo-bb` 导入 BOM 报 `A truncation error ... shrink VARCHAR
  'orpah-client-demo-bb-V1' to length 20`）。`formatBomVersionId` 现在**截短型号部分**（`orpah-client-demo-V1`），
  `freeBomVersionId` 撞到别的型号同名时再在版本号前加序号；`nextBomVersionNo` 改成用
  `formatBomVersionId` 反查而不是按前缀匹配（截短后前缀会随位数变）。`bomImport` 的数据库错误经
  `bomImportFailure` 把 truncation 翻成人话。巡检 m44 用 20 位型号编码跑一遍
- **BOM 导入的格式层（Step 52）**：`BomFormat` 枚举（`MFG` / `FRITZING`）+ `detectBomFormat()` + `parseBom(csv, format)`
  分发；`splitCsvLine(line, separator)` 支持任意分隔符（逗号仍兼收 Tab）。
  Fritzing 导出是「`Label` 段一件一行 + `Amount` 段给数量」，解析成 `Map<料号, 行>` 后合并：
  **用量优先取 `Amount`（没有就数 `Label` 行数）**，位号用 `Label` 拼成 `J1,J3`，
  料号取 `part number`，为空时退化用名称（大写）。表头行按首列 `Label`/`Amount` 跳过。
  **料号长度在 `bomImport` 里统一校验 ≤ 20**（`componentCode` 是 `id` 类型），否则 Derby 报字段超长。
  加新格式（嘉立创/KiCad）：加枚举 + 识别 + 返回六列的解析方法 + `parseBom` 里分发 + 页面 `<option>`。
- **角色权限（Step 51）**：权限点 `MFG_VIEW` / `MFG_PRODUCTION` / `MFG_STOCK` / `MFG_ENG` / `MFG_SALES` / `MFG_COST` /
  `MFG_ADMIN`，角色组 `MFG_BOSS` / `MFG_FOREMAN` / `MFG_WAREHOUSE` / `MFG_ENGINEER` / `MFG_SALES`（种子文件里建组 + 授权，
  每组都带 `OFBTOOLS_VIEW`；**不要**给框架组如 `FULLADMIN` 授权，新库没有它）。
  **写服务开头一律 `permissionProblem(dctx, context, PERM_X)`**（返回中文错误 → 页面上红框），
  `can()` 里 `MFG_ADMIN` 与 OFBiz 管理员（`PARTYMGR_UPDATE`）兜底，所以演示库/新库的 admin 都通；
  **成本是「软拦截」**：`mfgProductCost` / `mfgWorkOrderCost` 没有 `MFG_COST` 时返回 `denied=Y`（不报错），
  模板用 `<#if costDenied>` 把成本块/单价列/外协费金额换成提示；质量指标整页要 `MFG_COST`；
  导航由装饰器调 `mfgPermissions` 按区域隐藏；**内部直接调用（`workOrderCreate`→`reserveMaterial`、
  `salesOrderPlan`→`workOrderCreate`、`workOrderComplete`→`workOrderCost`）必须把 `userLogin` 传进子 context**，
  否则子服务一律「请先登录」（踩过：完工单价变 0；学习曲线 `learningCurveQuoteToProject` 调 MES 也要带 userLogin）
- **屏幕里调的服务要显式传 `userLogin`**：`auto-field-map="false"` 时只有 `field-map` 里的东西进 context，
  `mfgProductCost` / `mfgWorkOrderCost` / `mfgQualityReport` / `mfgDashboard` 都因此加了一行
  `<field-map field-name="userLogin" from-field="userLogin"/>`（不加 → 成本显示成「无权查看」、质量页 500）
- **用户账号页（Step 50）**：`/mfg/control/users` 是插件自己的账号维护（不用 OFBiz 原生的 Party Manager）。
  服务 `mfgUserList`（清单 + 可选组 + `canManage`）、`mfgUserSave`（建/改）、`mfgUserResetPassword`（回到 `ofbiz`）；
  **连续输错密码会被框架锁号**：`security.properties` 的 `max.failed.logins`（默认 3）次错密码就写
  `disabledDateTime` 把账号停掉，`login.disable.minutes`（默认 30）分钟后自动恢复；`mfgUserSave` 传
  `enabled=Y` 时直接清 `disabledDateTime`/`disabledBy`/`successiveFailedLogins`，所以「启用」就是解锁。
  **巡检脚本别对生产用 `admin`/`ofbiz`**：用户改过密码后每跑一次就多一次失败，跑三遍就把号锁了（踩过）
  服务 `mfgUserList`（清单 + 可选组 + `canManage`）、`mfgUserSave`（建/改）、`mfgUserResetPassword`（回到 `ofbiz`）；
  建账号**调 OFBiz 的 `createPersonAndUserLogin`**（内部以 `system` 身份跑，绕开 `PARTYMGR_CREATE`，密码哈希由框架做），
  再直接写 `UserLoginSecurityGroup`；**一个账号只一个组**，换组就把旧行 `thruDate` 置为当前时间；
  **能管账号的判定跟 OFBiz 一致**：`Security.hasEntityPermission("PARTYMGR", "_UPDATE", userLogin)`（含 `_ADMIN` 兜底），
  所以开发库（admin 在 `FULLADMIN`）和全新库（admin 在 `SUPER`）都成立——**别写死 `SUPER`**（踩过：dev 直接 403/拒绝）；
  防锁死：不能停用自己、不能改自己的安全组；下拉只列有 `OFBTOOLS_VIEW` / `MFG_*` / `LEARNINGCURVE_*` 的组并默认 `SUPER`；
  改密码只走「重置为 `ofbiz`」，真正的改密还是门禁那句；自己改需要 `PARTYMGR_UPDATE`，`updatePassword` 对管理员会跳过旧密码校验
- **屏幕里用 `auth="true"` 的服务必须 `auto-field-map="true"`**：`auto-field-map="false"` 只传显式 `field-map`，
  上下文里的 `userLogin` 不会进服务 → `ServiceAuthException: User authorization is required`（整页 500，
  HTTP 200 但内容是错误页）；`mfgUserList` 就这么踩过，改成 `auto-field-map="true"` 才好
- **BOM 版本化**：`MfgBomVersion`（`型号-Vn`，DRAFT/RELEASED/OBSOLETE，`basisVersionId`、`ecoId`）+ `MfgBomVersionItem`；
  `MfgProduct.currentBomVersionId` 指向在用版本；启用新版本会把上一个 RELEASED 转 OBSOLETE；
  工单创建时把版本冻结到 `MfgWorkOrder.bomVersionId`，齐套/发料按工单的版本算。
  旧单表 `MfgBomItem` 行在首次读取时冻结为 `-V1`（幂等），表保留但不再使用
- **软件开发阶段阶梯挂在型号上（Step 267 改的口径）**：`MFG_STAGE_CONCEPT → DESIGN → PROTOTYPE → TRIAL → MASS`，
  数据在 `MfgProduct.devStageId` + `MfgProductStageReview`（主键 `productCode` + `stageId`，五个阶段的结论/评审人/日期）；
  服务 `mfgProductStageSave`（页面「产品与 BOM」的 `id="stages"`，表单 POST `/mfg/control/productStageSave`），
  PASS/CONDITIONAL **只前进不后退**，到 MASS 时写 `actualLaunchDate` 并置 `MFG_DEV_DONE`。
  **项目不再有自己的阶段**：`MfgDevProject.stageId` 只剩历史值，页面不显示也不写；项目只管 `trackId` + 路线图步骤，
  详情页的「阶段」一行读的是所关联型号的 `devStageId`（`data-product-stage`），没关联型号就写「未关联型号，阶段在产品上维护」。
  `mfgDevStageSave` / `MfgDevStageReview` 保留为兼容入口，页面已不再调用。
  **项目怎么挂到型号上（Step 268）**：两个字段——`productCode`（哪个型号）与 `stageId`（在做产品的哪一步）。
  `MfgDevProject.stageId` 不是自己的一套评审，而是**指向型号那道阶段评审的指针**：立项表单里叫「在做哪一步」，
  取值为 `MFG_STAGE_*`，新建项目不给就取型号当前的 `devStageId`（`MfgDevServices.stageOfModel`），再没有就概念。
  项目列表多一列「在做哪一步」，详情页两行：`data-project-stage`（本项目在做哪一步，可以改）与
  `data-product-stage`（型号当前阶段，只读，点进产品页）。
  **为什么搬**（用户原话：“产品有概念 / 设计 / 打样 / 试产 / 量产这些步骤，所以去掉『仅阶段管理』，
  产品就是仅阶段管理的；产品管理的内容和功能应挪到『产品与 BOM』页”）：三个月前把阶段评审放在项目上，
  于是同一个板子的 PCB / 固件 / 外壳三个项目各有一套评审、互相打架，“这个产品到哪一步了”没有唯一答案。
  现在**产品是那一件东西走到哪一步，项目是这件事怎么做的**；项目只挑路线图（PCB / 固件 / 外壳）。
  **连带改的几处别漏**：① `dev.ftl` 立项表单里删掉「阶段」下拉（`stageId` 不提交，服务端保留默认/历史值）、
  「线路」改叫「路线图」且空值不再显示「仅阶段管理」（`trackLabel('')` = 未选路线图）；
  ② 项目列表删掉「阶段」「评审」两列，路线图格子链到 `#steps`；③ 项目详情「阶段」只读，
  型号是链接，点进去就是产品页的 `#stages`；④ 产品页多一列「阶段评审」（`已通过 N / 已评审 M`）
  与 `id="stages"` 的评审表 + 登记表单；⑤ **新建型号默认 `devStageId = DEV_STAGES[0]`（概念）**，
  否则新产品的评审表既没有高亮行、标题也不显示当前阶段；
  ⑥ **`productSave` 现在以库里那一行为底再写**（原来每次都 `makeValue` 新建再 `store`，
  会把 `currentBomVersionId` / `standardHoursSource` / `devStageId` 一起写成 null——保存一次产品表单就丢当前 BOM 版本）。
  `MfgProductStageReview` 由 OFBiz 启动时自己建表，不用跑手工 SQL；老的**项目级** `MfgDevStageReview` 行没有搬过来
  （产品当前阶段从 `MfgProduct.devStageId` 起算，历史评审在产品页显示「未评审」）。
  巡检：`verify-m13.ps1` 改成 54 项（产品页五个阶段的评审 + 登记表单、项目页只读阶段与「在做哪一步」、列表有阶段列）。
- **产品页的甘特图（Step 268）**：用户要“产品中能列表展示产品与项目的关系，最好是甘特图”。产品页新增
  `id="projects"` 一块：**按阶段分块**——每个阶段先它自己的评审行（计划评审日 → 实际评审日，没评审的画到今天），
  紧跟**该阶段的项目行**（`createdStamp` → 实际上市日，否则计划上市日，否则今天），再下一个阶段；
  阶段不在阶梯上的项目排在最末尾（不能丢）。整张图共用一条按月的时间轴，黄竖线是今天；
  项目行的名字缩进一格、左边一道青色竖线，表示它从属于上面那个阶段（不再靠一列「阶段」说明）。
  下面是 `id="productProjects"` 表，**按阶段分组**（概念→量产，没有阶段的最后一组）。
  数据在 `mfgProductDetail` 的 `projects` / `stageGroups` / `gantt` 三个 OUT 里：
  `projectsOf`（只读单表，不做闭包查询）、`projectsByStage`、`ganttOf(reviews, projects, today)`
  （由 `spanOf(kind, source, today)` 算出每根条的起止）。
  **位置、宽高全部由 Java 算成百分比字符串**（`percent()` 用 `Locale.ROOT`）：模板里再算会被页面 locale
  写成 `12,5`，样式就废了。`empty` 为真（一条日期都没有）时模板给一句提示，不画空轴。
  条的**日期文字写在条外**（`.gantt-tag`），因为轨道宽度是窗口的百分比、算不出像素；
  条够宽（≥ 22%）才写进条里（`labelInside`）；靠右边缘时标签翻到条的左边（`tagSide = before`），
  否则会跑出窗口。颜色（用户定的，按红黄牌 / 交通灯那套）：评审 `done` 通过=绿、`conditional` 有条件通过=黄、
  `fail` 不通过=红、`plan` 待评审=灰、`none` 未排期=**空心灰框**（`.gantt-kind.none` 只描边不填色）；
  项目 `live` 进行中=蓝、`launched` 已量产=紫（`#c586c0`）、`cancelled` 已取消=红 + 名字前一个红叉（`.gantt-cross`）、
  `hold` 暂停=灰；图下面是**两条**图例（评审结论一行、项目状态一行，各带 `legend-label`），换颜色时这几处一起改；
  **每行左边那个「评审」标签（`.gantt-kind`）也带上同一行的 `tone` 类**，颜色跟该行条的结论一致；
  标题上方一行 `p.gantt-product`（`data-gantt-product`）写明这张图是哪个产品，**与 h2 同字号且 `margin-top: 0`
  坐在那条分隔线上**；同一行里还有上代产品（`data-gantt-previous`）与升级替代（`data-gantt-successors`）的链接；
  行上还有 `data-gantt-tone` 给巡检断言；
  **前代/替代只存一个字段** `MfgProduct.previousProductCode`（旧库不需要手工加列，启动时自动补），
  反过来“谁替代了我”用 `successorsOf(delegator, productCode)` 查同表里指向自己的行；
  `productSave` 把 `previousProductCode` 为空串当成“清掉”，等于自己时报错；
  单测 `drawsTheGatesAndTheProjectsOnOneMonthAxis` / `keepsAProjectWithoutDatesAndSaysSo` /
  `groupsTheProjectsByTheStageTheyWorkOn` 钉住窗囗取整到月、条的位置、标签内外与分组顺序。
  **顺手修的真 bug**：`resultId` 原来是 `id`（VARCHAR(20)），而 `MFG_REVIEW_CONDITIONAL` 有 22 个字符——
  选「有条件通过」一律报 `A truncation error ... shrink VARCHAR 'MFG_REVIEW_CONDITIONAL' to length 20`
  （老的 `MfgDevStageReview` 同字段也一样，只是以前只试过 PASS）。现在两张表都是 `name`（100），
  旧库要跑 `tools/product-stage-review-result.sql`（停实例 → ij → 起，三套都跑过了；
  脚本 `%TEMP%\jup\apply-gate-result.ps1 -instance … -stopScript … -deployScript …`）。
  验法：`%TEMP%\jup\check-gantt4.ps1` （dev/https 与 test/http 都能跑：自建两个型号、前代指向后一个 →
  查 9 行（5 个评审 + 4 个项目）、四个项目状态各一行（`live` / `hold` / `launched` / `cancelled`）、
  红叉只有 cancelled 那一行、五个未排期阶段是**空心**标签（`class="gantt-kind none"` 且不填色）、
  两条图例（含「项目状态」）、父型号页的 `data-gantt-successors` 链接、css 里的 `.gantt-kind.none{background: transparent}`）；
  旧的 `check-gantt.ps1` 只管基本几何（5 个评审行、2 个项目行、月标签、今天线、条位置、项目页两行阶段）。
  `check-prod-237.ps1` 现在 **26 项**（多比 `products.ftl` 与 `css/mfg.css`），`verify-m13.ps1` **54 项**、
  `smoke-dev-pages.ps1` **28 项**、单测 **267**。
- **产品页与项目页顶部的看板（Step 272）**：两个列表页顶上各一排 `.cards`（与软件项目 / 库存看板同一套样式，
  没有新增 CSS），数字由服务端算：`MfgProductServices.productSummary(models, productsWithProjects)`、
  `MfgDevServices.projectSummary(statusIds, productCodes, openIssues, openEcos)`，两个都是**纯函数**（单测钉住）。
  **口径**：产品页 = 型号数 / 已量产（`devStageId` 是 `DEV_STAGES` 的最后一个）/ 还没有 BOM
  （`currentBomVersionId` 为空）/ 没有开发项目 / 阶段评审通过·已评审 / 还待评审（型号数 × 5 − 已评审）；
  项目页 = 项目数 / 进行中 / 暂停 / 已量产 / 已取消（**`statusId` 为空按进行中算**，列表也是这么读的）/
  未关联型号 / 未结问题·未结变更。
  **卡片统计的是全部记录**，不跟翻页、搜索、状态筛走（回答“现在有多少活、哪里卡住”）；
  计数用批量查询：产品页一条 `MfgDevProject.select("productCode")` 拿到“哪些型号有项目”，
  项目页 `openIssuesByProject` / `openEcosByProject` 各**一条**查询按项目归组（别在行循环里查）。
  巡检照 `data-summary="products|dev"` 与每张卡片的 `data-card="modelCount|…"` 断言，不碰中文。
  服务描述符要为 `summary` 加 `java.util.Map` 的 OUT，否则框架把它静默丢掉（老问题）。
  **卡片上的几个数字是到列表的链接**（`data-card-link`）：还没有 BOM → `products?bom=N`、
  没有开发项目 → `products?project=N`、未关联型号 → `dev?noModel=Y`、未结问题 → `dev?openIssue=Y`、
  未结变更 → `eco?statusId=OPEN`。为此三张列表加了筛选：`mfgProductList` 的 `bom` / `project`、
  `mfgDevProjectList` 的 `noModel` / `openIssue`、`mfgDevEcoList` 把 `statusId=OPEN` 当成“草稿 + 已批准”
  （`MfgDevServices.OPEN_STATUS`，不是存下来的状态）；两个列表页的 `<@pg.pager>` query 也要拼上这些参数。
  **新参数三处都要加：服务里读、描述符声明 IN/OUT、屏幕 `<field-map>` 传**——这次漏了 OUT 与 field-map 各一次，
  表现是“筛不动 / 筛选框不回显”，但**页面不报错**（跟前几条同一个坑，别再踩）。
- **项目超期报警（Step 274）**：判定只有一份，`MfgDevServices.overdueOf(today, 计划上市日, 实际上市日, 状态, 当前步骤, 当前步骤计划日)`
  ——取两个日子里过得比较久的那个（计划上市日已过 / 当前步骤计划日已过），**已上市与已取消回答 0**；
  结果挂在每行项目上（`overdueDays` / `overdueReason`），所以卡片、列表列、详情行、告警用的是同一个数。
  `devProjectList` 因此改成**先把每个项目都映射一遍再筛**（`projectSummary(rows)` 也从行的 `overdueDays` 数，
  不再用那两条按项目归组的批量查询——那两个方法已删）。列表新增「超期」列（`data-project-overdue`）、
  卡片「超期」→ `dev?overdue=Y`、筛选下拉「进度 = 已超期」。
  **看板告警**：`mfgAlerts` 多一种 `MFG_ALERT_DEV`（>3 天 ERROR、1~3 天 WARN），外加一条
  「立项 `DEV_STALL_DAYS`(10) 天一步没完成」的 WARN；`buildAlerts` 里 `addDevAlerts` 用**一条**
  `MfgDevTrackStep` 查询把步骤按项目归组（看板 60 秒自刷新，别按项目循环查）。
  告警里的步骤名是 `MfgReportServices.stepNameOf`（Java 里一份，模板里一份 `stepLabel`）——**加新步骤两处都要改**。
  `alerts()` 的 `claimCount` 原来是“总数 − 欠料”，加了项目告警后会算错，已改成按 typeId 分类计数并补 `devCount`。
  验法：`%TEMP%\jup\check-overdue2.ps1`（12 项，打测试实例：建一个计划上市日在过去的项目 → 卡片 +1、
  列表显示 `33 天` 且 `title` 带原因、`dev?overdue=Y` 只剩它、看板出现「项目超期」并链到该项目 →
  最后把它改成未来日期，确认不再算超期）。**脚本必须只写 ASCII 并注意两点**：PS 5.1 按 ANSI 读无 BOM 的 `.ps1`，
  中文断言会直接把脚本解析坏；从服务来的中文在页面上是**小写**十六进制实体（`&#x8ba1;`），模板里的字面量不是。
- **工期预估（Step 276）**：项目详情里一块「工期预估（学习曲线）」，数据在 `mfgDevProjectDetail` 的 OUT `estimate`。
  三个纯函数：`stepDays(catalog, 立项日, Map<stepId, 完成日>)`（上一步完成日 → 这一步，第一步从立项日）、
  `durationOf(catalog, history, doneHere, today, 计划上市日)`（Wright 拟合 + 按中位占比摊到各步 + 剩余天数与完工日）、
  `estimateOf(delegator, project, catalog, steps)`（挑样本：**同路线图、走完全部步骤、未取消**，按最后一步完成日排队）。
  **样本 < `MIN_ESTIMATE_SAMPLES`(3) 就不出数**，只回一句“还差几个”；斜率夹在 −2..1、总工期夹在 1..`MAX_ESTIMATE_DAYS`(3650)。
  两件容易踩的：
  ① **测试数据必须落在曲线上**：`T(k)=T1·k^b` 是 k 的幂函数，不是指数函数——用过 100/90/81 那种等比数列去断言，
  最小二乘会给出 −0.1875 而不是 log2(0.9) 的 −0.152（单测里现在用 `100·k^b` 生成数据）；
  ② **模板里别放空键**：`answer.put("message", null)` 之后 `est.message??` 是 **true**（键存在、值为 null），
  页面会走错分支——所以成功时不放 `message`、没计划上市日时不放 `deltaDays`；
  日期从 Java 出去时转成 `java.sql.Date`（`LocalDate` 给 FreeMarker 的 `?string("yyyy-MM-dd")` 不一定好使）。
  验法：`%TEMP%\jup\check-estimate.ps1`（10 项：建 3 个走完的 PCB 项目 + 1 个被测项目 → 卡片 3 个样本、
  学习率、总工期、预计完工日、5 行分摊表、与计划上市日的差值；`-keep` 留数据好看页面，最后把 4 个项目都取消，
  再确认页面回到「样本不足」）。
- **项目状态在立项表单里可改，和型号阶段互不代签（Step 277）**：详情页的「立项 / 修改项目」表单多了
  `<select name="statusId" data-project-status>`（进行中 / 暂停 / 已量产 / 已取消），`mfgDevProjectSave` 一直支持
  `statusId`，这次补的是**实际上市日的连带**：
  - 改成 `MFG_DEV_DONE` 而表单没带 `actualLaunchDate` 时写今天；改成其它状态时清掉（不写 `null` 的话超期判断与
    甘特图会一直当它已完工）；
  - **标已量产不推动型号的 `devStageId`**：阶段只能由产品页的阶段评审推进（评审是板子过没过关的签字，
    项目状态是这件事做完了没有）。两边不一致时详情页进度行下面给一条黄色提示：
    `[data-stage-gap="status-ahead"]`（项目已量产、型号没到量产 → 链到 `products?productCode=…#stages`）与
    `[data-stage-gap="gate-ahead"]`（型号在量产、项目还不是已量产 → 让人去改状态）。
  - **FreeMarker 的 `!` 优先级**：`project.statusId!'' == 'MFG_DEV_DONE'` 会解析成 `project.statusId!('' == '…')`，
    整段选项文字变成 FTL 栈（页面上一排红的模板报错），必须写 `((project.statusId)!'') == '…'`。
  - 验法（测试实例，Playwright）：详情页读四个选项 → 选「已量产」保存 → `实际上市：<今天>` +
    `data-stage-gap="status-ahead"`；再选回「进行中」保存 → `实际上市：-`、提示消失。
    `gate-ahead` 用「新建一个 `devStageId=量产` 的型号 + 给它立个项目」验（`DEV-261103-38` 就是这样建的）。
- **工期预估样本不够时改用每一步的中位数（Step 278）**：以前同类完工项目 < `MIN_ESTIMATE_SAMPLES`(3)
  就只显示「还差几个」，开发库上几乎天天是这句。现在 `durationOf` 多了一个 `byMedians` 兜底：
  `medianByStep(catalog, partial)` 按**走过这一歩的项目**取每步实际天数的中位数（`estimateOf` 新收集的
  `partial` 只要求项目完成过**至少一步**，不再要求走完整条路线图），一步都没人做过的步按“各步中位数的中位数”
  （典型步长）算，下限 1 天；答案带 `mode=MEDIAN` + 一句黄条 note，**不编学习率**（这种模式没有 `rate` / `slope`，
  模板用 `<#if est.rate??>` 把学习率卡片整个省掉）。走满 3 个整路线图项目的仍是 `mode=CURVE`，行为不变。
  **旧的 5 参 `durationOf(catalog, history, doneHere, today, planned)` 保留了**（内部按空 `partial` 转发），
  所以单测不用重写；`saysSoWhenThereIsNothingToFitYet` 的断言从“消息里有 2”改成 `assertNotNull(message)`
  （现在这句话只在一条同类项目都没有时才出）。
  验法（测试实例，Playwright）：建 3 个固件路线图项目、只做前两步（8/28、12/22、10/25 天）→ 被测项目显示
  `mode=MEDIAN`、每步 10 / 15 / 12.5（第三步没人做过，按典型步长 12.5）、总工期 38 天、完工 2026-12-11；
  把那三个项目的第三步也置为已完成 → 变成 `mode=CURVE`（学习率 117.9%、斜率 0.237）；再把第三步改回进行中 →
  回到 `MEDIAN`。**要造“有天数”的样例数据只能把完成日填到今天之后**：`stepDays` 从 `createdStamp` 算起，
  填过去的日期会被 `max(0, …)` 夹成 0 天（页面于是整块都是“每步按下限 1 天算”）。
  回归：单测 **274**（新增 `fallsBackToTheMedianOfEachStepWhenTheCurveCannotBeFitted` /
  `chargesAStepNobodyWalkedAtTheTypicalStepOfTheRoute`）、`verify-m13` 54/54、`smoke-dev-pages` 28/28、
  `check-prod-237` 27/27。
- **步骤问题清单**：`MfgDevStepIssue`（`issueId` = `ISSUE-yyMMdd-NN`，`projectCode` + 可选 `stepId`），
  三态 `MFG_ISSUE_OPEN/DOING/CLOSED`、三档严重度 `LOW/MEDIUM/HIGH`；服务 `mfgDevStepIssueSave/List/Status`，
  页面在开发项目页（`id="issueTable"`，锚点 `#issues`），项目列表与步骤表各显示一个未结数（`openIssueCount`）；
  步骤必须属于项目的线路（`projectOfStep`），关闭时写 `closedDate`、重开清空；列表按「未结 → 严重 → 最新」排序
- **良率/工时趋势报表**：`mfgTrendReport` 按 `MfgReport.reportDate` 分桶（`periodKey`：日/ISO 周/月），
  纯函数 `yieldRate` / `hoursPerUnit`（分母 0 记 0，页面显示「—」）；页面 `/mfg/control/reports`
  带 `id="trendTable"`，两份 CSV 走 `MfgExportEvents.yieldCsv/hoursCsv`（同一服务、同一份数字）；
  单台工时可以拿去与学习曲线的实测点对照
- **库存：流水 + 重算（照 OFBiz 的做法）**：`MfgInventoryDetail`（`lotId`+`seqId` 主键、`quantityDiff` 带符号、
  `movementTypeId` = RECEIPT/ISSUE/RETURN/SCRAP/COUNT/ADJUST/RESERVE/RELEASE）**只增不改**；
  `MfgMaterialLot.onHandQty` / `reservedQty` / `availableQty` 永远由 `recalcLotStock()` 用流水 SUM 覆盖写回，不做加减；
  **预留也是流水**：RESERVE/RELEASE 写 `reservedDiff`（±qty），`quantityDiff` 恒为 0，所以在库不动、可发量变；
  `availableOf(onHand, reserved, inspect)`：`MFG_IQC_FAIL` 的批次为 0，否则 `max(0, onHand − reserved)`；
  `ensureLotLedger()` 给旧批次补到货 + 历史发料（幂等），页面/汇总/告警里第一次访问时顺手补；
  发料（`issueSave`）与通用流水（`inventoryMove`）都先校验「不超过该批次可用量」，超了报 “Only X left in lot”；
  **自己的预留不算抢占**：校验用 `available + 本工单在该批次上的预留`，发完再 `releaseReservation` 掉相应数量（`kittingLines` 用局部 `reservedMap`）；
  盘点写 `MfgStockCount` + 一条 COUNT 流水，**不直接改数**；安全库存 `MfgStockSetting.minimumStock` 低于时进 `addStockAlerts`（料号为 refId）
- **工单自动预留**：`workOrderCreate` 建完单就调 `reserveMaterial`（服务 `mfgWorkOrderReserve`）——按批次先后（FIFO）在可发量里挑，
  一次能占多少占多少（`min(欠料, 该批次可发)`），写一条 `MFG_MOVE_RESERVE`；`mfgWorkOrderRelease` 把该工单的预留整体释放（反向 RESERVE–RELEASE 之和）；
  齐套欠料改为 `max(0, 需求 − 已发 − 已预留)`，所以“开工单不占料”会让两张工单都以为料是自己的；
  IT 里库存/预留那几项要用**每次唯一的料号与型号**（否则结存会在多次运行之间累计）
- **成品库存（Step 42，与元件共用批次表）**：`MfgMaterialLot.lotKindId` = `MFG_LOT_COMPONENT`（空值等同）/ `MFG_LOT_PRODUCT`，
  成品批次 `lotId = FG-<工单号>`、`componentCode` = 型号、`workOrderId` 记来源工单、`unitPrice` = 成品单位成本；
  `mfgWorkOrderComplete` 按「已报工良品数 − 已入库量」补 `MFG_MOVE_RECEIPT`（幂等），成本 = `workOrderCost().actualTotal ÷ 良品数`，
  同时把工单置 `MFG_COMPLETED`、SN 置 `MFG_COMPLETED`（**此前 SN 永远停在 IN_PROGRESS**）；
  `deliverySave` 只收 `MFG_COMPLETED` 的 SN，按工单分组从 `FG-<工单号>` 扣 `MFG_MOVE_ISSUE`（`referenceNo` = 出货单号），不够则拒；
  `mfgProductStock` 按型号汇总成品；**所有元件视角都要排除成品批次**（`isProductLot` / `componentLots`：结存、安全库存告警、BOM 预留、来料检验、发料），
  `mfgLotList` 默认只看元件，盘点用 `kind=ALL`
- **销售订单两级预留（Step 43）**：`MfgSalesOrder`（`SO-yyMMdd-NN`，OPEN/PLANNED/SHIPPED/CLOSED/CANCELLED）+ `MfgSalesOrderItem`（`lineSeq` 主键之一，带 `shippedQty`、`workOrderId`、`lineDueDate`）；
  预留向 `MfgInventoryDetail` 多写两列 `salesOrderId` + `salesOrderItemSeq`，所以“订单预留”和“工单预留”是同一张流水表；
  行欠货 `max(0, qty − 已预留 − 已出货)`，`salesOrderPlan` 只为 `欠货 − 在制余量` 开工单（已有工单就加量），完工入库时自动把新成品锁回同行；
  **出货校验看“可发 = 已预留 + 欠货”**，并且 `deliverySave` 校验成品批次可用量时要加回“本订单在该批次上的预留”，否则自己的预留会把自己拦住；
  出货核销 = 行 `shippedQty += n` + 释放同等预留，所有行出完才转 `MFG_SO_SHIPPED`
- **库位与移库（Step 44）**：`MfgStockLocation`（`locationId` = 货架编码，类型 WAREHOUSE/ZONE/BIN，`parentLocationId` 可空）；
  **库位记在流水上**（`MfgInventoryDetail.locationId`），所以“某库位有多少”= 汇总该批次在该库位的流水，批次总量仍是所有库位之和；
  移库 `mfgStockTransfer` 写一对 `MFG_MOVE_TRANSFER`（源 $-qty$ / 目标 $+qty$，同一 `referenceNo` = `TR-yyMMdd-NN`），先校验来源库位余额；
  `locationId` 为空的旧流水归「未分配库位」，可作为来源移出；预留仍然只到批次层（不按库位拆），文档里要说清楚
- **外协费按单分摊（Step 45）**：`MfgOutsourceFee`（`workOrderId` + `seqId` 主键，`feeTypeId` = SMT/TOOLING/ASSEMBLY/TEST/OTHER，`basisId` = PER_UNIT / PER_POINT / LUMP，`rate` `qty` `amount`）；
  金额纯函数 `outsourceAmount(basis, rate, qty, qtyOk, plannedQty)`（按台数量留空取良品数、再取计划数）、`outsourcePerUnit(amount, qtyOk, plannedQty)`；
  `MfgWorkOrder.outsourceAmount` 降为**明细合计的缓存**（`storeOutsourceTotal` 写回），
  所以 `mfgWorkOrderOutsourceSave`（整单直填）在**已有明细时必须报错**，否则两套数字会打架；成本块 `outsourcePerUnit` 直接拿来展示单台分摊
- **`LOT-yyMMdd-NN` 的序号不一定是两位**：同一天超过 99 个批次后会变成 3 位，巡检脚本里的正则是 `LOT-[0-9]{6}-[0-9]+`（踩过：写成 `{2}` 会截断成别的批次并写到错的批次上）
- **所有 `XX-yyMMdd-NN` 编号都会越过 99**（`DEV-` / `ECO-` / `ISSUE-` / `DO-` / `V-` / `RMA-` / `CNT-`）：服务端用 `%02d`，到 100 自然变 3 位，
  所以**断言里的正则一律写 `[0-9]+`**。踩过：IT 里 `DEV-\d{6}-\d{2}` 把 `DEV-261021-103` 截成 `DEV-261021-10`（一个不存在的项目）→
  `devStepStatus` 走了不存在项目的分支，连带 5 项断言假失败；修法是改正则，不是改服务
- **三条开发线**：项目有 `trackId`（TRACK_PCB / FIRMWARE / ENCLOSURE）+ `partCode`；步骤目录写在代码里
  （`PCB_STEPS` 5、`FIRMWARE_STEPS` 3、`ENCLOSURE_STEPS` 7，最后两步是 外壳入库 → 产品组装），
  状态存 `MfgDevTrackStep`（status/planned/done/owner/vendor/amount/qty/referenceNo/lotId）；
  拿别的线路的步骤来改会被拒绝；`MFG_ENC_STOCK_IN` 完成时按 partCode+qty 生成 `MfgMaterialLot`（用 `step.lotId` 保证幂等），
  产品组装仍是手工开工单
- **ECO**：DRAFT → APPROVED → APPLIED（或 CANCELLED）；只有 APPROVED 能生效，生效时切到 `toBomVersionId`
- **附件（通用）**：`MfgAttachment`（`ownerTypeId` + `ownerId` + `seq` 联合主键，`fileData` 存 BLOB）服务
  PRODUCT / DEV_PROJECT / WORK_ORDER / DELIVERY / CLAIM；服务 `mfgAttachmentSave/List/Delete`，
  事件 `MfgAttachmentEvents.upload/delete/serve`（`/mfg/control/attachmentUpload|attachment|attachmentDelete`，
  旧的 `productImage*` 保留为兼容别名）；页面共用一个宏 `webapp/mfg/attachmentBlock.ftl`，
  产品页/开发项目页/工单详情页/出货页/售后页各调用一次；JPG/PNG/GIF ≤ 4 MB、PDF ≤ 8 MB，
  出错回原页带 `?err=type|size|nofile|owner`，图片 `thumb=1` 现场缩放成 200px JPEG；
  旧表 `MfgProductImage` 首次读产品时复制进来（幂等）
- **来料检验（IQC）**：`MfgMaterialLot.inspectStatusId` 四态 `MFG_IQC_PENDING / PASS / CONCESSION / FAIL`，
  服务 `mfgLotInspect` 记录状态 + `rejectedQty` + `inspector` + `inspectNote` + `inspectDate`；
  **只有 FAIL 挡住发料**（`issueSave` 里 `isLotUsable`），待检和让步接收照常可发——小厂不逐盘全检；
  新建批次默认 PENDING；状态是英文常量，页面断言用 `value="MFG_IQC_*" selected`，别用中文
- **成本核算**：只算材料 + 工时两项，数据全在现有表里——`MfgBomVersionItem.unitPrice`（BOM 导入第 6 列）、
  `MfgProduct.laborRate` + `standardHours`、`MfgMaterialLot.unitPrice`（采购价）+ `MfgIssue`、`MfgReport.workHours`；
  **标准工时优先按工序模板汇总**（`MfgRouting.stdHours`，页面注“按工序分摊”），没模板才用型号 `standardHours`；
  **型号标准工时有来源**（`standardHoursSource` = MANUAL / LEARNING_CURVE + `standardHoursBaseQty` + `standardHoursEstimateRef`，
  学习曲线组件回填时写，型号页 `data-hours-source="..."` 渲染，手改数值时 `productSave` 退回 MANUAL）；
  工单另记 `MfgWorkOrder.outsourceAmount`（整单外协加工费），实际合计 = 材料 + 工时 + 外协，
  差异给“含外协 / 不含外协”两个口径；逐工序表（`operationCosts`）列出标准/实际/差异，
  报工里出现模板外的 `opSeq` 单列 `inRouting=false`，工时不能丢；
  服务 `mfgProductCost`（qty 台的总价 + 目标成本差与毛利）/ `mfgWorkOrderCost`（标准 vs 实际 + 差异 + operations），
  公用纯函数 `costSummary()`（两位数取整、`targetPrice<=0` 时毛利返回 null）；
  **无单价不当 0**：`missingPriceCount` / `issuesWithoutPrice` 单独计数、页面黄条提示；
  目标成本/售价取该型号**最新一个** `MfgDevProject`（`orderBy("-createdStamp").queryFirst()`，同型号可能有多个项目）；
  两张表分别带 `id="productCost"` / `id="workOrderCost"`，工序成本表 `id="operationCost"`，巡检按 id 切片断言，不碰中文
- **BOM 导入的第一个版本就是当前版本**：`bomImport` 在型号还没有 `currentBomVersionId` 时，把新建的版本直接置 RELEASED 并指给型号，
  否则导完 BOM 页面上还是「未建 BOM」（成本、齐套都读不到）
- **看板告警 + CSV 导出**：服务 `mfgAlerts` 收集「欠料工单」（`shortageRows()`，一行一个缺料元件）与「售后窗口」  （未结售后单的 `sevenDayDeadline` / `afterSaleDeadline`，已过期=ERROR、≤24h=WARN；`hoursLeft` 为 0 表示没设截止，
  所以**判断有没有截止要看 Timestamp 是否为 null**）；排序 ERROR 优先、再按剩余小时升序，页面只列前 20 条；
  三个下载 `dashboardCsv` / `alertsCsv` / `shortageCsv` 在 `MfgExportEvents`（事件 + `<response type="none"/>`），
  文件带 UTF-8 BOM（中文 Excel 否则按 ANSI 读），数字用 `.` 小数点；CSV 转义用 `MfgCsv.csvCell/csvLine`（有单测）
- **软件项目（功能点口径）**：`MfgSoftwareProject` 一台账两用——自用记实际工时、对外报价算价格。
  纯函数 `softwareCost(ilf, eif, ufp, swf四项, rdf, pdr, dayRate, taxRate, dncRate)`：
  未调整功能点=35×内部逻辑文件+15×外部接口文件、工作量=耗时率×功能点×软件因素×开发因素、
  工期=1.277×(工作量/176)^0.404、金额=人天×日费率+税+直接非人力成本；
  默认值（2019 西部云谷案例，日费率已从 880 加倍到 1760）：耗时率 **40 人时/功能点**（预估功能点口径）、日费率 1760、税 6%、直接非人力成本 5%、人月折算 176；
  软件因素调整因子 = 基础 1.5 − 复用 0.5 + 前期投入 0.1 + 质量 0.05 这类加减项相加，页面四项可填；
  `plannedDays` 在保存时冻结成快照（改参数不改历史），实测耗时率 = actualHours/功能点，列表返回中位数做基准；
  项目超人天/超期进 `mfgAlerts`（`MFG_ALERT_SOFTWARE`）。**40 人时/功能点与明细功能点的 6~7 人时/功能点 差约六倍，不能混用**；
  页面上一律用中文术语（内部逻辑文件 / 外部接口文件 / 未调整功能点 / 功能点耗时率 / 软件因素调整因子 / 开发因素调整因子），不写英文缩写
- **首次登录强制改密码（Step 49）**：出厂密码 `ofbiz` 未改时 `/mfg` 与 `/learningcurve` 只渲染一张改密表单——  门禁在**装饰器**里（`mfg-decorator` 调 `mfgPasswordStatus` → `result-map="pwdStatus"`，`decorator.ftl` 里
  `mustChange` 为真就只输出表单，导航与 `sections.render("body")` 都跳过），不是每个屏幕各写一遍；
  服务 `mfgPasswordStatus` 用 `isDefaultPassword()` 比对 `currentPassword`（按 `security` 的 `password.encrypt`
  决定要不要走 `LoginServices.checkPassword`），`mfgChangePassword` 核对完当前密码后**转调 OFBiz 的 `updatePassword`**，不自己写库；
  **新密码规则自己先查一遍**（`passwordProblem()`：≥5 位、两次一致、不能和旧密码相同）——OFBiz 的
  `updatePassword` 对管理员会跳过「新旧不同」；
  **改成功就退出登录**：`changePasswordSave` 的 success 改成 `request-redirect value="logout"`（两个 webapp 各一份），
  退出后落到登录页（`main` 未登录时是 401 + 登录页，巡检要读异常里的响应体才能断言登录页）；
  导航条最后一项是「退出登录」（`/mfg/control/logout`，`.nav a.logout` 样式，两个装饰器都有，门禁页也有）；
  表单 POST `changePasswordSave`（两个 webapp 各一个 request-map，落到同一个服务）；
  **开关是系统属性 `org.langhua.mfg.requirePasswordChange`，只有 `Y` 才启用**：`start-prod.bat` 设 `Y`，
  开发实例 `ofbiz-server.bat` 显式设 `N`（否则巡检/集成测试用 `admin`/`ofbiz` 登录会整片红），
  `start-dev-gate.bat` 是「开发实例 + 门禁开」的调试入口；重置密码用 `gradle loadAdminUserLogin -PuserLoginId=admin`
  （脚本 `reset-admin.bat`，**必须先停实例**，内嵌 Derby 单进程）——它把
  `framework/resources/templates/AdminUserLoginData.xml` 载入，**确实会把密码设回 `ofbiz`**（Step 121 实测）：
  模板里的 `{SHA}47ca69…` 是 OFBiz 的 legacy `oldFunnyHex` 编码，日志里会警告
  `detected oldFunnyHex password prefixed with a hashType; ... update the value in the database with ({SHA}47b56994…)`，
  两者是**同一个摘要**（sha1("ofbiz")，小端十六进制）不同写法，走的是兼容校验路径。
  **但 `--load-data` 的默认动作是 `create`，撞到已存在的行只会报重复**，所以那一行不会被改写——
  要让已存在的 admin 回到 `ofbiz`，还是停实例改库（表在 **`OFBIZ`** schema，物理名就是 **`USER_LOGIN`**，不是 `SEC_USER_LOGIN`）：
  `UPDATE OFBIZ.USER_LOGIN SET CURRENT_PASSWORD='{SHA}47b56994cbc2b6d10aa1be30f70165adb305a41a', REQUIRE_PASSWORD_CHANGE='Y', SUCCESSIVE_FAILED_LOGINS=0, DISABLED_DATE_TIME=NULL WHERE USER_LOGIN_ID='admin';`
  （`{SHA}hex` 是 `{SHA}` + sha1 十六进制；正常改密写的是 `$SHA$<盐>$<base64url>` 或 `{PBKDF2-SHA512}…`，见 `HashCrypt.cryptBytes`）。
  **连错 3 次会被框架锁号 5 分钟**（`max.failed.logins` / `login.disable.minutes`），
  锁着的时候密码对了也进不去（页面写“will be re-enabled HH:mm:ss”），别在窗口里反复试；
  巡检断言改密码要用 ASCII 标记（`action="/mfg/control/changePasswordSave"` / `action="/mfg/control/workOrderCreate"`），
  别断言中文——上下文里的字符串会被渲染成数字实体
- **视图名不是请求地址（Step 122）**：改完密码后生产报了
  `RequestHandlerException: Unknown request [requirePasswordChange]`。原因是 `MfgLoginEvents.afterLogin`
  除了「页面自己存的地址」和框架的 `_PREVIOUS_REQUEST_`，还退到 `_LAST_VIEW_NAME_` 兜底，
  而那里存的是**视图名**（`requirePasswordChange` 是 common-controller 的 `<view-map>`，**全发行版没有同名 request-map**），
  `pageOf` 把裸名拼成 `/mfg/control/requirePasswordChange` 存进会话，`main` 的 `backAfterLogin` 就 302 到那个死地址。
  现在**只用两个真地址**（`safeReturnTo(mfgLoginReturnTo)` + `pageOf(_PREVIOUS_REQUEST_)`），
  `NOT_A_PAGE` 里也加了 `requirePasswordChange` 兜底。**别再把 `_LAST_VIEW_NAME_` 加回去**：
  `save-last-view="true"` 记的同样是视图名，不是地址。
- **自己的登录页 / 改密页 / 报错页（Step 123）**：三张页面都在本组件里，不再用 OFBiz 的白色表格：
  `controller.xml` 底部用 `<view-map name="login">` / `name="requirePasswordChange"` 指向
  `widget/MfgLoginScreens.xml`（**同名的 view-map 后来者胜**：`ConfigXMLReader.pushIncludes` 把本文件的 map 压在上面），
  顶部 `</description>` 后面一行 `<errorpage>component://mfg/webapp/mfg/error.ftl</errorpage>`（XSD 里就一个，字符串）；
  页面本体是 `webapp/mfg/login.ftl` / `changePassword.ftl` / `error.ftl`（自带整份 html，不走装饰器：登录前没有导航可点），
  样式在 `css/mfg.css` 末尾的 `body.signin` / `.signin-card` 一段。
  **坑（都踩过）**：
  ① **改密门禁页是在登录完成之前画的**（session 里还没有 `userLogin`），所以不能调 `auth="true"` 的服务
  （`mfgPasswordStatus` 会报 `User authorization is required` 整页 500），表单也**不能** POST 到 `changePasswordSave`；
  正确做法是 POST 回 `/mfg/control/login`，带 `USERNAME` + `PASSWORD`（当前密码）+ `newPassword` + `newPasswordVerify`，
  `LoginWorker#login` 会拿它转调 `updatePassword`，成功就直接进主页面（这就是官方门禁的做法，看 `LoginWorker` 537 行）；
  ② 上下文里的字符串已经被 `StringHtmlWrapperForFtl` 转义过（中文变数字实体），模板里**别再 `?html`**，
  否则页面显示成字面的 `&#x5bc6;`（`decorator.ftl` 里的 `${msg}` 就是这个写法，照它写）；
  ③ 视图上下文里的 `userLogin` 是 `GenericValue`，`userLogin.userLoginId` 在 FTL 里取不到（没这个 getter）——
  要名字就用服务返回的 map（如 `pwdStatus.userLoginId`）或 `getString('userLoginId')`；
  ④ 登录失败的原话是英文（`following error occurred during login: Password incorrect.`），
  `script/signIn.groovy` 把常见的三种（密码错 / 没这个账号 / 连续错被锁号，带解锁时间）翻成中文；
  同一个脚本顺手生成 CSRF 隐藏域（stock 的 `csrf.defense.strategy` 是空的，等于不校验；将来打开也不会坏）；
  ⑤ 静态 css 加了 `?v=N`：改了样式就**把 N 加一**，否则浏览器用缓存，新页面看起来没样式；
  ⑥ 密码门禁页的账号名只能从 `parameters.USERNAME` 来（登录表单刚 POST 的），别指望 session。
  巡检：`verify-m43.ps1`（把 `$base` 换成 8095 就是 test 实例）15 项全过。
- **找回密码页（Step 124）**：`forgotPassword` 视图换成我们自己的（`widget/MfgLoginScreens.xml#forgotPassword` +
  `webapp/mfg/forgotPassword.ftl`），登录页的「忘记密码？」链到这里。**只留“查看密码提示”一个按钮**：
  三套实例都没配邮件服务器，`EMAIL_PASSWORD` 那条路只会回“unable to email password”；真要开邮件，
  在 FTL 里加一个 `name="EMAIL_PASSWORD"` 的提交按钮即可（`LoginEvents` 已经支持）。
  **坑**：`LoginEvents.forgotPassword` 找到提示时返回的是 **`auth`**（提示文本放 `_EVENT_MESSAGE_`、
  带个英文句号的“Password hint is: x”），stock 的 request-map 把 `auth` 接成 `request-redirect main`，
  于是提示跑到首页去了。现在组件里**重写了一份 `forgotPassword` request-map**（自己的 request-map 压住 common 的），
  把 `auth` 也接成 view `forgotPassword`；`signIn.groovy` 先读 `_EVENT_MESSAGE_` 再读 `_ERROR_MESSAGE_`，
  把「密码提示：x / 没有设密码提示 / 没填账号」翻成中文（提示用蓝框 `.signin-note`，抱怨用红框）。
- **保存一行要回到这一行，不是回到这一块（Step 201）**：用户报“点保存，表单跑没影了”——研发 BOM 里按行上的「保存」，
  页面回来后停在 `#devbom` 那个 `<h3>`，而 **h3 与元件表之间隔着「缺货外购清单」**（板子大半没料时十几行），
  于是读者看到的是一张自己没在改的表，行和它的输入框全在屏幕外——看起来就像“表单没了”。
  现在 `dev.ftl` 的跳转目标按回来的参数分四种：**按行保存 → 那一行（`tr id="bomLine<行号>"`，并加 `saved-row` 淡绿底）**、
  加元件 → 新加的那一行、整表保存 / 释放锁 → `#devbomitems`（元件表标题）、其余（导入等）→ `#project`。
  行上加了 `id="bomLine${r.lineSeq}"`（**别叫 `bomRow…`，那是隐藏表单的 id**），`mfg.css` 加了 `tr.saved-row td`，
  `decorator.ftl` 的 `mfg.css?v=6 → 7`。**改这块别再退回“回整块”**：块头与表之间隔着缺货清单，这是这页的固定结构。
- **bom.html 也能 Ctrl+V 粘进来、按回车导入（Step 202）**：`dev.ftl` 的导入表单（`#devBomImportForm`，
  multipart，字段名还是 `file`）多了一个粘贴块，做法照 `receipts.ftl`（Step 67/114）：
  `bomish(fileLike)` **只认 `.html/.htm/.csv`**（没有文件名时看 `type` 里有 html/csv 或 `application/vnd.ms-excel`），
  `pastedFile(event)` 先看 `clipboardData.files` 再退到 `items` 里的 `getAsFile()`，`take()` 用 `new DataTransfer()`
  把文件塞回 `#devBomFile.files`（**老浏览器失败也照样能导入**，因为这一步只是“帮人把文件填进输入框”），
  提示写进 `#devBomImportHint`（`.ok` 绿框：“已粘贴：xxx，按回车导入”），再 `jumpUnderNav` 把那一行顶到导航条下面。
  **回车交给 `js/enter.js`**（`mfgAskEnter('devbom', button, submitIt)`，提交时 `mfgEnterDone('devbom')`），
  开始动作是 `form.requestSubmit(button)`——**不能用 `form.submit()`**（绕过表单的 submit 事件）。
  **三块（截图 / xlsx / 这里）共用一个 `keydown`**，所以粘了哪一块就哪一块接管回车：截图与 xlsx 在 `receipts.ftl`，
  这一页只有这一个粘贴块，不冲突。**别收 `.png` / `.xlsx`**：那两种各有自己的块（截图识别在下单页、xlsx 在到货单页），
  在这里接手会把人的图/表吃掉。
  验法：`%TEMP%\jup\check-bom-paste.ps1` 取渲染出来的那段脚本（`-base http://localhost:8095 -project DEV-…`）跑
  `node --check`，再用 `js-check\bom-paste-test.js <脚本> webapp\mfg\js\enter.js` 在假 DOM 里跑 **17 项**
  （粘贴 html/csv 被收下 + 提示 + 按钮拿焦点 + 回车导入一次、再按回车不再导、截图/xlsx/纯文字不拦、
  内容框里回车不触发、Shift+Enter 不动）。**测试实例上没有 `DEV-261030-18` 这个项目**（开发库有），
  拿它跑会看到 `GenericTransactionException` 的报错页——换一个测试实例里真有的项目号。
- **操作记录 / 审计（Step 125）**：新实体 `MfgAuditLog`（`AU-yyMMdd-NN`，`userLoginId` / `actionId` /
  `targetId` / `remoteAddr` / `note` / `createdStamp`）+ `MfgAudit`（写行、编号、中文动作名、一天一次清理）。
  **四个记录点**：① `MfgLoginEvents.login` 包住 `LoginWorker.login`（`error`→`LOGIN_FAIL`；`success` /
  `requirePasswordChange`→`LOGIN_OK`；表单带了 `newPassword` 再加一条 `PASSWORD_CHANGE`）；
  ② `MfgLoginEvents.forgotPassword`（只有按了按钮才记，记的就是“查了谁的密码提示”——这页不需要登录，
  所以这是唯一能回答“谁看了谁的提示”的地方）；③ `mfgChangePassword`；④ `mfgUserResetPassword`
  （note 写“管理员重置密码”）。两个 webapp 的 `login` / `forgotPassword` request-map 都指向 mfg 的事件
  （`MfgAudit.webappName` 把 note 写成 MES / 学习曲线），所以两个组件的登录都在同一张表里。
  **页面**：`/mfg/control/users` 底部「操作记录」，只有管理员看得到；筛选 = 账号/对象 + 动作，
  行上 `data-audit` / `data-action` 给巡检；「清理一年以前」按钮 POST `auditPurge`。
  **保留 1 年**：`MfgAudit.record` 里顺带每天清一次（`SystemProperty` 的 `mfg.audit.lastPurge` 记日期），
  按钮只是手动触发，不按也不会涨。
  **坑**：① `<redirect-parameter>` 只吃 String 请求属性，所以服务 OUT 叫 `purged`（String）不是 `removed`（Long），
  否则页面上拿不到条数；② 所有写库都 try/catch —— 写不进审计日志绝不能拦住登录；
  ③ 顺带把三套实例的 `store.login.history.incorrect.password` 改成了 `false`（OFBiz 会把**输错的密码明文**
  写进 `USER_LOGIN_HISTORY`），现在失败只记在 `MfgAuditLog` 里。
  巡检：`verify-m49.ps1`（admin 建探针账号 → 错密码 → 对密码 → 查提示 → 看四类行 + 筛选 + 清理）14 项。
- **单据操作也进同一张表（Step 125b）**：谁改了哪张单据，靠的是**每个 webapp 的 `<postprocessor>`**
  （`controller.xml` 里 `<postprocessor><event name="audit" invoke="auditRequest"/></postprocessor>`），
  `MfgLoginEvents.auditRequest` → `MfgAudit.recordDocumentRequest`：**只记 POST**、只在会话里有 `userLogin` 时记、
  **只认 `DOCUMENTS` 表里那张请求名清单**（`workOrderCreate` / `issueSave` / `receiptVoid` / `deliverySave` …，
  加新页面时把请求名 + 中文一起加进去就行），所以列表页、`orderPeek` 这类查询页、登录本身都不留行。
  **两个坑都踩过**：① 先按 `request.getServletPath()` 取请求名，结果拿到的是 `/control`（组件挂在 `/control/*`），
  一条都没记下来——要用 `getPathInfo()`，兜底才是 servletPath（`MfgAudit.requestNameOf`）；
  ② 判失败不能只看 `_ERROR_MESSAGE_`：服务返回的是 `errorMessageList`，框架落在 **`_ERROR_MESSAGE_LIST_`** 上，
  两个都要看（`MfgAudit.refusalOf`），否则被拒的写入会被记成“单据操作”。
  单据号先看**请求属性**再看参数——新建的单据号是服务凭空生成的（`workOrderCreate` 只收到型号），
  服务 OUT 会被框架拷到 request 属性上，所以行上能直接看到 `WO-…`。
  动作是 `DOC_CHANGE`（单据操作）与 `DOC_FAIL`（操作被拒，note 里带原因），页面筛选自动就有这两项。
  巡检：`verify-m50-test.ps1`（12 项，日志 `mfg-m50-test.txt`）。
- **生产只留一个 admin（Step 126）**：出厂/演示数据带了 **54 个** `USER_LOGIN`，其中 52 个 `ENABLED='Y'`
  （`demoadmin` / `accountingadmin` / `bigal` / `blog_guest` …）——等于一排谁都能试的门。账号页只看得到
  “有店铺安全组”的那几个，所以界面上只显示 5 个，别再被页面骗了。
  **物理删除删不动**：`applications/content`、`applications/workeffort` 上有外键指向 `USER_LOGIN`
  （`DELETE` 报 `CONTENT_CB_ULGN`，整条语句回滚；那 4 个能删的是因为没人引用），所以改成**统一停用**：
  `tools/only-admin.sql`（停实例 → ij → 起实例），保留 `admin` 与框架自己用的 `system`（本来就是 `ENABLED='N'`）。
  验证不用密码：`/mfg/control/login` 用错密码 POST，**已停用与不存在的账号都回“没有这个账号名”**，
  存在且启用的回“密码不对”——所以“回没有这个账号名”= 那个号进不来了。
  **新库不要这么改**：`gradle "ofbiz --load-data readers=seed,ext"`（不带 demo）后只有
  `loadAdminUserLogin` 建的 admin。
- **applications 下的组件不能删（Step 126 实测）**：两个插件真正依赖的只有 `applications/datamodel`
  （**全部业务实体的定义**都在 `datamodel/entitydef/*`，`UserLogin`/`SecurityGroup` 在 `framework/security`）
  和 `applications/party`（`createPersonAndUserLogin`；`updatePassword` 在 `framework/common`）。
  但把 `content`/`product`/`order`… 从 `applications/component-load.xml` 里去掉**编不过**：
  `party` 用了 `ContentWrapper`/`ContentWorker`（content），`securityext` 用了 `ProductStoreWorker`/
  `ProductEvents`（product），`plugins/pricat` 用了 `FinAccountHelper`（accounting）——它们是**一整套**。
  真要瘦身只能**搬走 `plugins/` 下用不到的插件**（`ebay` / `ebaystore` / `ecommerce` / `solr` / `webpos` /
  `pricat` / `scrum` / `birt` / `bi` / `cmssite` / `multiflex` / `example` / `exampleext` / `assetmaint` /
  `ldap` / `passport` / `msggateway` / `rest-api` / `lucene` / `projectmgr` / `myportal` /
  `firstdatapaymentgateway`，只留 `mfg` + `learningcurve`），applications 全部保留。
- **用不到的插件已经搬走（Step 127）**：测试 8095 与生产 8453 的 `plugins/` 现在**只剩 `mfg` + `learningcurve`**，
  其余 24 个（`ebay` / `ebaystore` / `ecommerce` / `solr` / `webpos` / `pricat` / `scrum` / `birt` / `bi` /
  `cmssite` / `multiflex` / `example` / `exampleext` / `assetmaint` / `ldap` / `passport` / `msggateway` /
  `rest-api` / `lucene` / `projectmgr` / `myportal` / `firstdatapaymentgateway` / `docs` 里的组件）搬到了
  `F:\build-ofbiz\<实例>-unused-plugins\`——**是搬不是删**，`move` 回来就恢复。
  效果：`gradle jar` 从“一堆 npm/前端任务”变成只编 framework + applications + 两个插件；`/ecommerce`
  `/solr` `/webpos` 这些 webapp 直接 **404**（原来只是登录拦截，现在是根本不挂载）。
  **搬完必须重编一次**（`deploy-*.bat` 会做），而且 `deploy-mfg.bat` / `deploy-test.bat` / `deploy-prod.bat`
  只 robocopy 两个插件，所以**不会再把这 24 个搬回来**。
  开发实例 8443 目前**没搬**（保持原样方便对照 OFBiz 官方行为）。
  **验证 prod 的 https 页面用 curl 不要用 PowerShell**：`Invoke-WebRequest` 对这个实例的 GET 会
  `基础连接已经关闭: 发送时发生错误`（POST 登录页反而正常），所以 `verify-m51-prod.bat` 用
  `curl -s -k -o nul -w "%{http_code}"`：21 个搬走的 webapp 全 404、`mfg`/`learningcurve` 401（登录页 200）、
  `accounting`/`catalog`/`ordermgr`/`partymgr` 仍 401、`webtools` 200。
- **`enabled='N'` 才真的挡住登录**：`LoginWorker` 1561 行 `return !"N".equals(enabled) && isEmpty(disabledBy)`，
  所以 `tools/only-admin.sql` 的停用是有效的（`disabledBy` 要留空，否则那个号也算停用——两种都拒）。
- **长截图不用缩（Step 128）**：一张“我的订单”整页截图（1000×13000 那种）有 10~25 MB，旧的
  `MAX_IMAGE_BYTES = 8 MB` 直接回「图片太大」，用户按提示截图反而更难用——**长图本来就会分段识别**
  （`SLICE_HEIGHT` 2400），所以上限改成 **32 MB**（`MAX_IMAGE_BYTES`），话术也改成
  「很长的页面不用缩，整张传上来会分段识别；超过这个大小请截成两张」。
  另外每段的 PNG 可能几 MB（淘宝页带商品图），超过 `MAX_PAYLOAD_BYTES`（4 MB）时
  `MfgOrderScan.jpegOf()` 把它转成 JPEG（质量 0.9，先铺白底否则透明区变黑）再发，`contentType` 跟着改成
  `image/jpeg`——模型照样能读，请求小很多。实测：24 MB / 1000×8000 的图能进（不再报“图片太大”），
  分 4 段发出后拿到的是识图服务的 401（测试实例上存的密钥已失效，不是本次代码的问题）。
  **真实截图实测（密钥配好后，测试实例）**：淘宝“我的订单”整页 3255×16384 / 11.7 MB →
  分 **7 段**读出 **27 张单**（其中 2 张 `refunded=Y`、1 张 `closed=Y` 不入库），19 位订单号、店铺、
  平台、下单日、运费、实付、料号/数量/金额都对；**7 张带“请核对”提示**——页面印的“实付款”里
  含运费，模型把运费又加了一次（明细 + 运费 > 实付），`checkOrderTotals` 只提示不改数，别放宽这条判据。
- **运费含在实付里要拆出来（Step 129）**：上一个实测里那 7 张“实付与明细对不上”全是同一种形状——
  页面印 `实付款 9.99` + `含运费 2.99`，模型把 9.99 当成货款又单报运费 2.99（货款 = 实付）。
  这是**读法问题**，不是钱真的不对，所以 `tidyOrder` 里加了 `goodsWithoutFreight()`：**在丢“汇总行”之前**
  （顺序很关键，否则 `readingThatAddsUp` 会把一行真货删掉来凑数）判断「明细合计 ≈ 实付 − 优惠」且运费 > 0，
  就把运费从明细里扣出去（单行直接减；多行按比例缩放，零头落在金额最大那行），于是 7.00 + 2.99 = 9.99。
  只有这一种形状会动：页面把货款和运费分开印（7.00 + 2.99 = 9.99）时明细本来就不等于实付，不会被改。
  `wanted` 仍是 `实付 − 运费 + 优惠`（别写成 `实付 − 优惠 − 运费`，那会让划线价那个用例走错分支）。
  实测同一张 27 单截图：**“请核对”从 7 张降到 0 张**，四张被点名的单（`3316901521014009372` 2.99/9.99→7.00、
  `3317076120013109755` 5.00/9.40→4.40、`3316453431006054564` 2.80/22.24→19.44、
  `3316885321004009372` 2.50/20.50→18.00）都变成“货款 + 运费 = 实付”。
- **切段要留重叠，否则一整张单会没（Step 130）**：生产上扫同一张长图，“第四张单不见了”。
  原因是切点落在订单块中间：块标题落在上一段、明细落在下一段，模型没把明细挂到上一段那张单上，
  那张单就整个消失（本地用 30 条彩色色块模拟同一张图，无重叠时也会丢一块）。现在 `slicesOf` 的下一段从
  `bottom − SLICE_OVERLAP`（**500 px**，一块订单 300~500 px 高）开始，被切到的那一板块在下一段里是完整的；
  重叠读两遍的行由 `mergeOrders` 按订单号合并、`tidyOrder` 的 `withoutRepeatedRows` 再收一遍，
  所以只看钱，不会重复入库。**`SLICE_OVERLAP` 别去掉**，单测 `overlapsTheSlicesSoAnOrderBlockIsNeverCutInTwo`
  用 30 条色块验证“每一块都完整地出现在某一段里”（按 `getRGB & 0xFFFFFF` 比，别用 `equals`）。
- **三套实例都从 jar 起，不用 `gradle ofbiz`（Step 130）**：`gradle --no-daemon ofbiz` 会留一个单次用的
  daemon 陪服务进程一起跑，它一直占着 `~/.gradle` 的锁——**另一个实例的 `gradle jar` 会一直等下去**
  （2026-10-26 三个实例同时在线时，test 的部署卡了十几分钟，日志里只有 `REBUILD` 没有 `GRADLE_RC`）。
  所以 `ofbiz-server.bat` / `start-prod.bat` / `start-test.bat` 现在直接
  `java -Xms512m -Xmx… -Dlanghua.instance=<实例名> -jar <实例>\build\libs\ofbiz.jar`（cwd 仍然是实例目录），
  **`-Dlanghua.instance=` 与 jar 的绝对路径都要留着**：`stop-*.bat` 是按命令行里的实例目录名匹配进程的，
  写成相对路径 `build\libs\ofbiz.jar` 就找不到了（踩过：手工起的 jar 实例停不下来，只能按 PID 杀）。
  另外**别去 kill `GradleMain`**：它一死，挂在它下面的服务进程也一起退（曾把生产+开发一起停掉）。
- **生产数据库备份 = 优雅停机 + 冷拷贝（Step 203）**：`backup-prod.ps1` 先
  `java -Dofbiz.admin.port=10623 -jar <实例>\build\libs\ofbiz.jar --shutdown`（`--status` / `--shutdown` 都走**管理端口**，
  生产是 10623、测试 10723、开发 10523；**别拿 `stop-prod.bat` 的强杀去做备份**——强杀不跑 shutdown hook，
  Derby 的 `log\` 是断的），等进程真的退出、8453 不再 LISTEN，再 `robocopy runtime\data\derby`，最后重新起生产。
  备份落在 `F:\build-ofbiz\backup\derby-ofbiz-prod-<yyyyMMdd-HHmmss>`（连 `ofbiz` / `ofbizolap` / `ofbiztenant` 一起，
  外加一份 `BACKUP.txt`：时间、停机方式、文件数、大小、`ofbiz.jar` 时间戳、java 版本、还原步骤），**不压缩**（用户要的）。
  **拷贝做完之前绝不能起实例**（半拷的库等于坏库），所以脚本停库前先写 `%TEMP%\jup\prod-backup.lock`、
  并另起脱离窗口的 `prod-backup-guard.bat`：它守着锁文件，锁一消失就看 8453 有没有在听，没在听就把生产拉起来。
  **这是踩出来的**：第一次跑备份时同步终端把脚本掐在“拷完、还没起库”那一步，生产多躺了约一分钟。
  验完用 `verify-backup.ps1` 逐文件比：上次 5871 个文件、**0 个缺失**，只有 `seg0\c6ed0.dat` 差 4 KB
  （重启后在库又写了几页，备份代表的是拷贝那一刻）。还原：停生产 → 把备份目录覆盖回 `runtime\data\derby` →
  起生产，让 Derby 自己从 `log\` 恢复。**库会越来越大**：识图把整张截图存进 `MfgAttachment`（BLOB），
  29 张长图就是几百 MB——2026-10-31 那份 514 MB，同一天早些时候的两份只有 83 MB / 101 MB。
- **按料号找商品图要忽略大小写（Step 204）**：用户报“同样拆了一个批次，测试系统的研发 BOM 行有商品图，生产没有”。
  查下来**不是代码版本**（三套实例的 `MfgStockServices.class` 与 `dev.ftl` 的哈希完全一致），也不是“图没继承”：
  生产那个子批次记的是 `NFC Coil`，而研发 BOM 行存的是 `NFC COIL`——**行永远是大写**（`MfgDevBomServices.codeOf`
  把输入的料号 `toUpperCase(Locale.ROOT)`），批次却保留店铺/人写的原样，而 `shotByComponent` 的 map 是**原样 key**，
  于是 `shots.get("NFC COIL")` 取不到 `NFC Coil` 的图；测试那边那个批次正好也写成 `NFC COIL`，所以“能带过来”。
  现在 `MfgStockServices.pictureKey`（trim + 大写，null → 空串）统一 map 的键、`pictureOf(shots, code)` 统一取值，
  **七个按料号找图的地方全走它**（研发 BOM、产品 BOM、报表两处、库存结存、出入库流水、工单齐套与发料）。
  顺带把 `devBomDetail` 的 `stock.get(code)` / `lockedByComponent.get(code)` 改成按 `upperCode(code)` 取：
  这两张表本来就按大写分组（`componentStock` / `lockedByProjectComponent`），老行存成小写时“在库 / 已锁”会显示 0。
  **别去掉 `codeOf` 的大写**——BOM 行统一大写是“一份清单一种写法”的前提，要改的是取图那一侧的比对。
  单测 `findsThePictureOfAPartWhateverTheCaseOfItsNumber` / `carriesAPictureDownASplitChainWhosePartNumbersDifferInCase`；
  真机验法（测试实例）：把带图的批次用 `lotCodeChange` 改成 `Nfc Coil`，研发 BOM 行仍是 `NFC COIL` 且**图还在**，
  再改回去复原（脚本 `%TEMP%\jup\check-picture-case3.ps1`，走 `/mfg/control/lotCodeChange` + 两个页面读回来）。
- **改一个批次的料号，引用它的地方跟着改（Step 205）**：用户要求“在物料批次里改了元件料号，希望使用旧名字的地方都会自动跟着改”。
  现在台账行里的「改」改完之后，**只要旧料号已经没有别的批次**（`MfgStockServices.otherLotsWith`：大小写不敏感、
  按 `componentLots` 排除成品批次、按 id 排除自己），就把“只写着这个料号”的几处一起改过去：
  **产品 BOM（`MfgBomItem` + `MfgBomVersionItem`）、研发 BOM（`MfgDevBomItem`）、售后换件（`MfgReplacement`）、
  安全库存（`MfgStockSetting`，主键是料号，所以复制一行再删旧行）**——这份清单就是
  `MfgProductServices.renamePartReferences`，**「料号重命名」那个框也改成调它**（顺带补上原来漏掉的**研发 BOM**：
  以前连整体改名的框都不改研发 BOM 的行，于是批次改了名、研发 BOM 还指着死号）。
  **旧料号还有别的批次时一律不动**（改引用会把那些批次的料从 BOM 里挤掉），页面用黄条说“还有 N 个批次在用”，
  来自 OUT `otherLots`；要整体改名还是用上面的「料号重命名」。
  绿字会点出改了几处（`bomLinesUpdated` / `devBomLinesUpdated` / `replacementsUpdated` / `stockSettingMoved`），
  这些 OUT 全是 String，**`controller.xml` 的 `<redirect-parameter>` 一个都不能漏**，漏了页面上只是少个数（不报错，难发现）。
  验法（测试实例）：`%TEMP%\jup\check-rename-follows2.ps1`（`LOT-261031-295` 改成 `NFC COIL-Z` → 研发 BOM 那一行跟着变；
  再把另一个批次也改成 `NFC COIL` 让它变成共用的号 → 引用不动、黄条说还有一个批次）、
  `check-rename-msg.ps1` / `check-rename-warn.ps1` 读绿字与黄条（**跑完都把料号改回原样**）；
  `verify-m55-recount.ps1` 54 项仍全过（“the other lot kept the old code” 那条正好盯着“不许连坐”）。
- **元件资料：给料号上传 / 浏览 PDF（Step 206）**：新页面 `/mfg/control/partDocs?componentCode=…`（`partDocs.ftl`），
  一个元件一行数据（在库 / 已锁 / 可发 / 批次数 / 商品图）+ **附件块**（`attachmentBlock.ftl`，新的 owner 类型
  `MFG_ATT_PART`，`ownerId` 就是料号本身）+ 这个料号的批次表。**资料挂在料号上、不挂在批次上**：一次上传，
  以后进的货都能看到。PDF 走 `attachment?ownerTypeId=MFG_ATT_PART&ownerId=…`，`serve` 事件给的是
  `Content-Disposition: inline`，所以点「查看 PDF」直接在浏览器里打开（不下载）。
  入口在三处（都是料号旁边一个「资料」，带 `data-part-docs="<料号>"` 给巡检断言）：
  **物料批次台账**每行的料号后面、**库存结存**每行的操作列、**研发 BOM 表**每行的料号框下面
  （`dev.ftl`——料号就是在这里改正的，资料也得从这里够得着）；
  `mfgPartDocs` 服务返回那一行的数字与批次（`MfgStockServices.partDocs`，批次行复用 `MfgRecordMaps.toLotMap`）。
  **要记住的一处结构改动**：`MfgAttachment.ownerId` 原来是 `id`（VARCHAR(20)），而料号可以到 100 字符
  （Step 66 加宽过），所以模型里改成 **`name`**，旧库要手工 ALTER —— `tools/attachment-owner-100.sql`
  （`ALTER TABLE OFBIZ.MFG_ATTACHMENT ALTER COLUMN OWNER_ID SET DATA TYPE VARCHAR(100)`；
  **Derby 允许改主键列的长度**，实测过；停实例 → ij → 起实例，脚本 `%TEMP%\jup\apply-attachment-owner-100.ps1`）。
  三套实例都已跑过（dev 7948 / test 1613 / prod 1769 行附件未变）。
  验法：`%TEMP%\jup\check-part-docs.ps1`（21 个字符的料号 → 页面 200、上传 PDF → 列表里出现 →
  `application/pdf` + `inline` + 字节数一致 → 删掉）、`check-part-links.ps1`（台账与结存每行都有入口、
  真料号的页面上批次表与 `back` 路径正确）、`check-bom-docs.ps1`（研发 BOM 的行数 = 「资料」链接数，
  点进去 200 且有附件块）、`verify-m28b.ps1` **59 项**仍全过（老的五个 owner 类型没被改坏）。
- **附件块也能 Ctrl+V + 回车上传（Step 207）**：`attachmentBlock.ftl` 里那段脚本是**共用的**（产品 / 研发项目 /
  工单 / 出货 / 售后 / 元件资料六个页面），所以粘贴与回车一次做好、六处都有：`attachmentish` 只认
  `.jpg/.jpeg/.png/.gif/.pdf`（没有文件名时看 `image/*` 或 `pdf`），`take()` 用 `DataTransfer` 把文件塞回
  文件输入框 → 提示条写“已粘贴：xxx，按回车上传”（`.ok`）→ `mfgAskEnter('attachments', 上传按钮, submitIt)`，
  提交时 `mfgEnterDone('attachments')`；`submitIt` 用 `form.requestSubmit(button)`（不能 `form.submit()`，那样
  绕过 submit 事件，回车收不回来会传两次）。**`DataTransfer` 失败时不谎报**：输入框里没文件就只提示
  “请点「选择文件」”，也不接管回车。块里的 id 由 owner 类型派生（`attFormPART` / `attFilePART` /
  `attUploadPART` / `attHintPART`），一个页面只有一个附件块，所以不会撞。
  验法：`check-att-paste.ps1`（取渲染出来的那段脚本跑 `node --check`）+ `js-check\att-paste-test.js`
  （假 DOM **18 项**：粘贴 PDF/图片被收下、提示与焦点、回车传一次、再按不再传、csv/html/文字不拦、
  输入框里回车与 Shift+Enter 不动）。
- **有资料就先给资料，维护放第二位（Step 208）**：用户要求“有资料了应该优先是浏览资料，其次是维护（传新版、删错的）”。
  现在三处入口都按同一规则变两态：**没有文件**只有「资料」（进元件资料页上传）；
  **已有文件**是「看资料」（直接开最新那份，`/mfg/control/attachment?ownerTypeId=MFG_ATT_PART&ownerId=…&seq=…`，
  PDF 在浏览器里打开）+「维护（N）」（进元件资料页传新版 / 删错的）。
  判断靠 `MfgStockServices.partDocsByComponent`（**整页一次查询**，key 走 `pictureKey` 所以大小写无关）+
  `withPartDocs(row, docs, code)` 往行里塞 `partDocSeq` / `partDocName` / `partDocCount`；
  `devBomDetail`、`lotList`、`stockSummary` 三处已接。模板判 `(x.partDocSeq!'')?has_content`
  （两种链接都带 `data-part-docs`，有文件时另带 `data-part-doc-view` / `data-part-docs-open` 给巡检）。
  验法：`%TEMP%\jup\check-doc-first.ps1`（dev 与 test 各跑一遍：先只有「资料」→ 传一份 PDF →
  「看资料」的 href 回 `application/pdf` 且字节数一致 → 删掉又只剩「资料」）。
- **同一单被读成两个号 / 页面底部的商品图被算进最后一单（Step 131）**：生产上 29 张单被识别成 30 或 31 张。
  两个原因都修在 `MfgServices` 里：
  ① **同一个订单号被读缺了几位**（`3316453503083081392` 被读成 `331645303083081392`，另一次读成
  `3316453503081392`）——重叠段把同一块读两遍，第二次的数字少了几位，`mergeOrders` 只按号相等合并，
  于是多出一张单。现在多一步 `numberOneCharacterOff()`：已有单里若有一张的号与这次的号**只差一位字符**
  或**少不超过 4 位数字且是它的子序列**（`numbersOfTheSameOrder`，短的至少 12 位），**并且店铺相同、实付相同**，
  就当同一张单并进去（长的号留下，短的只是并进来）。店铺/实付任一不同一律不并——两台同一天的同款单
  会被这道判据挡住。
  ② **订单列表下面的「猜你喜欢 / 为你推荐」商品图**带价格，模型把它们当成最后一单的明细。
  `tidyOrder` 多调一个 `withoutTheTailThatDoesNotFit()`：末尾金额为 0 的行直接丢（图片没有价格），
  或者**只留前几行、正好等于实付**时把尾部丢掉；本来就对得上的单（六色面包板 6×6.88=41.28）一行不动。
  提示词也加了一句“下面的商品图没有订单号也没有实付款，不是订单，也不是任何单的明细”（长短两版都加了）。
  实测同一张 29 单的长图连跑两次：**两次都是 29 张**，提示只剩 2 条（那两张确实是退款单）。
- **一行明细的单，金额就是实付减运费（Step 132）**：`实付款 6.60` 旁边是 `¥3.30 x2`，规格行写 `（5条）`，
  数量 10 是对的，但模型把**一包的价格（3.30）**当成这一行的金额，于是明细只有实付的一半。
  更麻烦的是它有时**再编一个 1.00 的「优惠」**把账做平（货款 3.00 − 优惠 1.00 = 实付 2.00），
  `checkOrderTotals` 看完觉得收支相符，页面一条提示都没有、钱却是错的。
  所以 `tidyOrder` 现在：**`rowCount` 说这一单只印一行、也只读出一行时，这一行的金额 = 实付 − 运费，
  并把 `discount` 清零**（单件商品的成本就是实付的那点钱；模型报的优惠只是它把账凑平的手段）。
  `rowCount` 说两行却只读出一行时**不动**（那才是真漏了商品，提示照旧）。判据是 `rowCount`，不是钱——
  钱已被模型自己凑平了。单测 `booksTheWholePaidTotalOnTheOnlyArticleOfTheBlock` 覆盖四种形状。
- **号短了一大截的重复读（Step 133）**：同一张单还会被读成 `3141164514099372`（16 位，整页其它都是 19 位）。
  `mergeOrders` 末尾多一步 `withoutDoubleReads()`：先看整页号长取**众数**（≥3 个才认），
  比众数短 ≥2 位、且**明细（`sameArticles`）、店铺、实付都对得上**的，就当同一张单的重复读并掉
  （退款/关闭标记取两者的或）。两个不同的店、或明细不同，一律不并。
- **排查“代码明明改了却不生效”先验 jar**：`F:\build-ofbiz\probe132\TidyProbe.java` 用实例 jar 反射调
  `tidyOrder`，一眼看出哪个实例里的类是哪一版（曾经以为是 jar 陈旧，实际是模型报了 `discount=1.00`，
  被 `tidyOrder` 用来算 `wanted`，于是“已经对得上”，压根没走到修正那条分支）。
  临时加的 `Debug.logInfo("tidy money ...")` 打一次日志就能看到 `paid/freight/discount/rowCount/kept/wanted`，
  比猜快得多；查完记得删掉。
- **同号的两块单不能合并，否则整张单会消失（Step 134）**：31 块的那张图只读出 30 张，原因是
  **两个不同的块被模型给了同一个订单号**，`mergeOrders` 按号相等合并，于是一张单的明细被并进另一张
  （钱对不上，页面报“实付与明细对不上”）。页面不可能把同一个号印两次，所以现在**同号但实付不同 ⇒ 两块**：
  都留着，第二块带一条“订单号与另一张单读成了一样”的提示（宁可多一行让人看，也不能吞掉一张单）。
  另外 `numbersOfTheSameOrder` 多了**相邻两位写反**（`3316115535567018554` ↔ `3316115553567018554`），
  同一张单两次读到的号谁留下改成**按整页号长的众数**决定（以前是“更长的赢”，于是多读一位的
  `33161801765296045382` 反而把真号挤掉）。
- **重叠段把一行读两遍、两次的料号写法不同（Step 134）**：`FC-135` 与 `无源贴片FC-135…` 的
  `rowIdentity` 不同，钱又翻倍，`withoutRepeatedRows` 认不出来。现在 `tidyOrder` 先用 `withoutExtraRows`
  按 `rowCount` 截断：读出的行数比 `rowCount` 多时，**数量和金额都相同**的行算重复。块里本来就该有几行
  （六色面包板 6 行）不受影响。
- **一张图里每块单只出现一次：同号的两次读要看它在哪一段（Step 135）**：一页 29 张单里**有两张明细和金额
  完全一样、只是单号不同**，模型把第二张的号读成了第一张的号，`mergeOrders` 按号合并就把第二张吞掉了。
  所以 `mergeOrders` 现在记下每张单来自**第几段**（`sliceOf`，`IdentityHashMap` 按对象身份）：
  **同一段里出现两次同号 ⇒ 两块不同的单**（留两行 + 提示「订单号与另一张单读成了一样」），
  **相邻两段的同号才是重叠读到的同一块**（照旧合并）。数字近似的兄弟规则（`numberOneCharacterOff`）
  和整页号长的重复读（`withoutDoubleReads`）都套同一条：只有**不同段**才允许并。
  改这附近时别再写成“号相同就合并”——那正是丢单的原因。
- **核对表加了序号列（Step 136）**：`#scanOrders` 第一列是 `#`（`data-scan-seq`），拿截图对着数，
  多一行少一行一眼看出来；`linesRowOf` 的 `colSpan` 跟着改成 10。
- **一行读错了在现场改（Step 138）**：识别出来的明细只是草稿——展开行下面有可编辑的
  `textarea[data-scan-lines]` + 运费/实付输入 + 「保存这一行」，存进 `orders[i]` 后重画，
  **导出发的就是改过的内容**（`o<i>.lines` 直接取自 `order.lines`）。
  行的 key 改成 `'scan-' + index`（以前用单号，两块同号时会串）。
  有 `note` 的行在「状态」列显示 **请核对**（红色，note 放进 `title`），不用去读表上那行小字。
  状态列的钱容差改成和服务端 `roundingSlack` 一致（`0.005 × 件数 + 0.005`），
  否则 200 件的单会为 2 分钱标红。后来还加了「删掉这一行（不入库）」和 **单号 / 店铺** 两个输入框。
- **切段不再按固定高度，而是按订单块的边界（Step 139）**：旧做法是 2400 px 滑到“没有文字的行”，
  但淘宝页面**块内和块间都是白的**，切进块中间时模型看到没有表头的明细，就挂到下一块上
  （2026-08-29 Muse Lab 那张单被写成了上一块的面包板）。
  现在 `blockAnchors()` 在图上找**橙色的「再买一单」按钮**（每块一个，`#FF5000` 一带的宽色带），
  `cutsBetweenBlocks()` 把切点放在两个按钮之间的中点——正好落在块的空白间隔里，**不会切开任何一块**；
  找不到按钮（别的平台 / 裁过的图）才退回原来的空白行切法。
  同一张图连读三次：**29 / 29 / 29**（真实 29），Muse Lab 那张单恢复成 NanoDLA 49.60 + 运费 3.00。
  改这里时记住：**别再回到“固定高度 + 空白行”**，那是行挂错块的根因；`SLICE_OVERLAP` 只留给退路。
- **同号的两条什么时候是“一块读了两遍”（Step 141）**：Step 135 为了不吞掉真单，把“同号、钱不同”一律拆成两行，
  结果 27 张单的那页读出 28 张——最后一块被读了两遍（一次带店铺 10.00，一次**店铺为空** 2.00）。
  现在 `mergeOrders` 同段同号时：**明细与金额完全相同**（一块读两遍）或**其中一个读丢了店铺**（店铺和单号印在同一条上，
  有号没店只可能是同一块）→ 合并；只有**两条都印了店铺且金额不同**才拆开（那才是两块被读成一个号）。
  兄弟规则（`numberOneCharacterOff`）也不再要求两边都有店铺：金额相同就先算同一张。
- **兄弟规则只看金额，不看店铺（Step 142）**：15 张单的那页连续三次都读出 17 张——两块单被读了两遍，
  其中一次的号少了一位（`3103650555573500570` vs `310365055573500570`），而**店铺也被读错**
  （`万能除锈剂专营店` vs `万能?彩剂专营店`），旧规则要求“店铺相同”于是没并上。
  店铺和单号印在同一条上，读错落在哪边都可能，所以现在 `numberOneCharacterOff` **只要求实付相同**
  （`samePaidMoney`）；**金额不同仍然拆开**（那才是两块被读成一个号）。
  实测：15 / 15 / 15（真实 15），15 行与截图逐块对得上。
- **一块被读成两行：先看是不是把单价当成了实付（Step 143/144）**：一页 23 张单被识别成 24 张——多出来的那两行
  **同号、同店**（`3071465510024500570`，217.90 与 2.18）。对着真截图看明白了：那一块只印了**一行**
  `原装正品 TPS63051RMWR … ¥2.18 x100`，**实付款 217.90**（100 个以上单价 2.179），模型把这一行答了两遍——
  一遍带实付，一遍带**单价**。所以 `mergeOrders` 先做 `onePrintsThePriceOfTheOther`：同号、某行金额 ≈ 另一行金额 × 数量
  （要求两者确实不同、数量 ≥ 2）⇒ 小的那条是单价，**丢掉它**，留下带实付的那条，并加一句“另一张把单价当成了实付”。
  实测同一张 3255×16384 的图：**23 / 23**（改之前是 24，且 23 个号里有 1 个号出现两次）。
  **别把这条改成“把两笔金额加起来”**：那是把单价当成了第二件商品，钱会变大。
  另外 `MfgOrderScan.scan` 把每段回答里的 `orderCount`（模型说这段有几块）传给 `mergeOrders(answers, blocksSaid)`：
  **模型说这块只有 1 个、却给了 2 个对象**、且两块同号同店（或有一边丢了店铺）时，两份**并回一张**（明细接起来，
  实付**只在“两笔之和正好等于合并后的明细合计”时**相加），用于“一块两件商品被拆成两条”那种情形；
  模型说 2 块（或没说）时仍旧按 Step 134 拆开留着——**宁可多一行让人删，也不能吞掉一张真单**。
  长/短两个提示词各加了一句“一块只有一个订单号，同一个号不会出现两次”，从源头减少这种拆分。
  拆开时那句 note 也改成可操作的（“这两行里可能有一行是同一块被拆开的，对不上就删掉多出来的那行”）。
- **一包的价钱被当成整行的钱（Step 145）**：那张 CAICOS 单（实付 14.00）印着
  `0603叠层高频电感 … ¥2.00 x2`，灰字 `0603 1.5UH ±10%（50个）`；模型把**数量**算对了（2×50=100 件），
  却把**一包的 2.00** 当成这一行的金额，两行只有 12.00，页面就报“实付与明细对不上”。
  现在 `tidyOrder` 在别的读法都对不上时调 `moneyOfOnePack(rows, plain, printed)`：缺口正好是某一行金额 ×(k−1)
  （k = 2..20 包）就把那一行乘上去，**并且只有“恰好一行能解释这个缺口”时才改**（两行金额相同就分不清，不改，留给提示）；
  **单行块**（Step 132 那条负责）和 **`rowCount` 大于读出行数**（那是漏了商品）一律不动。改完会写一句 note 让人核对。
  长/短两个提示词也各补了一句“包装量只改数量，不改这一行的钱：¥2.00 x2 就是 4.00，一包多少只都一样”。
  实测同一张图：那一行变成 100 件 / 4.00，货款 12.00 → 14.00，提示消失，总数仍是 23。
- **一块被答成两个对象：同号的两次读只要实付相同就算同一块（Step 146）**：诚信达那单（实付 16.00）被读成
  两张同号单——一张 2 行 4.00+4.00，另一张 1 行 **16.00**（那是把「实付款」当成了一行明细）。
  旧规则“同号但明细不同就拆开”（Step 134/141）于是显示成两张单。现在三处收紧：
  ① 同段同号、**实付相同**（`samePaidMoney`）时不再拆，直接并回一张（只有实付不同才拆，那才是两块被读成一个号）；
  ② 并回去后仍对不上时，`withoutTheRowThatIsThePaidTotal` 把**金额正好等于整单实付的那一行**去掉
  （只在 ≥3 行、且只有一行这样时），note 写“实付款被当成了一行明细，已去掉，还缺的请补上”；
  ③ `twinPrintingThePriceOfTheOther`：单价那条规则（Step 144）不再要求两个号完全一样，
  `numbersOfTheSameOrder` 认得出的“少一位”的读法也算同一块（实测 `3071465510024500570` 与 `307146551002450570`）。
  实测同一张长图连跑 3 次：**没有重复单号**，诚信达那单是 1 张（3 行 4.00+4.00+8.00=16.00，数量合计 400 件，
  与图上 4 行×100 件对得上；第 3 行把 2K 和 5.1K 并成了一行，导入前可拆）。
  **整页张数仍会抖（21 / 23 / 24）**：那是模型整块漏读或凭空多读（run2 尾部 3 块没读到、还多出个 50.80 的假单），
  不是合并逻辑能修的，页面只能提示；遇到就再点一次识别。
- **一段只放 1~2 块，切点取最宽的按钮缝（Step 147）**：上一条的“抖”实测是**一次给模型看太多块**造成的。
  `SLICE_HEIGHT` 从 2400 改成 **900**（`ONE_CALL_HEIGHT = 2 × SLICE_HEIGHT` 以内的图仍一次发），
  切点也改规矩了：一页每块印 2~3 个橙按钮，**窄缝还在块里、宽缝才是块与块之间**，`cutsBetweenBlocks` 现在
  在目标位置附近取“两个按钮之间最宽的那一段”的中点（旧的实现取的是第一个离上次切点够远的相邻中点，那个位置可能落在块内）。
  同一张 3255×16384 的图：切片 6 → **19**，每段 1~4 个按钮（约 1~3 块），单次约 27~37 秒。
  **10 连测（第三批，含 `hasMoney`）：9 次 23 张全对、1 次 24 张**；改之前 3 次里只有 1 次对，而且会整块丢失 2~3 张。
  也就是：**现在只会多 1 行，不会再少**（多出来的那行带 note，删掉就行）。
  两处出现过的 +1：**没有实付的片段**（`paidTotal=0.00`、店铺也空）被当成第二张单 —— 现在 `hasMoney()` 把
  “没有任何金额的读法”当同一块的一部分并回去（同段与跨段两条分支都加了这道判断）；另一次是模型自己编了个 5.80 的单，
  机器认不出来，只能靠人核对。
  **别把 SLICE_HEIGHT 调回 2000 以上**：那样一次看 4~5 块，整块丢失就回来了。
- **段高自己量：块高 ≈ 689px，一段放 2 块（Step 148）**：900 那个数是手填的，换一张图（别的平台、别的缩放、别的块高）
  就不合适。现在 `blockHeightOf(image)` 把页面按行读成“暗度曲线”，再与自身做自相关，**重复得最好的间距就是一块的高度**
  （这张 3434×16384 的图测出 **689**，与实际 16384/23 ≈ 712 只差 3%）；`sliceTargetOf` = 2 × 块高、clamp 到 [600, 2000]，
  量不出来（纯白/纯黑、页面上没有重复）才回落到 `SLICE_HEIGHT = 900`。切点仍在目标位置附近取最宽的按钮缝，但
  **窗口从 ±50% 收紧到 ±25%**（±50% 时一段会漂到目标的 1.3 倍，等于没变小）。
  实测：**12 段**；同一张图 **10 连测全部 23 张、无重复单号、提示只剩 1~2 条**（固定 900 时是 9/10，2400 时是 1/3 且会少块）。
  **自相关的坑**：取**全局最大值**，不要取“最小的那个够高的峰”——最早那版取 ≥0.85×max 的最小 lag，结果锁在 582 的次峰上。
- **识图代码独立成包 `org.langhua.ofbiz.mfg.oir`（Step 149）**：`MfgOrderScan` 整类搬成 `oir/OirScan`（原样搬，没改逻辑），
  旧的 `MfgOrderScan` 只留两个请求入口（`scan` / `test`）转发过去 —— **这个类名不能删**，`controller.xml` 的
  `<request-map uri="orderImage">` 指向它。目的：让第三方只读 `oir/` 就能审计算法；包里有 `README.md`
  （流程图、段高与切点、合并/整理的每条规则、实测数据、已知失败模式、要审计的 6 个问题、"不能写库 / 返回结构不能变"）。
  跨包用到的 `MfgServices` 规则函数（`mergeOrders` / `tidyOrder` / `checkOrderTotals` / `orderListFrom` … 共 24 个）
  已改成 `public static`（javadoc 标了被 oir 使用），`MfgBomEvents.jsonString` 也改成 public。
  实测：搬完 161 个单测全过，真实图片识别 23 张 / 12 段，与搬之前一致。
- **规则函数再拆一份 `oir/OirOrders`（Step 150）**：Step 149 只把"联网/切片"搬走了，**把答案变成订单**的那
  2100 行还留在 `MfgServices`（`orderListFrom` / `mergeOrders` / `tidyOrder` / `checkOrderTotals` /
  `moneyOfOnePack` / `withoutTheRowThatIsThePaidTotal` / `parseOrderArticleLines` / `jsonUnescape` /
  `normalizeVisionEndpoint` … 共 60 多个），第三方审计仍要翻大文件。现在整段搬进 **`oir/OirOrders.java`**
  （2170 行，`public final class` + 私有构造，**纯函数、不碰 dispatcher/DB**），`MfgServices` 16684 → **14592 行**。
  三件要记住的事：
  ① **只搬不写**：`MfgServices` 里剩下的调用点改成 `OirOrders.xxx(...)`，行为一字未改（161 单测全过、
  真实图片 23 张 / 23 个不重复单号 / 12 段，与搬之前一致）。
  ② `OirOrders` 自带 `round2` / `optionalAmount` / `toDouble` / `toText` 四个小工具（原来在 `MfgServices`，
  为了不互相依赖复制了一份）；**料号规范化仍用 `MfgServices.fittingComponentCode` / `MfgCsv.splitCsvLine` /
  `nameWithFullCode`**，这三个已改 `public static`（它们不是识图规则，是零件号规则）。
  ③ 搬完一定跑 `mfg-tests-all.bat`（只编 `MfgServices.java` 的 `mfg-tests.bat` 看不出 `OirOrders` 编译错）。
  踩坑：批量改调用点的正则**别加"前面不是点"的负向断言**（`(?<!\.)`），`MfgServices.tidyOrder(` 这种
  带类名的写法会被漏掉；PowerShell 写出来的 java 文件要先去掉 BOM 再编译。
  `oir/README.md` 里也有这份分工表（`OirOrders` = 规则，`OirScan` = 问与切）。
- **第三方审计意见的处理（Step 151）**：按「代码结构 / 算法稳健性 / 性能 / 可测试性 / 细节」十五条逐条定，
  结论写在 `oir/README.md` §9（**改了哪些、哪些不改、为什么**）。改了的都是**行为不变**的：
  ① `OirOrders` 顶部集中 `MONEY_TOLERANCE=0.06` / `HALF_A_FEN=0.005` / `PRACTICALLY_ZERO` /
  `MAX_PACKS` / `MISSING_DIGITS_ALLOWED`（注释写清来源），全文不再有裸数字；
  ② `TRADE_NOTE` / `PACK_SUFFIX` / `BLANKS` 三个正则改成 `static final Pattern`（`rowKey` / `bareCode` 用）；
  ③ `orderListFrom(reply, anonymousOk)` 的参数改名 `partial`（与 `OirScan` 的切片标志同名）；
  ④ `OirScan` 的切片线程池 `shutdownNow()` + `awaitTermination(5s)` 放进 `finally`（超时的切片要取消，
  否则线程和图片会被挂着的 HTTP 调用留住）；⑤ `pause(attempt)` 指数退避 700/1400/2800 ms；
  ⑥ 重发日志改成 `Attempt N of M scored X (kept Y, best Z), asking again: <原因>`，原因由 `whyAskAgain()`
  给出（原来一律打「carried no lines」，明明有行只是少一行时看着像没读出来，误导排查）。
  **没改的**（也写进 §9，别再反复提）：容差收紧（`0.005×件数` 是页面四舍五入到分的真实误差，
  收紧会把 Step 129 修掉的「请核对」噪声带回来）、`BigDecimal`（误差来自页面舍入不是浮点）、
  `refunded`/`closed` 改枚举（它是线格式）、块高多信号融合（切点已由按钮缝决定，动它风险大）、
  `VisionClient` 接口注入、`tidyOrder` 拆小方法（**这十几步的顺序本身就是规则**）、切片先 PNG 再 JPEG。
  实测：161 单测全过，真实长图仍是 23 张 / 23 个不重复单号 / 12 段，本轮的 `note` 为 0 条。
- **橙色按钮要先认成「一整段连续橙色」再数（Step 152）**：README §6 问题 1 的"32 个按钮 vs 23 块"查清了——
  旧规则数的是**一行里橙色的总量**（≥ 宽度的 4%），而淘宝每块表头的 `订单详情 >` / `交易成功` 一行就能凑出
  200 px 橙色，于是 23 个真按钮 + **9 行橙色文字** = 32。现在 `blockAnchors` 改数**一行里最长的一段连续橙色**，
  同一张图得 **25** 个锚点 = 23 个块按钮 + 页头那个（y≈118, x≈2533）+ 页尾推荐区那个（y≈13276, x≈1666）；
  块按钮彼此 `x=2431~2448`、带宽 `187~204 px`，与那两个差 60 px 以上。
  **切点也跟着变了**（12 段不变，个别切点移几百行），同一张图再 10 连测仍是 **10/10 都是 23 张 / 23 个不重复号**。
  顺带：`slicesOf` 会 `Debug.logInfo("The picture shows N orange buttons in H rows")`，方便对照。
  **还没做的下一步**：把页头/页尾那两个排掉就得到"块数"，可以拿它和"读出的单数"对账，自动发现
  "模型凭空多编的一张"（§5 第二行）——做之前先确认退款/关闭的单也印按钮，否则会误报。
  量这个的工具在 `tools/oir-anchors/`（`run.bat "<截图>"` 打印锚点/切点/每条橙色带），**不在构建里**，
  别把编译出的 `.class` 提交。
  单测 `tellsAButtonFromTheOrangeWordsOfAHeader` 守着：只有文字行的那块不算按钮，有按钮的才算。
- **按钮数可以当“块数”用（Step 153）**：`OirScan.blockCountOf(image)` 把锚点按「按钮左边缘落在哪个采样点」
  分组、**取最多的一组**（**相邻采样点算同一组**——两种按钮样式会差一个采样点），真实 23 单那页得 **23**
  （组 143+144 = 4+19；页头 149、页尾 97/98 各自成组只有 1~2 个）。**退款 / 交易关闭的单也印按钮**
  （用户确认：可能印「再买一单」或「加入购物车」），所以不会少算。
  `scan` 里拿它和读出的单数对账，但**只在相差 ≤ 2 时**在消息里点出来（`blockCountNote`：多了说“可能是同一块被拆开”，
  少了说“可能漏了 N 张”）；差很多说明数到的是推荐区那一排按钮，**不要**提示，更**不要自动删行**——
  删哪一行只有人知道。日志里有 `The picture shows N order buttons, M orders were read`。
  实测 10 连测：9 次 23/23 无提示，1 次模型只读 21 张 → 消息自动多出“可能漏了 2 张”。
  单测 `countsTheBlocksOfAPageByWhereTheirButtonsArePrinted`（含两种按钮样式、页头/页尾各一个、两块的页返回 0）
  与 `blockCountNote` 的四种说法。
- **底部信息流要截掉 + 每段核对“看见几个块”（Step 154）**：实测 23 单那页的订单只到 y≈11700，
  下面 4700 行是「猜你喜欢」信息流（有价格、有按钮、没有订单）——以前它占了 12 段里的 3 段。
  `slicesOfRanges` 现在把图截到「最后一个**列表按钮** + 一个块高」（12297 / 16384），**12 段 → 9 段**。
  截断用 `listButtonsOf`（只留重复出现的那一组按钮），所以页头/信息流那一堆不会被当成“最后一块”。
  同一处还给每段算 `blocksInside`（上一块的按钮已进段、本块按钮也在段内 = 这一块完整可见），
  一段印 2 块只答 1 块就重发这一段——**整段丢一块时金额自己是对的，别的检查都看不见**。
  实测（20 次）：每段的“块数 → 答出单数”永远是 `≥`（多出来的是接缝处的半块），所以这道检查只在真丢块时触发；
  整页仍是 17/20 正确、3/20 多一行。
  **日志**：`A picture printing N blocks was answered with M orders`（每段一条）、
  `The order list ends at row X of Y`（截断位置）、`The picture shows N order buttons, M orders were read`（整页）。
- **能折回去的“同号两行”就折回去（Step 155）**：`mergeOrders` 把“同一段、同号、金额不同”的两行**拆开**留着
  （Step 134/135：宁可多一行也不吞单）。但**图上的块数比读出的单数少**时，这个拆一定是错的——
  `OirOrders.foldExtraReads(orders, blocks)` 把单号相同、金额最接近的一对合回一张：明细取并集（`rowIdentity` 去重）、
  实付取“和明细合计更接近”的那份、`rowCount` 跟着改，note 写“单号相同的两行已合成一张…请核对”，
  之后照常跑 `tidyOrder` / `checkOrderTotals`。**只认同一个单号**（`baseNumber` 会剥掉 ` #2` 这个拆开时加的标记）：
  少一位的号属于另一个问题，拿它合会吞真单。`blocks` 为 0（页面没表态）时**不动**。
  实测：20 次里 3 次出现“同号两行”，能折的都变回 23 张（日志 `The reads of one order number were folded: 24 -> 23`）。
- **提速（Step 155）**：`MAX_PARALLEL` 4 → **6**（9 段从 3 波变 2 波）；切片**一律先试 JPEG**（质量 0.9），
  比 PNG 小才用（实测 843 KB → 510 KB）；原本只在 > 4 MB 时才转。单张 23 单长图实测 **11.8 s**（9 段）。
  **提示词只提淘宝 / 天猫**：别的平台没在用，`PROMPT` / `SHORT_PROMPT` / `platform` 字段的候选值都收窄了。
- **识图现状（2026-10-27，Step 155 之后停在这里）**：**可用**。23 单整页：9 段、约 12 秒、20 连测 19 次全对；
  剩下那次是**模型编了一个新单号**的一行（没有任何规则能“证明它不是单”），页面提示会标出来，人删一行即可。
  已知边界：块数对账只在相差 ≤2 时提示；`refunded` / `closed` 只影响这一轮、不写黑名单；
  提示词收窄这一项**没做**（会把全部实测基线作废，要单独跑一轮对照）。
  设计说明的口径在这三处：`docs/识图设计.md`（演进史与为什么）、`oir/README.md`（规则、实测、要审计的问题）、
  本文件（踩过的坑）。**改之前先看后者里的“约束”：不能写库、返回结构不能变、`MfgOrderScan` 类名不能删。**
- **裁白边 + 单号再读一次（Step 156）**：单号错不是 JPEG 糊的（q0.9 的带子与 PNG 笔画一样完整），
  而是**19 位数字在模型眼里太小**：原图每位 16.4 px、字高 21 px，接口把 3434 宽压到 1568 就只剩 7.5 px。
  两件事：
  ① `contentColumns` 量出页面真正打印的列（审计页 104..2792 / 3434，左边 60 px、右边约 814 px 是空白），
  切片就按这个裁——**不增调用**，相当于把字放大 28%：日志 `The page prints between columns A and B of W`。
  ② 每段再裁一条左侧 `STRIP_WIDTH = 1700` 宽的带子，只问「单号 / 下单日 / 店铺」（`HEADER_PROMPT`），
  由 `OirOrders.headerListFrom` 解析、`correctNumbers` 比对：两次不一致时**以放大那次为准**并写 note；
  条数对不上（有块被切掉上半）、或改正后会让两张单同一个号时**不动**。
  实测：14 次扫描共 126 次带子读取，**0 次解析失败、0 次改正**（本来就没分歧）；一次扫描仍约 **13 s**（多了 9 次小调用）。
  **踩的坑**：`carriesOrders` 只认 `lines` / `"orders"`，而带子回答用的是 `blocks`，于是 chat envelope 从未被拆开、
  每次都“读到 0 个号”——日志里 `the header line answer could not be read: {…}`。加 `blocks` 后正常，
  单测里补了**带 envelope 的真实形状**（以前只测了裸 JSON）。
- **“放大那次为准”是错的，要按位数判（Step 157）**：50 连测（2026-10-27）现实地打了脸——
  **44/50 全对**，但错的 6 次里有 3 次是“单号多/少一位”（18 位或 20 位），而那 3 次**整页读的是对的、放大后的带子读错了**，
  我却让它赢了，等于亲手写错了 3 个单号（~6%）。所以改成：`noteTheSecondRead` 只**记下**第二次读数（`headerOrderNo`），
  合并后 `settleNumbers` 用“这一页印单号的位数（众数，样本 ≥3）”判：**位数对得上的那次赢**；
  两次位数一样（中段被替换）就**保留第一次**并在备注里写“两遍读数不一致（A / B），已保留 A”。
  修完再跑 50 次：**47/50 全对（94%）**，**无一例单号位数出错**，剩下的 3 次都是“24 张”（多出模型编的号）。
  再跑两批（t10 / t11）：**48/50、49/50**，三批合计 **144/150 = 96%**；150 次里**只有一种错误**：多出一张带
  “页面上没有的单号”的行（每 50 次 1~3 次），每次都被按钮数提示抓到。**开发实例跑的是哪个 jar 一定要核**：
  有一批跑完才发现 dev 还是旧 jar（`ofbiz.jar` 时间戳早于 `OirScan.java`），结论整个作废。
- **“明细一模一样”这条提示要收紧（Step 157）**：审计页上 `3071881380774500570` 与 `3102077787932500570`
  同店同价同行数，但两者在 50 次里**每次都出现**→ 是两笔真采购，提示是误报。现在只在
  `blocks <= 0 || 单数 > blocks`（真有可能是抄的那一行）时才加这条 note。
  实测：收紧后 50 次里只有 **1 条**（就是那次 24 张的），收之前是“每次都有”。
- **`controller.xml` 的两处 schema 错（Step 160）**：生产日志里每次加载 controller 都刷一批
  `UtilXml |E| … process error`（一次加载 = 2 行 postprocessor + 184 行 save-last-view），两个都不影响运行，
  但把真错误埋在噪声里（日志总共才 911 行）。① **`<postprocessor>` 必须写在 `<after-login>` 前面**：
  `site-conf.xsd` 的顶层顺序是 `… firstvisit → preprocessor → postprocessor → after-login → before-logout →
  default-request → request-map* → view-map*`，反过来写就报
  `Invalid content was found starting with element 'postprocessor'`；两个钩子各自排队执行，换顺序不动行为。
  ② **`save-last-view` 属于 `<response>`，不属于 `<request-map>`**：`ConfigXMLReader` 第 962 行是
  `responseElement.getAttribute("save-last-view")`、`RequestHandler` 第 843 行用 `nextRequestResponse.isSaveLastView()`，
  所以写在 request-map 上**从来没生效过**（92 处已删；它是 `%TEMP%\jup\add-save-last-view.ps1` 加上去的，
  **别再去跑那个脚本**）。真要记 `_LAST_VIEW_NAME_` 就把属性写到 `<response name="success" …>` 上，
  但**我们故意不用它**（它存的是视图名不是地址，Step 122），所以不补；`view-last` 之类的响应本组件也没用。
  **离线自查两秒**：`%TEMP%\jup\xsdcheck.ps1` 拿框架自己的 `framework/webapp/dtd/site-conf.xsd` 验两个组件的
  controller.xml，结果写 `F:\build-ofbiz\xsd-check.txt`（`xsdprobe.ps1` / `xsdprobe2.ps1` 是故意写错的反向验证，
  确认这个检查真的会报错，别以为是空跑）。**改完不用重启**：controller.xml 按 mtime 重载，copy 过去、请求一次
  就会重新解析，然后看 `runtime/logs/ofbiz.log` 里还有没有 `cvc-` / `process error`。
  **踩坑**：把仓库里那份（`https="true"`）直接 copy 到**测试实例**会冲掉 `relax-test-https.ps1` 的改动，
  页面立刻 302 到 `https://localhost:8443`（看着像“改坏了”）——copy 完要对测试实例重跑那个脚本
  （这次它报了 113 个 request map）。回归：m50 13 项、m49 14 项、m43 15 项全过。
- **服务定义按域拆成 14 个文件（Step 174）**：`servicedef/services.xml`（1960 行、121 个服务）已按**服务所属的类**
  拆成一类一个文件——`account-` / `security-` / `settings-` / `software-` / `attachment-` / `product-` /
  `workorder-` / `delivery-` / `claim-` / `salesorder-` / `purchase-` / `stock-` / `dev-` / `report-services.xml`
  （7/1/2/3/3/14/22/3/11/7/12/14/15/7 个服务），**`services.xml` 已删除**。
  **`<services>` 不支持 `<include>`**（`framework/service/dtd/services.xsd` 里只有
  `description|vendor|version|created|service*`），所以拆分靠 `ofbiz-component.xml`：
  一条 `<service-resource type="model" loader="main" location="servicedef/xxx-services.xml"/>` 一个文件，现在有 14 条。
  元素数逐项对过：`service` 121、`attribute` 1181、`description` 121，与拆之前一致；`mfg-it.bat` 433/433、
  `verify-m12` 102、`verify-m11` 55 全过。
  **改服务时**：加/改一个服务只动对应域的文件；**新增一个域要两处**——建 `servicedef/<域>-services.xml`
  并在 `ofbiz-component.xml` 里加一条 `service-resource`，否则那个文件根本不会被加载（服务调用会报 "No such service"）。
  **踩坑**：① Java 里 `{@code servicedef/services.xml#mfgXxx}` 这种面包屑已经批量改成对应文件（15 个文件）；
  ② `deploy-*.bat` 的 robocopy **不删**目标端多余文件，所以三套实例里旧的 `servicedef/services.xml` 要手工删掉
  （留着也不加载——`ofbiz-component.xml` 已经不指它，但会让人以为还在用）；
  ③ `[xml](Get-Content $p)` 校验描述符不可靠（报错时把整个文件当消息打出来），要用 `(New-Object System.Xml.XmlDocument).Load($p)`。
  ④ 切块脚本判“元素结束”**不能用 `/>` 结尾**——`<attribute .../>` 也以 `/>` 结尾，会把一个服务的属性全切到下一个服务里
  （第一版就这么错的，元素计数照样对得上，只有打开文件才看得出来）。
- **单元测试按域拆成六个类（Step 173）**：原来那一个 `MfgServicesTest.java`（3709 行、177 个用例）已按域拆开，
  **同一个 `mfg-tests-all.bat` 一次跑六个类**（`JUnitCore` 后面跟六个类名，总数仍是 177）：
  `MfgFormatRulesTest`（31 项：CSV/BOM/编号/翻页/到货单汇总/订单行，含 `row` / `receiptLine` 两个助手）、
  `MfgOrderReadRulesTest`（76 项：识图的一切，含 `oneOrder` / `png` / `orderPage` / `boardOrder` / `excelRow` 七个助手）、
  `MfgClaimRulesTest`（20 项：保修/淘宝窗口、买家风险、账龄、售后成本、坐标轴标签）、
  `MfgAuditRulesTest`（6 项：登录跳回与操作记录）、
  `MfgProductRulesTest`（18 项：BOM 版本号、开发三线与阶段、ECO、附件类型、两种 BOM 格式）、
  `MfgDomainRulesTest`（36 项：来料检验、成本、软件报价、趋势、库存流水与原因、销售单算术、库位、外协费、账号名、导入失败话术）。
  **`mfg-tests-all.bat` 改了两处**：编译清单从“单文件”改成 `src/test/java/org/langhua/ofbiz/mfg` 下全部 `*.java`；
  运行行从单个类名改成六个类名。以后再加测试类，**记得把类名加进 `CLASSES=` 那一行**（JUnitCore 不会自己扫包）。
  **踩坑**：① 删未用 import 的脚本里如果再顺手“去掉多余空行”，正则 `^import [^\r\n]+;\r\n\r\n(import )`
  换成 `import $1` 会把**前一条 import 整行吃掉**（`$1` 就是 `import `），表现为 `import import java.util.Map;` +
  编译找不到 `Map`——要么只删不合并，要么合并时把首行也写回替换串；② 拆完先跑一次 `mfg-tests-all.bat` 看
  `OK (177 tests)`，数目不对说明有 `@Test` 方法落到了两个文件或一个都没进（切块时 `@Test` 与 javadoc 的归属）。
  只改测试文件时**不用重启实例**（jar 里不含测试），但 `mfg-tests-all.bat` 会重新编全部主源码，能顶一次编译检查。
- **`MfgServices` 退场，拆完（Step 172）**：剩下的 885 行再分成三个类后**删掉了这个文件**：
  - `MfgConstants`（507 行）：**190 个常量**，全组件唯一的“词汇表”——状态、movement 类型、权限名、告警种类、
    成本模型默认值；`MODULE` 也在这里（初值改成 `MfgConstants.class.getName()`）；
  - `MfgRecordMaps`（224 行）：`toWorkOrderMap` / `toClaimMap` / `toDeliveryMap` / `toSnMap` / `toLotMap` /
    `toIssueMap`（两个重载）/ `toReportMap` / `toReplacementMaps` / `vendorMaps` / `toVendorMap`；
  - `MfgSecurity`（103 行）：`mfgPermissions` 服务（`services.xml` 里唯一改指新类的服务）+ `can` /
    `permissionProblem` / `yesNo`。
  剩下的小件回到它们该在的地方：`setting` → `MfgSettingsServices`，`parseTrailingNumber` / `hoursLeft` → `MfgSupport`，
  `formatLotId` / `nextLotId` → `MfgStockServices`，`fittingComponentCode` / `nameWithFullCode` → `MfgProductServices`，
  `isKnownSoStatus` → `MfgSalesOrderServices`，`isKnownEcoStatus` → `MfgDevServices`。
  **调用点全改成 `新类.名字`**（18 个文件），`oir` 包的两个 `import org.langhua.ofbiz.mfg.MfgServices` 也要换掉
  （`OirOrders` → `MfgProductServices`、`OirScan` → `MfgSettingsServices`）——**`oir` 是另一个包，动了这几个类要同步改 import**。
  验证：编译 0 错、单测 177、`mfg-it.bat` 433/433、`verify-m12` 102、`verify-m11` 55、`verify-m36` 84、
  `verify-m33` 30、`verify-m13` 49 全过，三套实例都换了新 jar。
  **踩坑**：① 抽取脚本必须按**方法名**取全部块（`toIssueMap` / `hoursLeft` 各有两个重载，只写 `[0]` 会少搬两个，
  编译报“找不到符号”）；② 给搬走的方法做限定时**要传“当前类”**，否则声明行自己也会被加上前缀
  （`static Map<String,Object> MfgRecordMaps.toLotMap(...)`）；③ 多行数组常量的 `{` 会让花括号深度错位，
  记完一个常量块后要把 `$i` 跳到块尾。
  **测试类当时还是那一个** `MfgServicesTest.java`（约 5 000 行、177 个用例，名不副实但脚本按类名跑它），
  **Step 173 已按域拆成六个类**（见上面测试表）：`mfg-tests-all.bat` 改成编译
  `src/test/java/org/langhua/ofbiz/mfg` 下**全部** `*.java`、然后一次跑这六个类名。
- **库存 / 开发 / 报表搬完，`MfgServices` 只剩 885 行（Step 171）**：78 个方法、`MfgServices` **4197 → 885 行**，
  `services.xml` 里 **36 个服务**改指三个新类，服务总数仍是 121：
  - `MfgStockServices`（1161 行，14 个服务）：`mfgLotList` / `LotSave` / `LotImportCsv` / `LotInspect`、
    `mfgLocationList` / `LocationSave` / `LocationStock`、`mfgInventoryLedger` / `InventoryMove`、
    `mfgStockCount` / `StockCountList` / `StockSettingSave` / `StockSummary` / `StockTransfer` +
    `isKnownLocationType` / `normalizeInspectStatus` / `nextStockCountId` / `nextTransferId` / `createStockInLot`；
  - `MfgDevServices`（1443 行，15 个服务）：开发项目三件、阶段、步骤、问题清单三件、ECO 六件 +
    `toDevProjectMap` / `toEcoMap` / `toTrackStepMap` / `stepsOfTrack` / `projectOfStep` / `firstOpenStep` /
    `stepFinished` / `stageAdvancesOn` / `ecoAppliable` / `isOpenIssue` / `severityRank` / `statusRank` +
    七个 `isKnown*` 与 `nextDevProjectId` / `nextEcoId` / `nextIssueId` / `formatDevProjectId` / `formatEcoId`；
  - `MfgReportServices`（808 行，7 个服务）：`mfgDashboard` / `DashboardTrends` / `mfgAlerts` / `TrendReport` /
    `ShortageList` / `VendorList` / `VendorSave` + `buildAlerts` / `addClaimAlert` / `addSoftwareAlerts` /
    `addStockAlerts` / `claimCost` / `shortageRows` / `lastDayLabels` / `formatVendorId` / `nextVendorId`。
  **`MfgServices` 现在只剩“共享词汇”**：全部常量、`permissions`（唯一还挂在这里的服务）、`can` /
  `permissionProblem` / `parseTrailingNumber`、`setting`、`formatLotId` / `nextLotId`（采购与库存都要用）、
  `fittingComponentCode` / `nameWithFullCode`（`oir` 与 `MfgOrderExcel` 在用）、`hoursLeft`、
  以及**跨页共用的行映射器** `toClaimMap` / `toDeliveryMap` / `toSnMap` / `toReplacementMaps` /
  `toWorkOrderMap` / `toLotMap` / `toReportMap` / `toIssueMap`（两个重载）/ `vendorMaps`。
  **踩坑**：这一步又要改已搬走的类——`MfgClaimServices` 里的 `claimCost`、`MfgExportEvents` 里的
  `buildAlerts` / `shortageRows` 都跟着改了类名（`MfgReportServices.…`）。搬“被别人引用的助手”之前，
  先 grep 一遍**所有** `MfgServices.<名字>(` 的调用点，别只看 `MfgServices` 自己。
  验证：编译 0 错、单测 177、`mfg-it.bat` 433/433、`verify-m31` 21、`verify-m36` 84、`verify-m35` 69、
  `verify-m13` 49 全过，三套实例都换了新 jar。
- **销售单与采购到货搬进 `MfgSalesOrderServices` / `MfgPurchaseServices`（Step 170）**：50 个方法、
  `MfgServices` **6264 → 4197 行**，`services.xml` 里 **19 个服务**改指新类：
  - `MfgSalesOrderServices`（814 行，7 个服务）：`mfgSalesOrderSave` / `List` / `Detail` / `Plan` / `Reserve` /
    `Close` / `LineQty` + `reserveSalesOrder` / `releaseSalesOrder` / `releaseOrderLine` / `reserveOrderLine` /
    `recordOrderReservation` / `orderLineMaps` / `toSalesOrderMap` / `openQtyOf` / `orderLineReserved` /
    `productLotsOf` / `productLots` / `productionQtyOf` / `inProductionOf` / `nextSalesOrderId`；
  - `MfgPurchaseServices`（1325 行，12 个服务）：`mfgPurchaseReceiptSave` / `LineSave` / `List` / `Detail` /
    `Void` / `Restore`、`mfgPurchaseFreightTrend`、`mfgReceiptFromOrder` / `mfgReceiptLinesOfOrder`、
    `mfgRefundedOrderSave` / `List` / `Delete` + `receiptSummary`（两个重载）/ `statusOfReceipt` /
    `freeReceiptLineSeq` / `nextReceiptId` / `nextReceiptLineSeq` / `receiptLineId` / `toReceiptMap` /
    `toReceiptLineMap` / `mergeOrderLine` / `claimOne` / `firstSentence` / `receiptImportFailure` /
    `rememberRefundedOrder`(+`InNewTransaction`) / `refundedOrderProblem` / `lotLineKey`。
  **留在 `MfgServices`**：`formatLotId` / `nextLotId`（批次编号，库存那半还要用）、`fittingComponentCode` /
  `nameWithFullCode`（`oir`、`MfgOrderExcel`、`lotImportCsv` 都在调）、`permissionProblem` / `parseTrailingNumber`。
  **这一步动了已搬走的类**：出货的 `MfgDeliveryServices` 与工单的 `MfgWorkOrderServices` 原来写
  `MfgServices.orderLineReserved/openQtyOf/productLotsOf/recordOrderReservation/reserveOrderLine`，
  现在要写 `MfgSalesOrderServices.…`（8 处）——**搬“被别的域用到的助手”时，先看已经搬走的类里有没有引用**。
  验证：编译 0 错、单测 177、`mfg-it.bat` 433/433、`verify-m37` 26、`verify-m46` 76 全过，三套实例都换了新 jar。
- **出货与售后搬进 `MfgDeliveryServices` / `MfgClaimServices`（Step 169，第 4 步的 c 半）**：44 个方法、
  `MfgServices` **8112 → 6264 行**，`services.xml` 里 **14 个服务**改指新类：
  - `MfgDeliveryServices`（446 行，3 个服务）：`mfgDeliveryList` / `mfgDeliverySave` / `mfgDeliveryDetail` +
    `formatDeliveryId` / `nextDeliveryId` / `isDelivered` / `orderReservedOnLot` / `releaseOrderLineUnit` /
    `shipAgainstSalesOrder`——出货要先把销售单在该成品批次上的预解放掉，否则库存会被算成可发两次；
  - `MfgClaimServices`（1466 行，11 个服务）：`mfgClaim` 家族六件（Create/Detail/Exchange/List/Repair/Update）、
    `mfgBuyerFlagCheck` / `List` / `Save`、`mfgBuyerRiskList`、`mfgQualityReport` + 保修与淘宝窗口
    （`warrantyEndDate` / `isInWarranty` / `sevenDayDeadline` / `afterSaleDeadline` / `isWithinSevenDays` /
    `isExpiringSoon`）、买家名单（`buyerKey` / `normalizeMobile` / `maskMobile` / `activeRiskLevel` / `isFlagLive` /
    `hasActiveFlag` / `suggestRiskLevel` / `isOverLimit`）、`qualityReport` 的 `productRow` / `sumOf` / `bump` / `lotsOf`、
    `toBuyerFlagMap`。
  **继续留在 `MfgServices`**：`toClaimMap` / `toDeliveryMap` / `toSnMap` / `toReplacementMaps`（工单的 `snDetail` 已经在调它们，
  搬走就得反过来改工单类）、`toWorkOrderMap`（缺料页）、`openQtyOf` / `orderLineReserved` / `recordOrderReservation` /
  `productLotsOf`（销售单预留算术）、`hoursLeft` / `claimCost`（告警与趋势页）、`can` / `permissionProblem` / `parseTrailingNumber`。
  验证：编译 0 错、单测 177、`mfg-it.bat` 433/433、`verify-m36` 84、`verify-m33` 30 全过，三套实例都换了新 jar。
  **踩坑**：抽取脚本顺手把**页运算里的 `{@link #常量}` 写成了 `{@link MfgServices#MfgServices.常量}`**——
  “把 #名字 换成 MfgServices#名字”之后又跑了一遍“把裸名字加上 MfgServices.”，而 `#` 不在 `[\w.]` 里，
  于是二次命中。已修 5 个文件（Step 165 的 `MfgStockLedger` 也有两处），以后给常量做限定名的正则要用
  `(?<![\w.#])`（`#` 也要排除），或者先做 javadoc 再整行跳过。
- **工单/生产搬进 `MfgWorkOrderServices`（Step 168，第 4 步的 b 半）**：52 个方法、`MfgServices` **10280 → 8112 行**，
  `services.xml` 里 **22 个服务**改指新类（`mfgWorkOrder` 家族的 Create/Detail/List/Complete/Materials/Cost/Vendor/
  OutsourceSave、`mfgOutsourceFee` 家族三件、`mfgIssueSave`、`mfgReserveMaterial`、`mfgReleaseMaterialReservation`、
  `mfgReportCreate`、`mfgSnRegister` / `mfgSnDetail`、`mfgDefectCreate`、`mfgTestImportCsv` / `mfgTestResultList`、
  `mfgTraceByLot`、`mfgShipmentSave`），服务总数仍是 121。
  顺手带走的助手：`kittingLines` / `issuedQtyByLot` / `nextWorkOrderId` / `formatWorkOrderId` / `formatSn` /
  `nextSnSequence` / `estimateSnRanges` / `formatShippingLabel` / `fifoSlice` / `bomItemsForOrder` / `sumHours`（两个重载）/
  `sumQty` / `isLotUsable` / `workOrderCostOf` / `operationCosts` / `operationCostRow` / 外协费那一整套，以及
  **只有工单页用到的映射器** `toVendorMap` / `toShipmentMap` / `toDefectMaps` / `toOperationMaps` /
  `toReportMaps` / `toTestResultMaps` / `toClaimMaps` / `toSnMaps`。
  **故意留在 `MfgServices` 的是跨域的东西**：`toClaimMap` / `toDeliveryMap` / `toSnMap` / `toWorkOrderMap` /
  `toLotMap` / `toIssueMap` / `toReportMap` / `vendorMaps` / `toReplacementMaps`（售后、出货、批次、缺料、销售单的页面都读它们）、
  `openQtyOf` / `orderLineReserved` / `recordOrderReservation` / `reserveOrderLine` / `productLotsOf`（销售单与出货的预留算术）、
  `hoursLeft`（告警用），以及 `can` / `permissionProblem` / `parseTrailingNumber` 这三件权限与编号词汇。
  `salesOrderPlan` 直接调 `workOrderCreate(dctx, ctx)`，所以那处调用现在写 `MfgWorkOrderServices.workOrderCreate(...)`；
  缺料页的 `kittingLines`、批次页的 `issuedQtyByLot`、售后返修的 `nextWorkOrderId` 同理。
  验证：编译 0 错、单测 177、`mfg-it.bat` 433/433、`verify-m36` 84、`verify-m32` 39、`verify-m39` 16 全过，三套实例都换了新 jar。
  **这一步起“闭包”不再等于“能搬”**：先用脚本算传递闭包，再按“闭包外还有没有人调”分成 move / stay 两堆——
  算出 70 个方法、2084 行，真正能搬的是 47 个（1684 行），另外 23 个是跨域共享的；
  手工又把 `workOrderCreate` / `kittingLines` / `nextWorkOrderId` / `issuedQtyByLot` / `sumHours` 加回 move
  （跨域调用改成 `MfgWorkOrderServices.…` 就行，不该为了少改一行把服务入口留在旧类）。
  **`sumHours` 有两个重载**：闭包分析只认第一个同名方法，第二个要手工确认搬走（脚本按名字搬，两个都会走）。
- **产品/BOM/成本搬进 `MfgProductServices`（Step 167，第 4 步的 a 半）**：34 个方法、`MfgServices` **11635 → 10280 行**，
  `services.xml` 里 **14 个服务**改指新类（`mfgProductList` / `ProductSave` / `ProductDetail` / `ProductCost` /
  `ProductStock` / `BomImport` / `BomItemSave` / `BomVersionCreate` / `BomVersionList` / `BomVersionActivate` /
  `BomMigrateLegacy` / `RoutingSave` / `ReplacementSave` / `PartCodeRename`），服务总数仍是 121。
  带走的助手：`bomVersionCount/bomVersionsOf/currentBomVersionId/currentOrNewBomVersion/createBomVersion/
  freeBomVersionId/formatBomVersionId/nextBomVersionNo/nextBomLineSeq/toBomVersionMap/bomItemMaps/
  bomItemsOfVersion/routingOf/versionIds/renameWhere/newMapWithProduct/count/bomImportFailure`，
  以及 **`costSummary` / `costDenied`**（产品成本和工单成本用的是同一份算式，所以放在这边，
  第 4 步的工单那半要写 `MfgProductServices.costSummary(...)`）。
  **留在 `MfgServices`**：`can` / `permissionProblem`（权限词汇）与 **`fittingComponentCode`**
  （`public`，`oir` 和 `MfgOrderExcel` 都调它）；`MAX_COMPONENT_CODE`（100）改成包内可见。
  **踩坑**：① 抽取脚本只认得 `public static final` 常量，`private` 常量被新类引用时会报
  `MAX_COMPONENT_CODE is private in MfgServices`——要手工放开可见性；② Step 164 搬走 `rowsOf` 时
  在 `helpers` 横幅下面留了一段**悬空 javadoc + `@SuppressWarnings("unchecked")`**（正好压在 `MAX_COMPONENT_CODE` 上），
  这次才发现，已删；③ 产品域是**闭包最干净的一块**（37 个方法全部自足），工单/出货/售后三步都不是——
  它们的闭包里会伸手到 `toClaimMap` / `toDeliveryMap` / `toSnMap` / `orderLineReserved` 这些跨域映射器。
  验证：编译 0 错、单测 177、`mfg-it.bat` 433/433、`verify-m13` 49、`verify-m32` 39、`verify-m45` 34 全过，
  三套实例都换了新 jar。
- **四个域搬进自己的类，`services.xml` 开始按类写 `location=`（Step 166）**：第 3 步拆的是
  账号 / 系统设置 / 软件项目 / 附件四块，共 **15 个服务**：
  - `MfgAccountServices`（844 行）：`mfgPasswordStatus` / `mfgChangePassword` / `mfgUserList` / `mfgUserSave` /
    `mfgUserResetPassword` / `mfgAuditList` / `mfgAuditPurge` + `passwordProblem` / `matchesPassword` /
    `isDefaultPassword` / `matchesStoredPassword` / `normalizeAccountName` / `accountNameProblem` / `displayNameOf` /
    `accountAdminProblem` / `findUserLogin` / `renamePerson` / `replaceSecurityGroup` / `groupIdsOf` /
    `shopGroupIds` / `belongsToShop` / `personNameOf` / `copyErrors` / `dayText` / `stampText`；
  - `MfgSettingsServices`（131 行）：`mfgSettingsView` / `mfgSettingsSave` + `settingsInDatabase` / `storeSetting`；
  - `MfgSoftwareServices`（354 行）：`mfgSoftwareEstimate` / `mfgSoftwareProjectSave` / `mfgSoftwareProjectList`
    + `softwareCost` / `softwareCostOf` / `toSoftwareProjectMap` / `fillSoftwareDefaults` / `setDefault` / `nextSoftwareProjectId`；
  - `MfgAttachmentServices`（384 行）：`mfgAttachmentSave` / `mfgAttachmentList` / `mfgAttachmentDelete` +
    `storeAttachment` / `deleteAttachment` / `toAttachmentMap` / `attachmentError` / `attachmentRows` /
    `nextAttachmentSeq` / `migrateProductPhotos` / `cleanFileName` / `imageTypeOfFileName` / `isAllowedImageType` /
    `isAllowedAttachmentType` / `isKnownAttachmentOwnerType`。
  结果 `MfgServices` **13212 → 11635 行**，服务总数仍是 121（`services.xml` 只改 `location=`，一条服务一行）。
  验证：`mfg-tests-all.bat` 编译 0 错 + 单测 177 全过、`mfg-it.bat` **433/433**、`verify-m40` 24、`verify-m34` 30、
  `verify-m28` 59、`verify-m43-test` 15、`verify-m49-test` 14 全过，三套实例都换了新 jar。
  **留在 `MfgServices` 的是“权限与常量这两套词汇”**：`permissions` / `can` / `yesNo` / `permissionProblem`
  （66 处调用）和所有常量；`permissionProblem`、`parseTrailingNumber` 与 `DAY` / `FULL_DAY` / `STAMP` /
  `MAX_ACCOUNT_NAME` 四个私有常量改成**包内可见**，新类里写 `MfgServices.permissionProblem(...)` / `MfgServices.PERM_ENG`。
  **踩坑**：
  ① 抽取脚本的“限定名”那步必须分两份——写进**新类**时才给常量加 `MfgServices.` 前缀，改写 **`MfgServices` 自己**时
  绝不能加（第一版没分，编译报一屏 `public static final String MfgServices.MODULE = …`）；
  ② `MfgSettingsServices` 要 `import org.langhua.ofbiz.mfg.oir.OirOrders`（`settingsSave` 里要 `normalizeVisionEndpoint`）；
  ③ 附件那几个助手（`attachmentRows` / `migrateProductPhotos`）原来也被 `productList` 调用，搬走后那处调用已被脚本改成
  `MfgAttachmentServices.…`，`MfgAttachmentEvents` 里的 `storeAttachment` / `deleteAttachment` / `isAllowedImageType` 同理；
  ④ 代码搬走后会留下**没有内容的区块横幅**（`// ==== software projects …`），要手工删——这次就删了一条。
  下一步（第 4、5 步）要搬的是产品/工单/成本/出货/售后，再是销售单/采购/库存/报表/开发，每步都会动
  `services.xml` 的 `location=`，所以**每步之后必须跑 `mfg-it.bat`**。
- **库存台账那 28 块搬进 `MfgStockLedger`（Step 165）**：第 2 步拆的是**最内聚的一块**——库存流水。
  新类 `MfgStockLedger`（615 行）拿走：`lotUnitCost/unitCostOf/isKnownMovement/movementDiff`、
  `availableOf`（两个重载）、`reasonLabel/movementTypeOfReason/movementLabel/movementReasonProblem`、
  `isProductLot/lotKindOf/matchesLotKind/productLotId/productUnitCost/componentLots`、
  `movementsOf/recordMovement`（三个重载）/`recalcLotStock/ensureLotLedger/nextMovementSeq`、
  `reservationOf/recordReservation/releaseReservation/reservedByComponent/locationOnHand`。
  结果 `MfgServices` **13792 → 13212 行**，服务入口一个没动、`services.xml` 一行没改。
  **常量故意留在 `MfgServices`**（`MOVE_*` / `MOVE_TYPES` / `MOVE_IN_TYPES` / `MOVE_OUT_TYPES` / `MOVE_REASONS` /
  `IQC_FAIL` / `LOT_COMPONENT` / `LOT_PRODUCT`）：它们被模板、`oir` 和 ~89 处调用点引用，搬走要改一大片，
  而 `MfgStockLedger` 只是**读**它们——所以那里写成 `MfgServices.MOVE_RECEIPT` 这种全限定形式。
  验证：`mfg-tests-all.bat` 编译 0 错 + 单测 177 全过、`mfg-it.bat` **433/433**、`verify-m36.ps1` **84/84**，
  三个实例都换了新 jar（`deployed161c.ps1` 逐个确认 `new code yes`、登录页 200）。
  **踩坑**：搬完要做的“常量加类名”那步正则必须同时匹配数组声明——`public static final (?:String|String\[\]) NAME`，
  否则 `MOVE_TYPES` 这类 `String[]` 会漏掉，编译报 `cannot find symbol`（这次报了 4 个）。
  下一步（第 3 步）起要动 `services.xml` 的 `location=`，所以每步之后都得跑 `mfg-it.bat`。
- **三大块纯助手先搬出 `MfgServices`（Step 164）**：`MfgServices.java` 原来 14602 行、410 个方法（121 个是服务入口），
  改一次要翻半天。第一步把**不碰数据库、不碰 DispatchContext** 的三块搬走：
  - `MfgSupport`（290 行）：`toText/toDouble/toLong/parseDate/parseTimestamp/newMap/round2/numberOrZero/optionalAmount`
    + `formatQty/percent/percentOf/daysBetween/ageBucket/median/periodKey/yieldRate/hoursPerUnit/percentOfMax`；
  - `MfgPaging`（149 行）：`filterByKeyword/pageCount/pageNumber/pageSlice/putPage/rowsOf/pageOf/pageSizeOf`
    + `PAGE_SIZE`（`MfgServices.PAGE_SIZE` 还在，指的是它）；
  - `MfgCsv`（442 行）：`csvCell/csvLine/splitCsvLine/unquote` + `BomFormat` 枚举 + `detectBomFormat/parseBom/parseFritzingBom/parseBomCsv`
    + `parseLotCsv/parseTestCsv/parseSnList/parseOrderLines`。
  结果 `MfgServices` **14602 → 13792 行**，三者都是 `public final class` + 私有构造（`oir` 包要用 `MfgCsv.splitCsvLine`，
  所以必须 public；同包的服务直接 `MfgSupport.toText(...)` 调）。**服务入口一个没动**，`services.xml` 一行没改。
  验证：单测 177 个全过、集成 433 项全过（`mfg-it.bat`，它按服务名调用，能抓住搬错的入口）。
  **下次搬域服务（第 3~5 步）要动 `services.xml` 的 `location=`**（一条服务一行），所以那几步必须跑 `mfg-it.bat`。
  **踩坑**：批量改调用点必须先剥字符串字面量再找 `//` 注释——`startsWith("http://")` 会把后半行当注释吃掉，
  于是花括号计数少一个、后面所有方法的定位全错（折腾了三轮）；多人签名（`filterByKeyword`/`putPage`）要按**字符**数花括号，
  否则首行没有 `{` 就立刻判定“结束”。
- **料号空着的行也能入库（Step 163）**：`(19).png` 第 11 单（`2623959120677500570`，淘宝深圳好又快PCB，实付 21.00）
  点「导入这些单」回「没有解析出明细，一行一个料：料号,名称,数量,实付金额」，可核对表上那一行明明是好的。
  原因是这一单**没有料号**（标题就是名称），模型给的空首列让整行是 `\t名称\t1\t21.00`——
  而 **OFBiz 会把每个请求参数 `trim()`**（`UtilHttp.canonicalizeParameterMap` 先按空格切开再拼回、最后 `params.trim()`），
  前导 Tab 到服务里就没了，行只剩**三格**，`parseOrderArticleLines` 判“格数不够”直接丢掉 → 整单被拒。
  三处一起改：① `parseOrderArticleLines` **不再先 trim 整行**（只去行尾空白、逐格 trim）；
  ② **三格也认**成「名称,数量,金额」（料号由 `codeFromName` 造），但要求**中间那格是数字、最后一格是钱**——
  否则 `料号,名称,数量` 这种行也会被当成“没料号”；③ `receiptFromOrder` 与 `MfgReceiptEvents.value()`
  不再对 `lines` 做 `trim()`（其它字段照旧 trim：**订单号是幂等键**，带空格会变成两张单）。
  单测 `keepsARowWhoseFirstCellIsEmpty`；实测（测试实例，POST `receiptFromOrdersJson` 一行空料号）：
  `已入库 PR-261028-01（新增 1 行…）`，改之前是 `ok:false` + 那句「没有解析出明细」。
  **通用坑**：任何**以空白开头/结尾**的 POST 参数到了服务里都会被 `canonicalizeParameterMap` 弄掉，
  所以别指望“用缩进/空列表达空值”——要么用三格，要么在行首用个占位符。
- **没读到优惠就按恒等式补上（Step 162）**：淘宝的 `红包 / 满减` 不印在明细里，模型常答 `"discount":"0"`
  （而不是不填），于是 `checkOrderTotals` 里「差额反推优惠」那条只管 `discount == null`，红包单一律变成红字
  「实付 10.73，但明细 9.00 + 运费 2.00 是 11.00，比实付还多」。现在 `0` 和空一样算「没读到」：
  `实付 = 货款 + 运费 − 优惠` 本身就把 0.27 定死了，直接写进 `discount`（页面「优惠」列可见），
  并且**不再报红**（原来那条「按整单优惠记下」的话术去掉了：钱已经对上，不该再标「请核对」）。
  **三个上限是必须的**（第一版只要求「差额 < 货款」，当场就栽了）：差额 ≤ 货款一半（`MAX_DISCOUNT_SHARE`）、
  差额 ≤ 最贵一行的金额（`dearestRow`）、回答里不能有缺行（`rowsMissing`）。
  实测同一张 23 单的图有一次把 `RT6150AGQW` 那一行**答了五遍**（975.00 vs 实付 195.65），
  差额 780.35 小于货款，被当成优惠记下、一条提示都没有——这条正是被第一版放过去的。
  现在这种形状仍然报「比实付还多，请核对」。单测 `fillsTheDiscountTheModelAnsweredAsZero` /
  `doesNotBookACopiedBlockAsADiscount`（后者就是那 5 行的真实形状）。
  实测：23 单那张图 2 连测，红包单 `3102079443458500570` 的 `discount` 都是 **0.27**、无提示，23 张不变。
- **列表末尾的推荐位按页面空白带切，不按块高切（Step 161）**：16 单那页的**最后一单**
  （`2976293859852500570`，实付 20.00，10 行 0603 电感）只读出 1~2 行。根因是 Step 154 的「截掉底部信息流」
  用了 `lastButton + max(300, blockHeight)`：`blockHeight` 是**页面重复的那些块**量出来的（这页 409），
  而最后一单 10 行、块高 ~3130，于是 10372 行以下全被切掉。每行都是 `¥2.00 x1` 一样的商品，
  模型照着实付 20.00「补」出 10 行——有时补对、有时 1~2 行，**钱还对得上**，页面一声不响。
  现在 `OirScan.tailCutOf`：① 优先用页面自己给出的分隔带——一单内两行商品之间空 30~80 行（实测 56~78），
  列表与「猜你喜欢」之间空 500 行以上，取「第一条既 ≥ `MIN_TAIL_GAP`（300）又 ≥ 2× 列表内部最宽空白带」的空白行，
  于是这张图的截点从 10372 变 **13130**，最后一单整块在内；② 信息流卡片**带图**时没有这么宽的空白（实测 18~40 行），
  退回「最大的一块」= `max(300, blockHeight, 页面上最宽的两个按钮之间的距离)`，**永远 ≥ 旧截法**，不会切得更早；
  ③ 没有按钮的非订单截图整张保留。实测 15 张历史截图：新截点全部 ≥ 旧截点（13 张更大或整张保留），单数不变；
  13 单页 **4 连测都是 16 张、最后一单每次 10 行 20.00**（改之前 1~2 行）。单测
  `cutsTheFeedOffBelowTheLastOrderHoweverTallItIs` / `keepsOneBlockOfRoomWhenThePageSeparatesNoFeed`。
  **别再退回 `lastButton + blockHeight`**：块高是平均值，最后一单可以比它高好几倍。
- **切点要落在每个块的表头上，一块一段（Step 159）**：第 3、4、9 单解析错的**根因是切点**。
  `cutsBetweenBlocks` 原来是「在目标高度附近找两个按钮之间最宽的一段、取中点」，可**一块只有一个按钮**，
  那段就是**一个块本身**，中点必然落在块中间。这一页块高从 300 到 2700 行不等（第 3 块印了十三行电阻，
  2769 行），于是那条单被切成两半，每半只读出几行，两半的钱既不是实付也不是任何数。
  现在**每个块的表头（`button - BUTTON_TO_HEADER` = 150）就是一个切点**：一次调用只给模型看一张单
  （一个单号、一个实付、一串明细），它挂不错、钱也查得了；**比一次调用还高的块就自己是一段**（实测那段
  2769 行、十三行一次看全）。这条路径**不需要重叠**（`atHeaders` 分支），只有「找不到按钮、退回按空白行切」
  才用 `SLICE_OVERLAP`。配套：`blocksInside` 改成「块从自己表头开始、到下一块的表头结束」数**块数**
  （旧的是数按钮对，总少一个），于是「这一段打印 N 块、正好答了 N 单 ⇒ 没有半块 ⇒ 钱可以查」成立。
  **一处单行容差也改了**：`roundingSlack` 以前是 `0.005 × 件数`，淘宝的电阻是「一件100只」，九行就是 900 件 →
  容差 4.50 元，正好把「少读一行 1.20、实付差 4.50」吃掉（页面一声不响）。现在**一行最多算一毛**
  （`MAX_ROW_SLACK`），单价四舍五入的余地还在，整行漏读不再被当成舍入。
  单测 `keepsAWholeOrderBlockInOneSliceHoweverTallItIs` / `doesNotLetAPackRowSwallowAMissingRow`。
  **再补两条（同一步）**：① `readingThatAddsUp` 里「× 数量」那种读法允许 `0.005 × 件数` 的余地——
  模型把**单价**当行金额时（六行 210 件，合计只有 12.21），乘回去是 2564.10，而实付 2562.84，
  差 1.26 是价格 2.124 印成 2.13 造成的，不给这点余地就永远修不回来；
  ② `roundingSlack` 再取一个「货款的 0.5%」（`RELATIVE_SLACK`）——单价四舍五入是**占比很小**的误差，
  漏读或读错一行是**占比很大**的误差（15.90 只读出 11.40），两者靠这个分开。
  单测 `multipliesAPriceByItsQuantityWhenTheRowsAreUnitPrices`、`doesNotLetAPackRowSwallowAMissingRow`。
  **验的时候先确认跑的是新 jar**：那天的 `deploy-mfg.bat` 里 `stop` 没杀干净，旧进程还占着 8443，
  新进程起不来、端口检查却照样通过（旧进程在听），于是扫描全打在旧代码上，白测两轮。查法：
  `Get-Process java | StartTime` 要晚于 `build/libs/ofbiz.jar` 的 mtime，或直接拿 `ofbiz.jar` 跑一个探针
  （`F:\build-ofbiz\probe-slack\`）。
- **同一张单十几行、行看起来一模一样（Step 158）**：一张 14 单的截图（3434×16384）里第 3、4、9 单解析错，
  查下来四件事：
  ① **按钮清单没排序（真 bug）**：`listButtons` 是按「左边缘落在哪个采样点」分组拼出来的，页面两种按钮样式
     差 2 像素就落进两个组，拼出来的顺序**不是从上到下**——而 `blocksInside` 是按相邻两个按钮算「这一段有几块完整」的，
     乱序清单让它配对错位（这张图切段 3 只有 2068 行、按块高 689 最多 3 块，却数出「5 块完整」）。现在返回前
     `Collections.sort`，单测 `countsTheBlocksOfASliceByRowNotByThePlaceTheirButtonsWereGroupedUnder`。
  ② **切段的钱对不上也得查**：`partial` 模式一律跳过金额校验（接缝处会有半块）。可一段若「打印 N 块完整、正好答了 N 单」，
     里面就没有半块，钱是能查的——`moneyCanBeChecked(partial, read, blocksHere)`，单测
     `holdsASliceToItsMoneyOnlyWhenEveryBlockInItIsWhole`。**别再放宽成 `read == blocksHere + 1`**：
     试过（那一版把最外两张豁免），同一张 14 单的图反而更差（第 9 单只剩 4 行、明细 8.14，模型还说看到 16 块），
     因为那段本来就夹着半块，重问只是把噪声带进来。
  ③ **第二次问要把丢的钱说出来**：`OirOrders.moneyGapOf` 把「只读出 10.80，实付 15.90，还差 5.10 元的商品没读出」
     写进下一问末尾（`gapHint`），并且**钱这条原因只再问一次**（第 2 次就停，不打第三次）。
     「13 行一样的电阻被读成 5 行」光说“再读一遍”没用，把钱数点出来才有用。
  ④ 提示词补一句：**不要为了让合计对上改动某一行、也不要把实付款写成一行**——第 9 单最后一行 `446.04` 就是从
     2562.84 里反推出来的（210 件的单价算出来 2.124，不是两位小数）。同一个单里同款按键六个颜色，
     模型前三条把颜色写进料号、后三条没写（料号变成整条标题）——提示词里本来有这条要求，属于模型没照做。
- **商品图跟着到货明细走（Step 179）**：截图里每张单左边那张商品图裁下来贴在**到货单明细**上（`oir/OirShots`，
  纯函数、不碰库）。规则：
  ① 全页左侧找「够高（≥`MIN_SIDE` 90）且够彩色（色差 ≥ `COLOUR_SPREAD` 40）」的长条，**最多长条共用的左边缘**
     （按 20 像素分桶）就是商品图那一列（`pictureColumn`）；② 再**只在这一列**（`COLUMN_BAND` 340）里量上下边界，
     像素算“有东西”的条件是「彩色 **或** 最深通道 < `PART_DARKEST` 220」——淘宝订单头那条浅色横带是
     `235,231,215`，必须**排除**（不排除的话每块多出一张“头带图”，55 → 28 张就是这么修好的）；
     商品卡是 250、空白页是 255，所以线画在 220，不能画在 253（画到 253 会把整页的浅色横带全算进来）。
  ③ **只有「这一段数出来的图数 == 这一段读出的单数」才贴**，否则退回“只有整张截图”——贴错一张比没有图更糟。
     一页只有一张单时定不出“那一列”（要求 ≥2 个长条）→ 不给图；**白底浅色件**（白色连接器、白排线）也裁不出来。
  ④ 存法：整图 `SCAN-<毫秒>`、商品图 `SCAN-<毫秒>-<n>`，都在 `MfgAttachment`（`ownerTypeId=MFG_ATT_ORDER_SCAN`），
     商品图是 160×160 的 JPEG（`OirScan.SHOT_SIDE`；`thumbnailOf` **先铺白底再画**，否则透明区在 JPEG 里是黑的）。
     明细只存**指针** `MfgPurchaseReceiptLine.scanShotId`（同一次识别里几张单共用一个附件，不复制字节）。
  ⑤ **`receiptFromOrder` 的两条覆盖路径都要 `rememberShot`**：同一行（code+qty+amount 都相同，走 `exact` 分支）
     与「同料号不同数字」（`samePart` 分支）。只在一条上写，重导一次就留着上一张图（`verify-m56` 抓到的）。
  ⑥ 页面：核对表多一列「图」（`data-scan-shot`）、明细的名称列后面跟 `img.shot`（`data-line-shot`）；
     导入时带 `o<i>.shot`，`MfgReceiptEvents.ordersJson` 转给服务。`mfg.css` 末尾是 `img.shot` 那段。
  ⑦ 巡检 `verify-m56-shots.ps1`（69 项，日志 `mfg-m56.txt`）**自己上传一张 8×8 的 PNG**（`StorePicture`，multipart
     到 `attachmentUpload`），所以断言的是“图真的能显示”：`ServedPicture` 要回 `image/*`。**不要再用假 id**——
     指针指不到图时页面原本会顶个裂图图标（用户报过），现在这种行会被 `dropMissingPictures` 剔掉，
     巡检里 `GHO…` 那条就是钉它的；真裁图那段要识图服务在线（单测 `MfgOrderReadRulesTest` 用画出来的页面钉住裁图与缩略图）。
  ⑧ 实体列 `SCAN_SHOT_ID` 由 OFBiz 启动时的 `[addColumn]` 自动补，**不用**跑手工 SQL。
  ⑨ **图片 id 只能 20 个字符**：`MfgAttachment.ownerId` 是 `id` 类型，而 `SCAN-<13 位毫秒>` 已经 18 位，
     再拼 `-12` 就是 21 位 —— Derby 直接截断，于是**第 10 张以后的图全落在第 1、2 张的 id 上**，
     到货单从第 10 行起显示的、都是第一件商品的图（2026-10-29 那张 26 单的真页面上当场看见）。
     现在统一走 `OirScan.shotIdOf(scanId, n)` = `scanId + 两位序号`（正好 20 位），超过 99 张就不给图、
     只留整张截图；单测 `keepsThePictureIdInsideAnIdField` 钉住长度与不重复。**加长 scanId 前先算这个账**。
  ⑩ **照片可以比卡片靠右**：`pictureColumn` 定的是**卡片**的左边缘，但白卡片中间的黑连接器从 `column+126` 才开始
     （那张单是 26 单里唯一没图的）——所以第二遍的接受范围是 `column-COLUMN_TOLERANCE .. column+COLUMN_REACH(220)`，
     而标题文字在 `column+320` 一带，进不来。**框仍锚在 column 上、边长 = max(内容高+40, MIN_PICTURE_SIDE 300)**：
     按内容居中会把标题头几个字也框进来（试过，四张缩略图右侧全是半个字）；边长给到 300 是因为卡片本身
     约 250 宽、框又从 column 左边 10 像素开始，260 时右边会削掉一小条（用户当场看出来的）。
  ⑩b **框的右边不能超过这一页文字开始的地方（Step 179j）**：同一个店铺，浏览器缩小后卡片只有 205 宽
     （页面还是 3434 宽），固定的 300 就把标题头两个字框了进来（用户截图报的）。
     现在 `wordsStartOf` 先量：从 column 往右扫，**允许 `PHOTO_GAP`(4) 个空白列**（卡片上门板照片自带的白色条纹），
     **连续 `TEXT_GAP`(12) 个空白列之后冒出来的第一块内容就是标题**，取它的 x；一页取**中位数**（少于一页两张
     就当作没量到，返回 `Integer.MAX_VALUE` 即退回旧行为）。然后 `boxAround` 用
     **`side = min(max(内容高+40, 300), reach)`**——`reach` 是**硬上限**，方框绝不进文字（Step 182）。
     曾经写成 `… , max(reach, 内容高+20)`：竖长的照片（一排排针/长连接器，146×225）比到文字的距离（222）还高，
     于是保底赢、每个缩略图都带上标题头几个字。现在方框允许比照片矮几个像素（纵向掉 1~2 像素，看不见），
     也不允许带字。`min(高, reach)` 只是「别把照片切太狠」的地板，且**永远不超过 `reach`**。
     **别把 MIN_PICTURE_SIDE 再当唯一依据写回去**，也别改成「按内容居中」。
     真机验过：缩小比例那张 29 单（3434×16384）箱子从 300 变成 252~257，缩略图只剩卡片；正常比例那张仍是 300。
     量它的工具在 `%TEMP%\jup\shotprobe\run-probe.bat "<截图>" <输出目录>`（编仓库里的 `OirShots`，
     打印每个框并裁出 PNG），改这块先拿它看一眼。
  ⑩c **高度也是算出来的，不是一个数（Step 179k）**：缩略图是正方形，所以 `boxAround` 只产出一个边长；
     它除了受文字线（`reach`）限制，还受**这张图上下能用的空档**限制：
     `fits = 高 + 2×(上下较窄的那一边) − ROW_GAP(4)`，然后 `max(min(side, fits), min(高, reach))`——
     后半截是地板：照片在**文字允许的范围内**尽量不被切（`reach` 未知时就是 `高`，跟旧行为一样）。上下空档取相邻两张图之间的距离（第一张只看下面）。
     所以卡片挨得紧的页面（隔 60 行）边长从 300 收到 236，两张卡片的框不会把对方框进来；
     而 29 单那张（隔 400+ 行）仍是 252（空档不构成限制），正常比例那张仍是 300。
     单测 `keepsTheBoxInsideTheRoomBetweenTwoPictures` 钉住“每张卡片完整在框内、框里没有邻卡的任何一行”。
  ⑪ **块里会插「猜你喜欢 / 推荐常看商品」卡片**（自带图片与按钮）：一个块打印的图可能**多于**单数（26 单那页 27 张，
     第一张单的图就被广告条挤掉了）。`OirScan.picturesForOrders` 取**最靠上的 n 张**（广告在商品之后）；
     图数**少于**单数时一张都不给（分不清是哪张，贴错比没有更糟）。单测
     `takesThePicturesNearestTheTopWhenThePagePrintsItsStripOfAdvertisements` / `findsAPictureWhosePhotographStartsInsideItsCard`。
  ⑫ **图在哪几页显示**：识别核对表（`data-scan-shot`）→ 到货单列表展开的明细行 / 到货单详情（`data-line-shot`）→
     **物料批次台账的批次号下面**（40px，`data-lot-shot`，点开看原图）→ **凡是列出这个料号的地方**
     （`data-part-shot`，34px）：产品与 BOM 的 BOM 行、研发 BOM 的料号输入框下面、库存结存、出入库流水、
     盘点、工单详情的齐套表与发料记录、齐套预警的欠料明细。
     台账那页的指针不另存字段：`MfgStockServices.shotOfLot` 用**一次**查询把
     `MfgPurchaseReceiptLine.lotId → scanShotId` 全取回来；按料号的那些页用
     `MfgStockServices.shotByComponent`（`componentCode → scanShotId`，`createdStamp` 排序取最新的那条），
     **也是每页一次**——不要在行循环里查，20 行就是 20 次查询。
     塞进去的键一律叫 `scanShotId`（行上 `row.put("scanShotId", …)`），模板里判 `?has_content`。
     **指针在、图不在的行不能显示**：明细只存 id，图可能没存下来（导入时没裁出来、附件被删），
     那样每个列这个料号的页面都会顶着一个裂图图标（2026-10-29 用户就是这么报的）。所以
     `shotByComponent` / `shotOfLot` 末尾调 `dropMissingPictures`：**一次** `MfgAttachment` 查询（`ownerId IN (…)`）
     验证之后把没有图的指针剔掉；库里已经记下的老指针由 `js/shots.js` 兜底（捕获阶段的 `error` 监听，
     给 `img.shot` 加 `.gone`，CSS 里 `display:none`）——**别只用其中一道**。
     另外两张图一个字节都不复制：商品图和整张截图都是 `MfgAttachment` 的一个 row，业务表里只有 id。
     **`workOrderDetail.ftl` 没有 `<#setting url_escaping_charset="UTF-8">`**，那里写 `${x?url}` 会让整页
     `FreeMarker template error`（HTTP 200，巡检才看得出来）——`SCAN-<数字>` 是安全字符，直接拼。
  ⑬ **图挂在明细行上，不挂在单上（Step 179l）**：一张单买了两件不同的东西（一卷电阻 + 一把电烙铁），
    页面每件商品各印一张图，两张不一样。所以 `handPicturesOver` 按**明细行数**发图：
     `articlesOf(orders)` 数这个块一共几条明细（`OirOrders.parseOrderArticleLines`），一个块里的图从上到下、
    明细从上到下，**第 k 条明细拿第 k 张图**；每张单拿到 `shots`（逗号分隔，一行一个 id）和 `shot`（第一张，
    核对表显示）。`picturesForOrders(pictures, orders, articles)` 取最靠上的 `max(orders, articles)` 张；
    **图少于明细但不少于单数**时退回“一张单一张图”（`shotOfLine` 里 `shots.size() == 1` 那个分支）。
    `MfgReceiptEvents.ordersJson` 把 `o<i>.shots` 一起传，`mfgReceiptFromOrder` 的 IN 里**必须声明 `shots`**
    （不声明就被 `ModelService` 静默丢掉），服务里第 k 行用 `shotOfLine(shots, k, shot)`，两条覆盖路径
    （`exact` / `samePart`）都要写各自那张图；**多出来的行不给图**（拿第一张就是贴错料）。
    页面 `receipts.ftl` 的 `shotsOf(order)` 把 `shots`/`shot` 统一成数组，核对表一行显示几张图，
    提交时 `o<i>.shots` 用逗号拼。真机验过：29 单那张图第 1、6 单是两件商品，两行拿到的缩略图确实不同
    （`4x60x2.0x0` / `4x60x1.6x0`）。巡检 m56 里 `TBTWO` / `TBBATCH` 两组钉住单条与批量两条入口。
  ⑭ **“图配哪一行”靠顺序，所以要让错位看得见（Step 179m）**：识别服务只回文字、没有坐标，
    第 k 张图配第 k 行只能靠**页面从上到下**这个前提。三道防线，都别删：
    ① 提示词（长短两版）写着“明细按页面从上到下的顺序回答，第一条就是这一块最上面那一行”——
    模型自己重排是最常见的错位原因；② `receipts.ftl` 的展开行第一列是**这一行将拿到的图**
    （`shotOfLine(order, lineIndex)` + `data-scan-line-shot`，规则与 Java 的 `shotOfLine` 一致：
    第 k 行拿第 k 张，只有一张时每行都给），错位在核对时就看得见，不必等入库；
    ③ `OirScan.picturesShortfallNote(mine, articles)`：图比明细**少**时往第一张单的 `note` 里加
    “页面上印了 N 张商品图，却读出 M 条明细”（`addNote` 与已有 note 用“；”拼，别覆盖），
    页面「状态」列于是显示“请核对”。图比明细**多**不算问题（推荐位的广告卡），不提示。
    单测 `warnsWhenThePagePrintsFewerPicturesThanArticles` 钉住“相等/更多不提示、更少才提示、note 叠加”。
  ⑮ **核对表的图要换行，不能并成一长条（Step 179n）**：一个块买十件东西就印十张图，并排在「图」列里
    会把整行的数字挤出屏幕。现在 `showOrders` 把图放进 `<div class="shots">`（`mfg.css`：flex + wrap、
    `width: 190px`（不是 max-width）、每张 60px + `box-sizing: border-box` → 一行 3 张，多了往下排）；
    展开的明细表里每行那张图是 48px（`img.shot[data-scan-line-shot]`），只为和这一行对一眼。`mfg.css?v=5`。
    **两个坑都踩过**：① 用 `max-width` 时表格比窗口宽，浏览器把这一列压到最小内容宽（一张图的宽），
    于是真机上是“一列到底”（用户截图报的）；改成固定 `width` 才成为这一列的最小宽度。
    ② `img` 的 `border: 1px` 是 content-box 的，60px 的图实际占 62px，三张塞不进 190 → 只有 2 列；
    `.shots img.shot` 必须带 `box-sizing: border-box`。看效果用 `shoot-real.bat`（1440 宽 + 长状态文字，
    靠它才能复现“一列到底”；`shoot-layout.bat` 是宽窗口的旧版本）。巡检里那条断言查的是
    “页面用了 `stack.className = 'shots'`”
    且 css 里有 `.shots img.shot`。
  ⑯ **再粘一张图要先把旧结果清掉（Step 179p）**：核对表、汇总行、“已入库”状态都是上一张图读出来的，
    留着就会让人拿新图去导旧结果。`receipts.ftl` 里 `forget()` 清 `orders` / `#scanOrderRows` /
    隐藏 `#scanOrders` / 按钮文字 / `window.orderScanId`（不然下一批到货单的原图指针会指向上一次的截图），
    在 `take()`（选文件 / 粘贴 / 拖入都走它）和点「识别并核对」时各调一次。
    **别把 `scanHint` 一起清**：`take()` 紧接着要写“已粘贴截图：…”。
    页面脚本的语法不用浏览器就能查：`%TEMP%\jup\js-check\check-pages.ps1` 取几个渲染后的页面、
    把内联 `<script>` 拆出来跑 `node --check`（结果写 `F:\build-ofbiz\js-check.txt`），改完 `.ftl` 里的脚本跑一下。
  ⑰ **列表末尾的「猜你喜欢」网格不是订单（Step 179q）**：一张 5 单的页面上，最后一单被读成 4 行
    （真值是 1 行 ×5），多出来的 3 行是推荐区的三个标题，配的图也是推荐卡。两道：
    ① `tailCutOf` 的 `room` 原来取**最大**的按钮间距 —— 那个页面第一单 11 件商品、块高 8000+，
    于是 `from = lastButton + 8000` 超出画面，函数直接返回页面高度（**等于不切**），整块推荐区留在最后一段里。
    现在取**中位数**（`apart` 排序取中）与 `blockHeightOf` 的较大值；
    ② `OirShots.stripStartOf` / `sharesRows`：推荐卡**并排**（三到四张共享行范围），订单的商品图**上下排**，
    所以切段时 `stripTop`（第一处两张图共用行）盖掉 `tailCut`，发图时 `OirScan.withoutStrips` 只留 strip 以上的图。
    **两条都要留着**：截图里推荐卡的图常常没加载完（白色占位），那时 `stripStartOf` 量不出图，只有 `tailCut` 兜。
    单测 `tellsAStripOfCardsFromTheArticlesOfAnOrder`。实测（25 那张 5 单页）：最后一单恢复成 1 行、qty 10（x5 × 一包 2 个）。
  ⑱ **拆包出来的子批次用父批次的图（Step 179r）**：一包 130 种 ×20 只电阻拆成 130 个批次后，每个子批次都该显示
    “这一包长什么样”——它自己从没上过购物单，没有自己的图。做法是**查的时候继承**，不新存字段：
    `shotOfLot`（批次 → 图）与 `shotByComponent`（料号 → 图）末尾都调 `inheritFromParents`，
    按 `MfgMaterialLot.splitFromLotId` 把父项的 id 拷给子项（链式走 5 轮、自指会停、**已有的图不覆盖**）。
    注意 `shotByComponent` 的 map 是按**料号**键的，所以链要换算成“子料号 → 父料号”（父批次和子批次是两个料号）。
    台账行上加了 `data-split-child="<父批次>"` 给巡检断言用。实测（开发实例）：262 个拆包子批次里 132 个有图，
    另 130 个的父批次本身没图；`LOT-261030-150` 与它的子批次 `LOT-261030-292` 是同一个 `SCAN-…`。
    单测 `letsThePartsOfASplitParcelShowThePictureOfTheParcel`。
  ⑲ **行内四个动作改完停在这—行（Step 179s）**：用户报“改了一条 Lot 记录后，返回的页面只有这条信息，
    没有了修改的 lot 的详细信息”。根因不是页面画错了，是**回到的列表里根本没有那一行**：台账按
    `-createdStamp` 排、还会翻页，旧做法 `keepView` 把读者原来的 `search`（`sot23-6` 那种 20+ 行）和 `page` 原样带回来，
    刚改的那一行在第 2 页之外，于是页面上只剩一句绿字。现在 `MfgStockServices.narrowToTheLot(result, lotId)`
    （`lotEdit` / `lotCodeChange` / `lotInspect` / `lotRecount` 末尾调）把 `search` 设成**批次号**、`page` 设成 1、
    **去掉 `componentCode`**（两个条件相与会变成 0 条），`materials.ftl` 再加一句“要回到整张台账就清空搜索再点筛选”。
    它取代了原来的 `postedAView` + “读本按这个料号筛选就把筛选跟着改”那两段（那段逻辑现在没用了）。
    巡检 `verify-m55-recount.ps1` 的断言跟着改：`search=` 现在是**批次号**、`page=1`、`pageSize` 照旧。
    **同时修了 m55 三个一直红着的老问题**（不是这次改动引起的）：① 取批次号的正则用 `LOT-[0-9]{6}-[0-9]+`
    取全页**第一个**，而拆包框的 `placeholder="LOT-261025-844"` 就在表格前面——一律改成从
    `data-lot-row="(LOT-…)"` 取；② “名称为空沿用原批次名称”那条断言拿 `1/4W resistor pack` 去比，
    而页面里 `/` 是 `&#x2f;`（老实体坑），改比 `resistor pack`；③ “没数量的行被拒”那行原来写成
    `料号,名称,1`（三格，是合法的），改成两格 `料号,名称`。
  ⑳ **`mfgLotSave` 的 `amount` 从来没在描述符里声明过（Step 179s 顺手修的）**：`lotSave` 里写着    “金额精确、单价列只留两位小数”，可 `stock-services.xml` 只声明了 `unitPrice`——`ModelService` 把没声明的 IN 静默丢掉，
    于是**按金额记的批次没有单价**，再拆包时子批次单价是 `0`（m55 一直在报 `0.0000` / `0.3250`）。
    现在 `amount` 声明成 `<attribute name="amount" type="Double" mode="IN" optional="true"/>`。
    拆包的钱也改成用**实付 ÷ 数量**（`unitCost`）而不是两位小数的价格列：子批次 `receivedAmount = 数量 × unitCost`、
    单价列仍写四舍五入后的两位（`MfgInventoryDetail.unitCost` 是 `currency-amount`，存不下 0.325）。
    教训：**服务里 `context.get("x")` 读的参数，一定要在描述符里有同名 `mode="IN"`**，否则代码看着对、数据永远是空的。
  ㉑ **一块十几行：用左侧商品图数当第二意见（Step 183）**：用户报“第三个订单始终只能识别出 14 条，而实际是 15 条”——
    一张 5 单的截图，第 3 单印 15 行 0805 电容，模型稳定地只答 14 行（钱差 3.00），
    **提示词加一句“读到按钮上方那一行”没用，重发一次也没用**（两次都答 14，`finish_reason=stop`，不是被截断）；
    把那一块**单独**发一次（1302×2200 PNG）也 3 次里错 2 次——就是模型对“十几行几乎一样”会漏最后一行。
    所以给它一个**不依赖模型的数字**：块里每一行商品旁边印一张图，`OirShots.boxesOf` 已经裁出来了，**图数就是行数**
    （这一页实测：块 1/2/3/4 = 2/1/15/11 张，与行数完全一致）。`scan` 里算
    `articlesHere = OirShots.indexesWithin(shotBoxes, range)`，`whyAskAgain` 多一条 `COUNT_REASON`：
    **读出的行比图少 1~3 张**时再问一次，并在提示里把数字说出来（“This block prints 15 article rows … your
    answer has 14”）。实测同一张图 **3/3 都是 15 行、钱正好**，(26) 17 单 / (31) 20 单回归不变
    （(31) 第 1 单还从 `12/11` 变成 `12/12`）。**两个前提别去掉**：① 只在这一段**只含一个块**时算
    （多块的话图数跨块，对不上哪一块）；② **最后一段不算**（里面夹着「猜你喜欢」卡片，实测最后一块印 1 行却有 5 张图，
    照着问会让模型编出 4 行）；③ 差超过 3 张不问（页面一行印两张图时会要成两倍）。
    单测 `countsThePicturesOfABlockAgainstTheRowsItAnswered`（含“没读出任何行时不算少、差太多不算少”）。
    **试过但没用、别回头再试**：把切片缩放到 1800 / 2400 行再发（单独可救、整页仍 1/3）、
    切片也改用长提示词（1/3）、单靠“钱差 3.00”的提示重发（0/3）。
  ㉒ **数图数也救不回来时，把一块切成两半再读（Step 184）**：用户提的办法（“14 行识别一次，第 15 行之后单独识别，
    金额相加汇总”），做成**兜底**而不是替换——数图数那条先试，绝不因为它而少问一次。三个件：
    ① `readInHalves`：这一段只含一个块、图数 ≥ `SPLIT_FROM_ARTICLES`（12）、第二次问之后**还是**少行时才走。
       切点是**中间那张商品图的上边缘**（不切任何一行商品），**下半张要把块头接在顶上**（`stitchedPicture`，
       块只印一次单号/日期/店铺/实付，不接的话下半张不知道属于哪张单）；两块重叠 `HALF_OVERLAP_ROWS = 80` 行。
       两张都按 `partial` 问（接缝处允许金额对不上）。**只在收集阶段做**（`for (at…)` 那个循环里），
       **不要在 Callable 里做**：那里每个线程都会把 3434×16384 的整页解码一遍（约 225 MB），6 个线程一起就炸了。
    ② `OirOrders.joinHalves(whole, upper, lower)`：行按 `rowIdentity` 去重相加（**不能**用“料号原样 + 数量 + 金额”，
       两次读同一行的料号写法常不同）、块头取**整块**那次读数、**单数不许变多**（一条块就是一个单，
       两半各写一个号就会把一块拆成两三张单）、`rowCount` **丢掉**（每半说的是自己那张图的行数）。
       谁的钱留下：两半的明细对上实付就用两半，都对不上就用更接近的那次，剩下的交给 `tidyOrder`。
    ③ 实测：把数图数那条临时关掉单测这条路，同一张图 **4/4 次都是 15 行 38.50**（改之前 14 行 35.50 + 红字提示）；
       开着时是 3/3 的 15 行（走不到兜底），(26) 17 单、(31) 20 单回归不变。
       单测 `addsTheRowsOfTwoHalvesOfOneBlockWithoutPrintingTheSeamTwice`。
       **坑**：第一版把整块那次读数也并进“按单号分组”，两半的号少读一位就变成 3 张单（页面多一行、钱翻倍）；
       第二版并了行却没管金额，`220PF` 那一行在两次读里是 2.00 / 2.50，并出 18 行 45.00。
  ㉓ **贴完图按回车就开始识别（Step 185/186）**：用户提的（“Ctrl+V 贴图后能不能用回车触发”）。
    机制**只有一个文件**：`webapp/mfg/js/enter.js`（装饰器里紧跟 `jump.js` 加载），提供
    `mfgAskEnter(名字, 按钮, 开始函数)` / `mfgEnterDone(名字)` / `mfgEnterWaiting(名字)`；
    一个页面**只有一个** `keydown` 监听，**只在“有个块在等着”时**才动手，所以：
    ① **一次只认一个块**——贴截图与贴 xlsx 两个块都会调 `mfgAskEnter`，后贴的那个接管回车，
       不会一下把两个都启动（这正是要共用一份的原因；两块各写一份就会双双触发）；
    ② **光秃秃的回车**才算（带 Shift/Ctrl/Alt/Meta 的一律不动，Shift+Enter 仍是换行）；
    ③ 焦点在 `input`/`textarea`/`select` 里不算（「明细」框里回车是换行，订单号框里回车是提交表单）；
    ④ 焦点已经在那个按钮上时也不插手（浏览器自己会 click，否则会跑两次）；
    ⑤ `mfgEnterDone(名字)` 在**发请求之前**调，所以结果出来后回车不会把同一张图/同一个文件再发一次。
    两个块还各自 `focusButton()` / `focusImport()`（`focus({preventScroll:true})`，滚动仍交给 `jumpUnderNav`）——
    焦点落在按钮上时回车本来就能激活它，等于多一道保险；xlsx 那边“开始”是 `form.requestSubmit(button)`
    （**不能用 `form.submit()`**：那会绕过 submit 事件、走真导航，ajax 那条路就没了）。
    提示文字都跟着改了（截图块“…点「识别并核对」（或者直接按回车）”、xlsx 块“粘完直接按回车就开始导入”）。
    验法：`%TEMP%\jup\js-check\check-pages.ps1` 先 `node --check` 渲染出来的内联脚本；再用
    `js-check\enter-test3.js`（假 DOM 跑渲染出来的两个块 + `enter.js`，**21 项**：没文件时回车无效、
    贴图/贴表后焦点与 `mfgEnterWaiting` 都对、明细框里回车不触发、回车各发一次
    `/mfg/control/orderImage` / `/mfg/control/orderExcel`、结果出来后再按回车不再发、
    Shift/Ctrl/其它键无效、带文字的粘贴不拦、**先贴图再贴表只有表启动**），
    跑法 `run-enter-test.ps1`（结果写 `F:\build-ofbiz\enter-test.txt`）。巡检 m47 有 14 项静态断言（共 59 项）。
  ㉔ **列表末尾那一单的最后几行不要被截掉（Step 187）**：用户报“最后一单的最后两行经常只识别出一行，数量也错了”——
    (18).png 最后一单印四行 `2K / 100K / 100R / 5.1K`（每行 `¥1.20 x1`、规格行 `（一件100只）`，实付 4.80），
    原来只读出 3 行、钱差 1.20，第三行的数量成了 1。查下来**不是模型**，是 `tailCutOf` 把图切在了块中间：
    它原来“找不到够宽的空白带就用 `lastButton + 一个块高`”这个**猜的行**，这一单比一个块高（4 行 × ~290 行），
    于是切点落在第 3 行里——规格行被切掉（数量变 1）、第 4 行整行没了；而且**没人能发现**：
    被切掉的商品图不在这一段里，“数图数”那条第二意见也就数不到它。现在三条一起改：
    ① **以最后一张商品图当锚**：块里每一行都印一张商品图，最后一张的底边就是这一块的底，切点从
       `图底 + ROW_GAP_ROWS(60)` 之后开始找，取**第一个真空白带**（这就是这一块结束的地方）；
       没有图的页（纯文字）才退回下面两条；
    ② 找不到锚时才找“比表内最宽空白宽一倍、且 ≥ `MIN_TAIL_GAP`(300)”的带（原规则）；
    ③ **两样都没有就整张不切**（宁可多读几张推荐位的卡片——它们会把钱算不对而被标出来——
       也不能悄悄切掉一行，这条和“宁可多一行让人删，也不能吞单”是一个道理）。
    `bandAfter(blank, from, least, height)` 也修了一处：**切点可以从带子中间开始**（`from` 常常正好落在
    “图底 + 60”的空白里），原来要求“带子的起点 ≥ from”，于是把最该用的那条带跳过去了（踩了三轮才看出来）。
    实测 (18).png 连跑 3 次：最后一单都是 **4 行 / 4.80**（改之前 3 行 / 3.60 + 红字提示），单号也不再少一位；
    (25) 5 单（15 行那块仍是 15 行）、(26) 17 单、(31) 20 单不变。单测
    `cutsAtTheBandBelowTheLastOrderEvenWhenTheListPrintsItsRowsFarApart`（4 行的块、行距 260、带子只有 340 < 2×260）、
    `keepsTheWholePageRatherThanCutAnOrderInTwo`（页面什么都不分隔时整张保留）。**别再退回“猜一个行”**。
    同一步里还夹了一件：这一单四行的**料号**也读成了整条灰色规格行（`2K（一件100只）;1%精度;0603贴片电阻`），
    四行就成了同一个料号。现在答题里的 `code` 先过 `OirOrders.valueOfSpecLine`：取 `;` 之前、再去掉末尾
    “（50只）/ (50只)”这种半角包装量、`（` 之前的内容 → `2K`；`502035(350mah)` / `2.0mm单排8P(共8P)`
    这种自带半角括号的料号不动。两个提示词里也各补了一句（`SHORT_PROMPT` 原本根本没提 `code`，
    而分段一律用短的）。实测四行现在读成 `2K / 100K / 100K / 5.1K`（第三行页面上是 `100R`，
    模型把上一行的值抄了一遍——钱和行数都对，属模型读错，核对表里改一下）。
- **同一张单重导：行数相同就按行序覆盖，并把料号搬到旧批次上（Step 188）**：10-31 在生产重导第一张截图，
  24 张单里 **16 张并排多出一行、多出一个批次，库存翻倍**。根因：重导是**按料号**认“同一行”的，而识图这十几天
  改过料号取法（灰字规格行取开头），同一件货这次读成 `3高(V柄)带滚珠`、10-27 读成 `SK-12D02`，于是没认出来。
  现在 `receiptFromOrder` 先算 `pairsByPosition(overwrite, 已有行数, 答案行数)`：**重读（`overwrite=Y`）且
  两者行数相同**时**第 k 行配第 k 行**直接覆盖；`mergeOrderLine` 多了 `code` / `name` 两个参数，顺手把
  **新料号写到旧批次和它的发料记录上**（`renameIssuedLines`），库存留在原来那个批次里，不会分裂成两个料号。
  行数不同（这次漏读/多读一件、或单子里真有两件）仍按料号匹配，多出来的才新增、并在 `leftOverLines` 点名；
  `leftOver` 改成按**被认领的行**数（以前按料号集合算，改了料号的那行会被同时算成“已用”和“遗留”）。
  `pairsByPosition` 是纯函数、单测钉住（第二次到货、行数不等都不配对）。实测（开发实例，10 项断言）：
  先入 1 行 `AAA-CODE`，再用 `BBB-CODE` 重导 → **新增 0 行 / 覆盖 1 行**、明细仍 1 行、料号变 `BBB-CODE`、
  `BBB-CODE` 下只有 1 个批次；答案是两件商品时新增第 2 行。回归：单测 225、集成 433 全过，三套实例已发版。
  **同日清生产库（用户要求“删掉所有库存和入库批次数据再手动导入”）**：停生产 → 备份到
  `F:\build-ofbiz\backup\derby-ofbiz-prod-20261031-010858-prewipe` → ij 里删
  `MFG_INVENTORY_DETAIL`(909) / `MFG_PURCHASE_RECEIPT_LINE`(894) / `MFG_PURCHASE_RECEIPT`(525) /
  `MFG_MATERIAL_LOT`(894)（`MFG_MATERIAL_ISSUE`、`MFG_STOCK_COUNT` 本来是 0）→ 起生产。
  型号、研发 BOM、账号、识图设置都留着；**研发 BOM 的锁料记在流水里，清库后开发页会显示全部缺货**。
  教训：**“订单号是幂等键”只保证不重复建单，不保证不重复建行**；往生产重导之前先看那单已有哪些行。
- **最后一单被推荐位污染 + `moneyOfOnePack` 编钱（Step 189）**：用户报 (32).png 最后一单识别有误。真图是
  `1675157882638500570 / 佳仕通数码专营店 / 2022-09-19 / 实付 127.46 / 含运费 4.00`，**8 行**；模型读出 7~8 行，
  但把**每行印的 `¥x.xx`（单价）当成了行金额**（13.68 / 4.05 / 8.00 / 2.86 / 5.73 / 7.01 / 16.24 / 10.71，
  合计 57.34，而 `¥ × ×N` 才是 123.48 + 4.00 = 127.48），差的 70.10 又被 `moneyOfOnePack` 解释成
  “7.01 × 11 包”写成 **77.11**——账平了，钱是错的。三处改：① 两个提示词各加一句
  “×N 大于 1 时行金额一定大于它旁边的价（¥13.68 ×2 = 27.36），只有 ×1 才是那个价”；
  ② `moneyOfOnePack` 的包数**不许超过这行读到的件数**（`ceiling = min(MAX_PACKS, qty)`，
  一件里 11 包不成立）——现在这种块会保留原样并标“请核对”，不再编钱；
  ③ 最后一段也做“图数 vs 行数”的核对，条件是底部信息流**已经被切掉**（`Slices.feedCut`）。
  实测：同一张图最后一单从 7 行变 8 行、店铺/单号恢复正常、`运费 4.00` 读到了、
  只是钱仍对不上（模型坚持按单价报），页面老实标“可能漏了一件商品”。
  **试过又撤掉的：按“页码条（1 … 24 25 26 27 28）居中、上下各留空”找列表的结尾**——
  它把**一行商品的价格**（`¥5.73`，居中、也孤立）当成了页码条，切在块中间（11145），比不切更糟；
  这条页面上块与推荐位之间**没有任何一条宽空白**，`tailCutOf` 与 `stripStartOf` 都拿不到信号。
  **别再靠几何猜页码条**：要么按"四列网格"识别推荐位，要么就不要切（宁可让推荐位的商品混进来被标出来）。
  另外：`¥` 是单价这一点**每块都要按 `×N` 乘**——一页里有的块 `×N` 是件数、有的是包数，
  别再拿“块内金额已经能对上”去推另一块的口径。
- **最后一段高 8 倍 = 模型漏一行的真凶（Step 192）**：用户追问“只识别到 7 行、是不是超时”时量出来的：
  (32).png 最后一单的 8 张商品图在 **9905..12001**，而“猜你喜欢”的第一张图在 **12734**（空档 733 ≈ 1.8 个块高）。
  旧代码 `lastPictureBelow` 取“最后一个按钮以下最低的那张图”= **16382**（推荐位的图），于是
  `from` 被推到页面末尾、`bandAfter` 找不到空档 → **整页不切**，最后一段变成 **9278..16384 = 7106 行**
  （其它段 ~900 行）——模型读这么长的一段就漏掉第 8 行，而且“图数 vs 行数”那条第二意见也数不到
  （那段里图片数远多于行数，被 `MAX_ARTICLES_MISSING` 挡掉）。
  现在 `lastArticlePictureBottom(boxes, after, blockHeight)`：从最后一个按钮往上 `ROW_GAP_ROWS` 开始，
  按顺序取商品图，**遇到第一处大于一个块高的空档就停**（那之后是推荐卡），于是 `tailCutOf` 切在
  **12061**，最后一段 2783 行、信息流被切掉，`articlesHere` 也能数到 8 张图。
  实测同一张图：最后一单从 7 行变 **8 行 / 123.48 / 运费 4.00 / 核对通过**（金额 27.36/8.10/8.00/2.86/
  11.46/28.04/16.24/21.42，单号与店铺都对）。**别再退回“最后一个按钮以下最低的图”**。
  同一步还夹了一件：料号读成店铺承诺（`7天无理由退货`、`退货宝`）的两行，`valueOfSpecLine` 现在会剥掉
  开头的承诺词，剥空了就回落到标题（`SHOP_PROMISE`）。
- **并行数 6 → 10：长页面快四成，短页面不受影响（Step 195）**：用户要求“增大并行数吧，10，看看效果”。
  `OirScan.MAX_PARALLEL = 10`（19 段的 (32).png 从 4 波变 2 波）。实测同一张 3434×16384 的图：
  **12.3 s / 11.3 s**（6 时是 17.5~24 s），两次都是 **19 单、0 张钱对不上**，最后一单仍是 8 行 / 123.48 / 运费 4.00；
  日志 `19 slices at most 10 at a time`，重试次数没变多（1 段重试 2 次）。
  只有 5 段的 (25).png 用不到第 7~10 个线程，仍是 22~24 s——**并行数只对“段数多于并行数”的图有用**。
  那一页第三单（15 行 0805 电容）依然时好时坏：5 次里 15/15/14/15/14 行、货款 37.50 或 35.50（实付 38.50），
  跟并行数无关——第 2 次答出 15 行但**一行一个料号全是 `0805`**，按 `answerScore` 的“料号项”输给 14 行那份，
  两半读取这次也只并出 14 行。**下一步若要治这一块，方向是“按行位置把两份答案拼起来”**（行数对的那份取行、
  料号对的那份取料号），不是再调并行数，也不是放宽 `answerScore` 的料号项。
  三个实例都已发版，`javap -constants` 逐个确认 `MAX_PARALLEL = 10`。
- **15 行料号全是 `0805`：把那个词点名、让它读后面的值（Step 196）**：用户要求“15 行这个必须做对，
  既然是 15 行料号都是 0805，把 0805 去掉继续识别”。根因不是切段，是**提示词自己教错了**——
  长/短两个提示词都写着“code = 灰行开头的值”，而这一块的灰行是 `0805 680PF 681K 10% 50V 50个`，
  开头正好是封装尺寸。四处一起改：
  ① 两个提示词各加一句“灰行以封装尺寸（0201/0402/0603/0805/1206/1210）开头时，**不能只写那个尺寸**，
  `0805 680PF 681K 10% 50V 50个` 的料号是 `680PF 681K`”，短提示词那句是“把它后面的写上去”；
  ② `OirOrders.sharedCodeOf` 返回“这一块每一行都写同一个料号”的那个词，`codesDoNotTellTheRowsApart`
  改成它的包装；`OirScan` 的重问提示因此能**点名**：“你的答案给了每一行同一个 `0805`，`0805` 是灰行开头的
  封装尺寸，不是料，把去掉它之后的内容写上去”。
  **这个词是从答案里读出来的，代码里没有写死任何料号**：`0805` 只出现在 javadoc、注释和提示词示例里，
  判断路径一次都没跟它比较过。提示里“这是封装尺寸”那句话也是**有条件**的——`looksLikeAPackageSize(词)`
  为真（3~4 位纯数字 `\d{3,4}`，`2010`/`1812` 也算，不按尺寸清单写死）才这么解释，否则只说
  “每一行要写自己那条灰行的值”。改这里别再往代码里塞具体料号（Step 197 用户专门问过一次）；
  ③ **“料号不区分行”这条理由可以多问一次**：大块（`articlesHere ≥ 12`）原本封顶 2 次，
  现在只有这条理由能把上限用到 3（`attempts++`，`ceiling` 记住原上限）；大块重问**继续用长提示词**
  （短提示词正是那个把 15 行都写成 0805 的）；
  ④ **打分把“行数对不对”算进去**：`answerScore(orders, seen, articlesHere)`——单块且 `rows == articlesHere` 加 60、
  少行减 60。以前 15 行（全 0805，1652 分）输给 14 行（料号齐全，1654 分），现在是 1712 : 1594 反过来。
  两条教训：**少一行是料少了，比料号写错更严重**；`articlesHere` 是图里数出来的、不是模型的意见。
  实测（25).png 第三单 **4/4 都是 15 行 / 38.50 = 实付 / 无提示**（改之前 15/15/14/15/14 行、货款 37.50 或 35.50），
  单次 **15.9~18.6 s**（改之前 22~24 s，因为不再反复重问 + 不再走两半）；(32).png 回归 **19 单、0 张对不上**、
  最后一单仍 8 行 / 123.48、**12.2 s**。
  顺带：`settleNumbers` 只在**两次读数位数相同（真的判不出来）**时才写“单号两遍读数不一致”那条提示；
  位数能判的（19 位 vs 18 位）已经不写了——那条提示原来在 (25).png 每次扫描都冒出来。
  单测新增 `namesTheWordEveryRowOfTheBlockWasAnsweredWith` / `prefersTheAnswerThatReachesThePictures`，
  `settlesTheOrderNumberWithTheLengthThePagePrintsAt` 跟着改成“位数判定的那两种都不写提示”。
- **一行被“数图数”逼成了两行（Step 198）**：用户报 `buyertrade…itemlist.png` 第一单“实际只有一行，识别出来是两行”。
  对着截图看得很清楚：那一块只印一行 `¥0.20 x10`（实付 3.98、含运费 2.00）。
  真凶是**这一页在订单列表里插了一排「猜你喜欢」卡片**，第一张卡片的左边缘正好和商品图那一列对齐
  （`boxesOf` 只认那一列，所以 27 张图 = 26 块 + 1 张广告卡），于是这一段 `articlesHere = 2`。
  Step 196 的“数图数”规则于是**告诉模型这一块有 2 行**，第 2 次答出了「标题 + 空数量 + 1.98」的假行，
  而打分（行数×10 + 数图数 ±60）让 1582 分的假行赢了 1451 分的真行 —— **我们自己把它逼出来的**。
  两处收紧，都是“宁可少信一条信号”：① `answerScore` 里**有读不出来的行（空数量/空金额）先 −100，
  而且这条答案拿不到“数图数”的加分**——凑出来的行不算读到了那一行；
  ② `whyAskAgain` 里 **行数已经和实付对得上时不再按图数要行**（`printsMoreArticles(...) && !anyTotalsDisagree(...)`）——
  图数对、钱对得上，多数是图数把广告卡数进去了；`anyUnreadable` 也挪到数图数**前面**，先点名空行。
  实测这张图 2/2 次第一单都是 **1 行**、26 单、账目 gap 全部 ≤ 6 分；回归 (25) 15 行 / 38.50、
  (32) 19 单 / 0 对不上 / 最后一单 8 行 123.48 不变。
  **这一单的运费仍然没读到**（模型没报 含运费 2.00），Step 132 的“单行 = 实付 − 运费”于是把 3.98 全记在货款上：
  总额对、**拆分不对**（单价会翻倍、运费 0）。要修得加一条“单价×数量之外剩下的记运费”，
  但那正是 Step 92/94 撤掉的规则（它会把漏读的商品藏成运费），且需要区分“模型报的是单价还是整行钱”，
  所以先没动——要动得单独评估。
  **用户后来确认那条是截图裁掉的**：(5).png 里同一单 `含运费: ¥2.00` 在，读到 **1 行 / 货款 2.00 / 运费 2.00 /
  优惠 0.02 / 实付 3.98**，账目对得上，所以这不是识别问题。那 0.02 是页面把 0.198 印成 `¥0.20` 的舍入，
  被 `checkOrderTotals` 的恒等式（实付 = 货款 + 运费 − 优惠）记成了优惠；不影响总量。
- **“两块明细一模一样”要同一天才算抄（Step 199）**：(5).png 里第 11、23 张单都是 `PCB打样`、都 21.00，
  但下单日一个 2026-10-10、一个 2026-09-24 —— 是同一家店买了两次。`moneyKeyOf` 只看数量/金额/实付/运费，
  于是给第 23 张单加了“抄错了”的提示（假警报）。现在 `OirScan.sameDay(one, two)`：**两边都读到日期且相同**
  才提示，日期没读到的保持提示（宁可提示，不可吞单）。实测这张图提示从 3 条降到 **2 条（都是退款单）**。
  **这条不影响 `foldExtraReads`**（那还是只认同号）。
  同页还剩一条事实性提示：“图上有 28 个「再买一单」，这次读出 29 张单”——**28 是真的**：
  第一块的橙色主按钮是「评价」，「再买一单」是灰链接，所以 `blockCountOf` 数不到它；29 张单（29 个不重复单号）是对的。
  要消掉它得改成数块头而不是数橙按钮，暂不做。
- **29 张截图整轮回归（Step 200）**：用户把 `(5)`…`(34)` 共 29 张淘宝页当基线跑了一遍，**550 张单 / 897 行**，
  结果 **0 张钱对不上、0 行读不出来、0 个重复单号**；23 条提示全是真事（15 张退款、3 张交易关闭、
  1 条运费修正、4 条“单号两遍读数位数相同、判不出来”）。脚本 `regress-all2.ps1`（`-from/-to` 分批）
  + `summarise-regression.ps1`，结果落在 `F:\build-ofbiz\prod-import\regression\<图号>.json`。
  这一轮暴露并修掉三件：
  ① **“某一块读出的行比图里的商品图少”要能问第 3 次**：大块原本封顶 2 次，而 `(25)` 那一块 15 行有时只读 14 行、
     钱差 2.50；现在 `COUNT_REASON` 与 `CODES_REASON` 一样能把上限用满（`attempts++`）。
     实测 `(25)` 3/3 都是 15 行 / 38.50。
     **顺序也修了**：`printsMoreArticles(...) && !moneyBalances(...)` —— 钱对不上时更要按图数要行；
     钱已经对得上才跳过（Step 198 的广告卡那一条）。以前写成 `!anyTotalsDisagree`（正好反了），
     于是“缺行 + 钱不对”落到 MONEY 那条理由上、只问 2 次。
  ② **一整块金额都是 0.00 而实付有钱**：`paysNothing`（`(28)` 第 6 单，页面印 `¥0.00` + 划线 `¥1.20`）——
     但要先排除“0.00 的样品把运费当货款”，所以只有**没有运费**时才算“没读到”。
  ③ **运费比实付还多**：`(28)` 那单页面把 `含运费: ¥3.00`（划掉的、店铺标价）和 `实付款 ¥1.20` 一起印，
     模型把 3.00 当成运费。`checkOrderTotals` 现在只在**货款为 0.00**时把运费改成「实付 − 货款」并写一句提示；
     **货款不为 0 时不动**——那种差额更可能是漏了一件商品（Step 92/94 的老结论，单测 `reportsAFreightThatDoesNotAddUp` 钉着）。
  另：`(33)` 里最后一单从 7 行变 8 行也是第 3 次重问救回来的。
- **“做成 DeepSeek Harness（`dsh`）插件”评估过，结论是暂时不做（2026-10-31 用户定的）**：`dsh` 确实存在
  （官方开源、TypeScript + Cordis、“Everything is a Plugin”、developer preview 明确会破坏兼容；插件 = 导出
  `apply(ctx)` 的模块，`inject: ['tools']` 后 `ctx.tools.register(...)`，本地用 `cordis.yml --patch` 加载，
  npm 包里声明 `dsh.bundle` 可上插件市场）。**干净的形态是 TS 重写，而那等于把 `oir` 里 2700 行调过的规则
  （数图数、一块切两半、锚在商品图底边、`valueOfSpecLine`、金额对账…）连 224 个单测和 5 张真截图的基线一起作废**，
  所以算了。spawn `oir-cli.jar` / POST `/mfg/control/orderImage` 这两条桥也评估过（能用但不对劲：要 JVM、
  要会话 cookie、毛病散在两个语言里）。完整分析在 `docs/识图设计.md` 的 §11.1（含“什么时候再回头看”和
  “别再想的两条”）——**别再从头论证一遍，也别让插件里的模型自己看图**。
  **2026-10-31 用户又主动提了一次要做**，原以为卡在许可证上，查完发现仓库里是**三种头**（30 个 java 是 LGPL v3、
  2 个是从模板粘来的 ASF 头、24 个压根没有许可头），当天已**统一换成 Apache-2.0**（见下面那条），
  于是剩下的只有两条：真实截图含收件人信息不能进仓库；`taobao` 是注册商标 + 平台禁止自动登录抓取。
  理由记在 §11.1 末尾——**别再从头论证一遍**。
- **许可证统一 Apache-2.0（2026-10-31）**：两个组件的 **56 个 `.java`** 全部是同一个头
  （`Copyright (C) 2010-2026 Tianjin Langhua Ltd.` + Apache License 2.0），
  两个组件根目录各一份 `LICENSE`（官方 `LICENSE-2.0.txt`）与 `NOTICE`。
  改之前是：**30 个 LGPL v3**（所有 Events、`MfgOrderScan`/`MfgOrderExcel`、`oir` 三个、测试类、两个 IT）、
  **2 个 ASF 头**（`MfgAudit` / `MfgLoginEvents`）、**24 个没有头**（Step 164~174 拆出来的服务类与 `tools/oir-anchors`）。
  脚本 `%TEMP%\jup\licence-to-apache.ps1`（`-Apply` 才写盘，默认 dry run，按“第一个 `/* … */` 块”判断该替换还是该前置）。
  **以后新建文件照抄这个头**，别再粘 LGPL 或 ASF 模板；那两个 ASF 头若将来确认派生自 OFBiz 源码，要单独补出处。
  **第三方组件的清单在 `THIRD-PARTY-NOTICES.md`（两个组件各一份，Step 264 新增）**：按“是否随本组件分发”分节，
  别把平台带的东西（OFBiz、ZXing、JDK）写成“我们的第三方库”。本组件 `build.gradle` 的 `dependencies {}` 是空的；
  学习曲线那份唯一的一行是 JAMA（NIST，公共领域，`pluginLibsCompile`）。**新增任何内嵌/复制进来的第三方代码时，
  同一提交里改那份清单**（加行 + 留版权声明 + 确认不是 GPL/AGPL/SSPL）。
- **识别有超时：服务端 120 秒，页面 135 秒（Step 179f）**：`OirScan.SCAN_TIMEOUT_SECONDS = 120`，从拿图起算，
  每波 `future.get(min(SLICE_WAIT_SECONDS, secondsLeft(deadline)))`，到点就把还没回来的分段**丢掉**并取消线程池；
  已经有单就照常返回 + 消息里写“识别超时：一次最多等 120 秒，只读了 N 张单”，一张都没有就回 `code=TIMEOUT`。
  单张图的页面（只有一段）也走同一个截止时间（单独一个线程池 + `get(...)`），否则同步调用会把线程吊到 socket 超时。
  页面（`receipts.ftl`）每秒把“已等 N 秒”写进提示，并在 **135 秒**时 `AbortController.abort()`
  （`name === 'AbortError'` 显示“等了 N 秒还没有结果，已经放弃这一次”），比服务端多 15 秒，让服务端的话术优先。
  **实测**：把接口地址指到 `mock-hang.ps1`（127.0.0.1:9099，接受连接但永不回）→ **126.1 秒**后拿到
  `ok=False code=TIMEOUT`，比 120 多出的 6 秒是收尾（再来一次 `blockCountOf` 解码 + 存 11 MB 原图）。
  耗时看日志里的 `One order scan took … ms: … ms to cut N product pictures, N slices at most 6 at a time`：
  26 单长图约 20 秒（其中裁图 ~1 秒），5 单短图约 7 秒；想更快就调 `MAX_PARALLEL`，代价是被视觉服务限流时反而更慢。
- **PowerShell 写文件别用 `Set-Content -Encoding UTF8`**：PS 5.1 会带 BOM，javac 直接报
  `非法字符: '\ufeff'`（三个文件同时中招）。要改源码用 `create_file`/编辑工具，或写完后用
  `[System.IO.File]::WriteAllBytes` 去掉前 3 个字节。
- **保修**：从出货日开始算，月数在产品上（`warrantyMonths`，默认 12）- **淘宝窗口**：7 天无理由 = 签收日 + 8 天 00:00（即签收次日起 168 小时）；15 天售后 = 签收 + 15 天 23:59:59
- **买家名单**：匹配键优先买家昵称（`TB:N:nick`），因为淘宝收件手机号常被隐私号掩码；手机号必须是 11 位真号、
  带 `*` 一律拒绝；名单 12 个月自动失效；**只提示，不拦截任何法定售后**
- **UI 配色**：两个组件统一 VS Code "Dark Modern"（`:root` 变量：底 `#1f1f1f`、条 `#181818`、部件 `#252526`、
  输入 `#313131`、主色 `#0078d4`、链接 `#4daafc`、ok/warn/error `#89d185`/`#cca700`/`#f14c4c`）；
  `--border: #3a3a3a` 比 VS Code 原生 `#2b2b2b` 亮一档；`h2`/`h3` 带 `border-top` 做区块分隔；
  导航条是一行 sticky、放不下横向滚动；**一页只有一个蓝色主按钮**，表格行内按钮用深灰次要样式
- **网站图标**：源图 `F:\build-ofbiz\langhua-logo.png`（400×400 白底）→ `tools/make-icons.ps1` 把白色转透明并生成
  `logo.png`(512) / `logo-180` / `logo-nav`(96) / `logo-64` / `logo-32` 到两个组件的 `webapp/<组件>/images/`；
  `decorator.ftl` 里 `rel="icon"` ×2 + `apple-touch-icon`，导航条第一项是 `<img class="brand">`（`alt=""`，CSS `height:1.55em`）
- **导航条用 flex 居中，别再拿 `vertical-align` 手工垫（Step 209）**：用户报“左上角 logo 不够漂亮、也没有居中对齐”。
  原来 `.nav .brand` 是 `height:1.7em; vertical-align:-.42em`，而这个值要跟旁边带 `.3em` 内边距的链接按钮凑，
  永远差一点。现在 `.nav { display:flex; align-items:center }` + `.nav > * { flex:0 0 auto }`，
  logo 与每个导航项共用一条中线，横向滚动（`overflow-x:auto`）照旧。
  图片换成新增的 **`logo-nav.png`（96 px）**：26 px 显示时从 96 缩下来比 64 更清楚（高分屏上是 2× 以上）。
  **favicon 仍用完整图案（带括号）**，只有导航条这点小图挑清晰度。改完把 `mfg.css?v=8` / `lc.css?v=2` 加一，
  两个组件的 `decorator.ftl` 都要改（学习曲线也是同一套导航）。
  验法：`%TEMP%\jup\check-nav.ps1`（主页面 200、css 链接是 `?v=9`、brand 指向 `logo-nav.png`、
  css 里 `.nav` 是 flex 且 `.brand-badge` 有渐变环、旧 `-0.42em` 不再出现、图片 200 + `image/png` + 96×96），
  `check-nav-lc.ps1` 验学习曲线那一边。
- **logo 加了个领章（Step 210）**：用户要“加一点儿背景色，让 logo 显得朝气蓬勃”。图形本身是**藏青 + 橙**
  （实测 `rgb(0,0,128)` / `rgb(255,160,0)`），所以纯色底一定会吃掉其中一个：现在 `.brand-badge` 是一个
  **1.95em 的圆角小方块**，内里近白渐变（`#f8fbff → #fff3e0`）、**边框走蓝→橙的渐变环**（`border:2px transparent` +
  `background: … padding-box, linear-gradient(…) border-box`），加一层软阴影与内高光；图片缩到 1.35em 放进方块里，
  外距 .7em。**别把内里改成彩色**：那两个颜色会在自己的色相上糊掉。两个组件的 `decorator.ftl`（含改密门禁页）
  四处都要包 `<span class="brand-badge">`；`mfg.css?v=9` / `lc.css?v=3`。
  验法：`%TEMP%\jup\check-badge.ps1`（页面里带 badge 外壳、css 是 `?v=9`、`.brand-badge` 有渐变环、`.brand` 是 1.35em）。
- **登录 / 改密 / 报错这三张独立页的 logo 也套同一个领章（Step 211）**：它们不走装饰器，各自带整份 html，
  所以 `.signin-badge` 是同一套写法（96px、圆角 20px、蓝→橙渐变环、图 68px），改的是 `login.ftl` /
  `changePassword.ftl` / `error.ftl`（两个组件各三份）。**这三张页面的 `<link>` 版本号是各自写死的**，
  跟装饰器里的 `?v=` 不是同一个数——现在统一成 **mfg 全部 `?v=10`、学习曲线全部 `?v=6`**（以后改 css 只加这两个数，
  别只改装饰器，否则登录页会用缓存里的旧样式）。验法：`%TEMP%\jup\check-signin-logo.ps1`（登录页 200、
  带 `signin-badge` 外壳、css 版本号、`.signin-logo` 是 68px）。
- **登录页那块内里改成“正中白、四边透色”（Step 212）**：用户要“背景用渐变的白色，整条从左到右、
  从上到下，正中是白色”。做法是**两层半透明方向渐变叠在一层不透明白底上**：`90deg` 与 `180deg` 各一条
  `rgba(47,124,246,.5) → 透明@50% → rgba(255,160,0,.5)`，下面压 `linear-gradient(#fff,#fff)`，
  最后仍是 `border-box` 的蓝→橙渐变环；四层一起写 `background-clip: padding-box, padding-box, padding-box, border-box`。
  **不能写成一个对角 `135deg` 渐变**：那样只有一条轴上“中间是白”，另一条轴两端都是同一个颜色。
  也别把白底那层删掉——半透明层没有白底会直接透出深色卡片，正中就不是白的。
  `.brand-badge`（导航条那个小方块）仍用 Step 210 的近白对角渐变，两者不是同一份样式，改的时候别混。
  改完 `mfg.css?v=11` / `lc.css?v=7`（**五处 `<link>` 全要加**：decorator / login / changePassword /
  error / forgotPassword，两个组件共十个模板，用脚本统一改，别手点）。验法仍是  `%TEMP%\jup\check-signin-logo.ps1`（断言 `90deg` 那条、`180deg` 那条、四段 `background-clip`、`signin-logo` 68px），
  想看图就直接用 Edge headless 拍：
  `& "$env:ProgramFiles(x86)\Microsoft\Edge\Application\msedge.exe" --headless=new --screenshot=… http://localhost:8095/mfg/control/login`
  （开发实例是自签 https，headless 拍不了；测试实例 8095 是 http）。
- **登录页那块不再是方块，而是卡片顶上的一条通栏（Step 213）**：用户说“横线所画的部分都是这个背景色，
  去掉 logo 的圆角方框拘束”——也就是**方块撤掉，渐变铺满卡片顶部那一条**，logo 直接压在带上。
  做法：`.signin-badge` 保留 flex 居中，但去掉 `width/height: 96px`、圆角 20px 和 2px 渐变环，
  改成 `margin: -1.7em -1.9em 1.1em`（吃进 `.signin-card` 的 `padding: 1.7em 1.9em`，于是带上、左、右
  都顶到卡片边）+ `padding: 20px 0 18px` + `border-radius: 9px 9px 0 0`（嵌在卡片 10px 圆角、1px 边框里），
  底下留一条 `inset 0 -1px 0 rgba(0,0,0,.28)` 当分隔线。渐变还是那三层（横 + 竖 + 白底），
  但**横向那条从 .5 加到 .62**——带子变宽以后 .5 在两端的蓝/橙太淡。
  **卡片一改 padding 就要跟着改那个负 margin**（`.signin-card-wide` 用的是同一套 padding，所以两边都对），
  别把它写成固定像素。带子上的 logo 仍是 68px（`.signin-logo`）。
  改完 `mfg.css?v=12` / `lc.css?v=8`；验法 `%TEMP%\jup\check-signin-logo.ps1` 现在断言
  `margin: -1.7em -1.9em 1.1em`（通栏）与 `.signin-badge` 里**没有** `width: 96px`（方块已撤）。
- **渐变改成整张卡片、一路铺到底（Step 214/215）**：用户先要“渐变从上到下铺满，下面是黑色”，
  随后又说“渐变中断的比较突然，改成从上到下都是渐变”。所以**渐变不再挂在 `.signin-badge` 上，而是整张
  `.signin-card` 的背景**，四层从下往上：白底 → 竖向品牌色（.38）→ 横向品牌色（蓝左橙右 .62）→
  **黑纱**（`rgba(0,0,0,0) 0px → 0 165px → .62@260px → .85@330px → #000 100%`）。黑纱从标题下面才开始，
  但**一直拉到 100%**，所以黑是“走到底”的、不会在某一行突然变平（那正是第二步被否掉的地方）。
  `.signin-badge` 现在只剩 flex 居中 + `margin: 0 0 1.1em`，logo 68px 直接压在卡片顶上。
  **文字颜色跟着调**：标题/副标题在亮区，改成深色（`#16202c` / `rgba(22,32,44,.62)`）；
  表单标签 `.signin-field` 从 `--fg-muted` 提到 `#dcdcdc`（它正好落在灰的那一段）；
  输入框、按钮、底部提示本来就在深色区，不动。`.signin-sub` 的 `margin-bottom` 给到 **6em**——
  那段空隙就是渐变落黑的地方，别改小，否则标签又落到灰区。
  **改这几个像素断点前先想清楚**：黑纱来得太晚（比如 0@170/.42@280/.72@350 那版试过）= 表单区一片灰糊，
  来得太早且直接到底（`#000 250px` 那版）= 用户说的“中断突然”。现在是“165 起、260 到六成、330 到八成半、之后慢慢到黑”。
  验法同上，`check-signin-logo.ps1` 现在断言 `card ramp`（那串断点）、`white mid`、`dark title`、
  `no tile`（`.signin-badge` 里没有 background）；版本号是 `mfg.css?v=14` / `lc.css?v=10`。
- **登录区改成“宣纸 + 朱砂”的符箓样子（Step 216）**：用户说“不落黑了，感觉落黑不好看，花石箓那一行换成朱红色，
  让这个登录区更有中国古代道家符箓的感觉”。所以 214/215 的黑纱与灰字一套**全部作废**，三张独立页现在是：
  **米色宣纸卡片**（`--paper` → `--paper-mid` → `--paper-low` 竖向渐变，永不落黑）+ **朱砂内框**
  （`.signin-card::before`，`inset: 7px`，`rgba(195,39,43,.42)`）+ **朱红标题**（`--cinnabar: #c3272b`，
  楷体 `KaiTi/STKaiti/楷体`，字距 .09em）+ **标题下面的印章**（`<span class="seal">箓</span>`，只在两张
  `login.ftl` 里，`display:block; width:1.9em; margin:.55em auto`）+ 墨色标签/暖白输入框/朱红按钮。
  调色板是 `body.signin` 上的 8 个局部变量（`--paper*` / `--cinnabar*` / `--ink*`），只作用于这三张页。
  **坑**：① 印章一开始写成 `inline-block`，标题一行放不下就折到下一行、看着像多了一个红点——必须 `display:block`
  自己占一行；② `code` 有全局深色底（`--bg-widget`），纸面上就成了黑补丁，要 `body.signin code` 改回纸色；
  ③ 链接同理，全局 `--link` 是蓝色，`body.signin a` 改成朱红；④ `.signin-sub` 的 6em 大空隙是给黑纱留的，
  没有黑纱以后收回 1.4em。
  改完 `mfg.css?v=15` / `lc.css?v=11`；`check-signin-logo.ps1` 现在断言 `paper card`、`no black`（卡片规则里
  **不能**再出现 `#000000`）、`cinnabar`、`red frame`、`red action`、`seal`（登录页 h1 里的那个 span）。
  **Step 217 用户把印章和楷体都去掉了**：“印章去掉吧，花石箓那一行不用楷体，用之前的字体更好”——
  所以 `.seal` 那条 CSS 与两个 `login.ftl` 里的 span 都删了，`h1` 只留朱红 + `.09em` 字距（字体回到全局无衬线）。
  以后想再加回来：span + `.signin-card h1 .seal` 那段（`display:block`，别用 inline-block），字体那句在 h1 里。
  现在 `check-signin-logo.ps1` 断言的是 `plain font`（h1 里**没有** `font-family`）与 `seal` 为 **false**；
  版本号 `mfg.css?v=16` / `lc.css?v=12`。
- **边框换成用户选的云纹（Step 221）**：用户给了 `D:\Downloads\云纹.svg`（`viewBox="0 0 2210 1024"`，
  3 个 `path`，填充 `#e0bc9c`），要求“宽度 1.8mm、一正一反拼接、云纹也跟着呼吸”。
  做法：**每个组件生成四张平铺图**（`webapp/<组件>/images/cloud-{top,bottom,left,right}.svg`），
  每张 = 原图 + 它沿走向的镜像（`<g transform="translate(4420,0) scale(-1,1)">`），所以铺出来是一正一反；
  下边上下镜像（`scale(1,-1)`），左右把整张双联图转 90°（`translate(0,4420) rotate(-90)` / `translate(1024,0) rotate(90)`）。
  CSS：`.signin-card::after` 四层 `background-image`（`url(../images/cloud-*.svg?v=1)`），
  `background-repeat: repeat-x, repeat-x, repeat-y, repeat-y`，`background-size: auto 1.8mm` / `1.8mm auto`，
  `inset: 4px`；`.signin-card::before`（朱砂细线）挪到 `inset: 12px` 给它让位；两者都跑 `signin-breathe`
  （`opacity: .62 → 1`，6 s）。**原来那道沿框走的流光去掉了**（`::after` 现在被云纹占用，`@property --signin-flow`
  与 `@keyframes signin-flow` 一并删掉）。
  **踩的两个坑**：① **PowerShell 5.1 按 ANSI 读 `.ps1`**，把 here-string 里的中文注释写成了乱码
  （`浜戠汗`），而且我“吞掉媒体查询结尾大括号”的逻辑只前进了一个字符，留下 `}}`——于是后面的
  `.signin-card-wide` 被挤出规则外，**报错页的 560px 宽卡片变成了 322px**。现在的做法：替换块单独放一个
  UTF-8 文件、用 `[System.IO.File]::ReadAllText(..., UTF8)` 读；结尾用循环吞掉所有 `}` 和空白；
  改完**数一遍 `{` 和 `}` 是否相等**（本次 168/168、95/95）。② 中文文件名不能写进 `.ps1`（同样被 ANSI 读坏，
  会报“找不到文件”），选源文件改成按 `viewBox="0 0 2210 1024"` 在 `D:\Downloads\*.svg` 里找。
  `check-signin-logo.ps1` 断言改成 `red frame`（`inset: 12px`）、`breathes`、`cloud band`（`url(../images/cloud-top.svg?v=2)`
  + `background-size: auto 1.8mm`）与 `cloud tile`（两张图都要 200）；版本号 `mfg.css?v=21` / `lc.css?v=17`。
  **Step 222 的更正**：用户说“一正一反，反是指水平和垂直都做镜像，不是只做一个方向”——所以镜像那半个是
  `translate(W2,H) scale(-1,-1)`（**180° 翻转**），不是 `scale(-1,1)`。四张图重新生成，CSS 里的
  `?v=1` 也跟着改成 `?v=2`（**铺图换了必须换 URL**，否则浏览器拿缓存里的旧图）。
  **Step 223/224 把边距收到 0**：用户先要“上下左右的边距都改成 0”，再要“云纹跟内侧朱砂线的间距也调成 0”，
  所以 `.signin-card::after` 是 `inset: 0`（`border-radius: 9px`，正好嵌在卡片 10px 圆角、1px 边框里），
  `.signin-card::before`（朱砂线）变成 `inset: 1.8mm`——**它的 1.8mm 就是云纹带的宽度**，两条线于是严丝合缝地
  贴在一起。`check-signin-logo.ps1` 的 `red frame` 断言跟着改成 `inset: 1.8mm`。
  **Step 225 让云纹“一个压一个”**：用户要“云纹间距改为 −0.26mm，紧密衔接”。做法与位置无关，改的是**平铺周期**：
  `make-cloud-tiles.ps1` 里 `$overlap = 148`（1.8mm 高时 0.26mm ≈ 148 个 viewBox 单位），
  `$Wt = $W2 - $overlap`，镜像那半个从 `$Wt` 起画，于是两段云纹自然重叠 0.26mm。
  **但这版是错的，Step 226 才发现**（见下一条）：图本身有留白，重叠被留白吃掉了。
  **Step 226 先裁掉图自己的留白，再按“步距 = 墨迹宽 − 重叠”铺**：用户回“间距还是大了，似乎不是 −0.26mm”。
  量了一下素材：`2210×1024` 里**墨迹只有 x=58..2134（宽 2076）**，左右各留 58 / 76 个单位的白，
  两个单位一叠就是 **134 单位 = 0.24mm** 的洞——148 的重叠减掉它就只剩 0.02mm，而**平铺接缝那一处没被减**，
  于是接缝一直是 0.24mm 的缝：看起来就是“一段紧一段松、间距还是大”。
  现在：① `$cropX = 58`、`$inkW = 2076`，每份图案先 `translate(-58,0)` 把墨迹挪到原点；
  ② `$pitch = $inkW - $overlap`（1928），**所有接缝用同一个步距**，不再有“里面紧、接缝松”；
  ③ 最后一份会越出图边，所以**再画一份左移一整个平铺宽的“尾巴”**（`$Bp`），接缝才无缝：
  一张图 = `B' + A + B`（三个副本），`$Wt = 2 × $pitch`（3856）。
  四张图变成 `3856×1024` / `1024×3856`，`?v=3 → ?v=4`，样式表 `mfg.css?v=25` / `lc.css?v=21`。
  **改 `$cropX` / `$inkW` 前先重新量**：`F:\build-ofbiz\shots\one.svg`（单份图案）→ 2 倍渲染 → 逐列找墨迹边界；
  量错就会出现“有的地方叠、有的地方空”。
  想调松紧只改 `$overlap` 一个数（0 = 首尾相接，148 = 0.26mm 重叠，再大就会挤掉云头）。
  **Step 227 把重叠量改成“量出来的” 16 单位（0.03mm）**：用户放大截图指着接缝说“新的位置压过了，
  理想情况是这个地方的间距为 0”——那两条斜线的**水平**距离归零才是“刚好接上”，`148` 是把它们推过去 132 单位、
  看成了交叉。量法见 `%TEMP%\jup\measure-gap.ps1`：把一份图案和它的镜像各渲染成 1:1 的 PNG，
  逐行取 `A 的最右墨迹 − B 的最左墨迹`，**最大值就是“刚好相碰”的步距**（本次 2060，即重叠 16）。
  现在 `$overlap = 16`（另留 `$touchGap` 可加一两单位留发丝缝）、`$pitch = 2060`、`$Wt = 4120`，
  四张图 `4120×1024` / `1024×4120`，`?v=4 → ?v=5`，样式表 `mfg.css?v=26` / `lc.css?v=22`。
  **别再凭“毫米”猜重叠量**：斜线接缝该不该压、压多少，只有量出来的那个步距说了算。
  另外 `?v=` **不是文件版本**——服务器一律发同一份 `cloud-top.svg`，要对比新旧必须换**文件名**
  （当时的对比页 `images/cloud-compare.html` 只在实例里，没进仓库）。
  **Step 228 换成“左右镜像”，间距 0（180 度翻转根本接不上）**：用户放大截图说“你对齐的线错了”——
  查下来不是步距问题，是**翻转方式**错了：180 度翻转把云尾也翻到另一个高度，实测平铺图左右两列墨迹
  分别是 `568-705` 与 `319-456`（`measure-seam.ps1` 逐列打印），**无论怎么平移都接不上**，于是每个接缝
  都留一截“断头”。改成**只做左右镜像**（`scale(-1,1)`，不是 `scale(-1,-1)`）：云尾留在同一高度，
  而裁过留白的图案左右两缘本来就有墨，所以**步距 = 墨迹宽（2076）**时正好“间距 0”，接缝是对称的云谷。
  现在 `$overlap = 0`、`$pitch = 2076`、`$Wt = 4152`（不再需要那份“尾巴”副本，`$Bp` 只在重叠时才生成），
  四张图 `4152×1024` / `1024×4152`，`?v=5 → ?v=6`，样式表 `mfg.css?v=27` / `lc.css?v=23`。
  **验法**：把一张图按 1:1 渲染，打印**首列与末列**的墨迹区间，必须一致（V2 是 `320-453` vs `318-455`，
  180 度那版差着一整条 `370-394`）；肉眼是 8 倍放大看接缝有没有“断头”。
  **改这里之前先想清楚**：这张素材**不是**无缝图案，任何拼接都会有“云谷”这种拐点；能选的是
  “拐点＋断头”（180 度）还是“只有拐点”（左右镜像），代码里没有第三种。
  **Step 229 改用用户自己画的长云纹（`Pictures\长云纹.svg`）**：Inkscape 画的，**单位就是毫米**
  （`width="8.7397747mm" height="1.8000019mm"`，viewBox `0 0 8.7397747 1.8000019`），所以
  **不用裁白边、不用算步距**——生成器换成 `%TEMP%\jup\make-long-tiles.ps1`，原样当 1 个单位 = 1mm 用，
  CSS 的 `background-size: auto 1.8mm` 正好按原尺寸铺开。四张图各套一层：下 `translate(0,H) scale(1,-1)`、
  左 `translate(0,W) rotate(-90)`、右 `translate(H,0) rotate(90)`。
  **Step 230 用户定死“顺排、不反转不镜像、间距 −0.25mm”**：所以 `$overlap = 0.25`（毫米，就是这个数），
  `$Wt = $W - 0.25 = 8.4897747mm` 既是**步距也是平铺块长度**；块里画**三份** `<use>`（`-Wt` / 0 / `+Wt`），
  否则上一份尾巴伸进这一块的那 0.25mm 会缺一块。左右两张同理按 `1.8000019 × 8.4897747` 出。
  **别再自己改成镜像**：镜像也能接上（右缘对着自己），但用户要的是“同一个方向一直顺下去”，
  接缝靠 0.25mm 的重量**盖住**，不是靠对称。
  **只画一遍**：`<defs><g id="art">…</g></defs>` + `<use href="#art"/>`，每张图 ~35 KB。
  **Step 232 云纹改成渐变（内框色 → 外框色）**：渐变不是画在路径上的，而是**用图形当遮罩**——
  把图案里所有 `fill`（属性与 `style` 里的）洗成白色放进 `<mask>`，前面压一个**铺满整块的渐变矩形**，
  于是云纹的颜色由矩形决定、形状仍由原图决定（`<rect fill="url(#bandGradient)" mask="url(#bandMask)"/>`）。
  两端颜色是生成器顶上的两个变量：`$innerColour = '#c3272b'`（`--cinnabar`，那条 `inset: 1.8mm` 的朱砂细线）、
  `$outerColour = '#dcc69c'`（`--paper-edge`，卡片自己的 1px 边框）——**改调色板时这两个数要跟着改**。
  方向靠事实保证：块的本地 `y=0` 是**卡片外侧**、`y=1.8mm` 是**内侧**，所以渐变 `y1=0 → y2=H` 写成
  “外 → 内”；下边那张 `scale(1,-1)`、左右两张 `rotate(±90)` 都带着渐变一起转，所以四面朝向天然一致。
  版本：图 `?v=10`、`mfg.css?v=31` / `lc.css?v=27`。
  **Step 233 四个角不再互相压（云纹“自然转弯”）**：原来是四个背景层直接铺满，两条带子在每个 1.8mm 的角上
  **叠着画**，放大看就是一团交叉的墨。现在是**上面/下面两条占角**（`repeat-x` 铺满整个宽度，卡片 10px 圆角
  会把它们裁成弧形，等于带子转过弯），**左右两条让位**：`.signin-frame::after` 加 `clip-path: inset(1.8mm 0)`，
  上下各截掉 1.8mm，正好塞在上下两条带子底下。**用 clip 而不是改 `background-size` 的高度**——
  后者会把图案拉扁（试过，竖条变胖）。**也别用 45° 斜接**（八边形 `polygon()`）：那样两条带子在对角线上
  硬碰、笔画被削平，看着更碎。
  四张图搬到新元素 `.signin-frame` 上（`login` / `changePassword` / `error` / `forgotPassword` 四个模板的
  `<main class="signin-card">` 里都加了一行 `<span class="signin-frame" aria-hidden="true"></span>`），
  `::before` 画上下、`::after` 画左右，两者都跑 `signin-breathe`。
  **Step 234 把硬切改成渐隐**：`clip-path: inset(1.8mm 0)` 那个断口放大看是“一刀切”，改成
  `mask-image: linear-gradient(180deg, transparent 1.8mm, #000 4.2mm, #000 calc(100% - 4.2mm), transparent calc(100% - 1.8mm))`，
  左右两条在离角 ~2.4mm 处就淡到全透明，眼睛读到的就是“上下那条带子转过弯”。
  **照样是遮罩元素、不是缩 `background-size`**（缩会拉扁图案）。
  想做“把云纹当 pattern 铺到圆角矩形路径上”（一笔画完四边）没做成：SVG 的 `pattern` 只能平铺复复制，
  `patternTransform` 不会沿着路径弯；真要在路径上铺，得先把图案**烘成沿弧线弯曲的新图形**（逐条切片旋转，
  内外弧长比差 25%，硬切会有缺口），代价远大于收益——**已评估，放弃**。
  **Step 235 四个角改用用户画的角花（`Pictures\圆角.svg`）**：1.634×1.380mm 的一朵卷云，墨迹**贴满整个 viewBox**
  （所以不用裁白边），生成器 `%TEMP%\jup\make-corner-tiles.ps1` 把它**原尺寸居中放进 1.8×1.8mm 的方格**
  （偏移 0.0828 / 0.2098mm），四张分别是原图、左右镜像、上下镜像、180°，各带**与带子相同的渐变**
  （上两个角 `y=0` 外侧、下两个角 `y=1.8` 外侧），输出 `corner-{tl,tr,bl,br}.svg`。
  同时**四条带子都退让**：`.signin-frame::before` 加 `clip-path: inset(0 1.8mm)`、`::after` 加 `inset(1.8mm 0)`，
  角花放到**空出来的 `.signin-card::after`** 上（`no-repeat`、四个角各 1.8×1.8mm、跟着 `signin-breathe` 一起呼吸）。
  这样四边不重叠、转角也不是“切一刀”，而是由角花把两个方向接起来。
  **Step 236 角花放大 10%（`$scale = 1.10`）**：原尺寸 1.634mm 宽，离带子端头还差 0.17mm 的白，
  看着像四段拼起来的；放大后 1.798×1.518mm，尾巴正好顶到 1.8mm 方格的左右边，四段就接上了。
  想再调就改 `make-corner-tiles.ps1` 里 `$scale` 一个数（1.0 = 原尺寸），改完记得把 CSS 里
  `corner-*.svg?v=` 加一。
  **改这里要同时动三处**：带子的 clip、角花的位置、以及 `.signin-card::after` 的动画（它在 reduced-motion 里也要列上）。
  版本：图 `?v=10` / 角花 `?v=2`、`mfg.css?v=36` / `lc.css?v=32`。
  **颜色**：路径属性是 `fill="#e0bc9c"`，但 Inkscape 留下的 `style="fill:#d45500"`（CSS 优先）让实际渲染
  变成**深橙 `#d45500`**——Step 232 起这些 fill 都被洗掉、改用渐变（见下一条），SVG 里不再有颜色。
  版本：图 `?v=10`、`mfg.css?v=31` / `lc.css?v=27`。
  **来源与重画（Step 264，两次更正都记下来）**：这两张图**不是自绘的**——是 iconfont.cn 下载后在 Inkscape 里改的
  （文件里每个 `<path>` 都留着 iconfont 的 `p-id` 属性，原色 `#d45500` / `#e0bc9c`）。iconfont **没有统一许可证**，
  版权归上传者、按图标库页面标明的授权条件用，我们又是把它**切碎、镜像、加渐变遮罩后随产品分发**（改编 + 再分发），
  没法确认授权就是风险。所以 Step 264 **换成自己画的**：`tools/make-cloud-tiles.js`（Node，无依赖）生成
  四张 `cloud-*.svg`，路径由程序算出、版权归本公司，`THIRD-PARTY-NOTICES.md` 第 6 节现在写“自有”。
  原来的 `Pictures\长云纹.svg` / `圆角.svg` 与 `%TEMP%\jup` 里那两个 `make-*-tiles.ps1` **都不再参与构建**，
  留着只是历史。**别再在文档里写“用户自己画的”（Step 229 那句也不对）**。
  **Step 265 全部撤掉：登录卡片现在没有任何装饰图形**——用户看过自绘的那版说“不好看，不要纹路了”，所以
  `.signin-frame` 那五条规则、八张页面里的 `<span class="signin-frame">`、两个组件里的 `cloud-*.svg` 全删了，
  `.signin-card::before` 的朱砂内框从 `inset: 1.8mm` 回到 **`inset: 7px`**（Step 219 的位置），版本
  `mfg.css?v=39` / `lc.css?v=35`（两个组件的五处 `<link>` 都加了）。`tools/make-cloud-tiles.js` 留在仓库里**只作记录**（没有样式表引用它），
  想恢复某个版本就重跑它再把 CSS 加回去。验法 `check-signin-logo.ps1`：`red frame`（inset 7px）、`no band`、
  `no frame`、`frame html`（页面里没有这个 span）、`no tiles`（`cloud-top.svg` / `corner-tl.svg` 都 404）。
  **Step 264 重画的口径**：一条带子 = 平缓正弦（周期 8.4mm、振幅 0.27mm、粗细 0.22mm）+ 浪峰/浪谷上各一个云头
  （半径 0.42→0.10、0.92 圈的螺旋，粗细收到 0.05）。**两个坑都踩过**：① 遮罩里的路径**必须写 `fill="#ffffff"`**
  （不写默认黑色，整块遮罩什么都不露，页面就是白框）；② `d` 必须包进 `<path>`，直接当 `<g>` 的文字内容写什么都不会画。
  **角花（`corner-*.svg`）整个撤掉了**：1.8mm 见方时那个卷云读成一块糊点，而带子又被 `clip-path: inset(… 1.8mm)`
  切出断头；现在四条带子直接铺到角上、靠卡片自己的 10px 圆角收边（`.signin-card::after` 与两处 `clip-path` 都删了，
  `corner-*.svg` 也从两个组件里删掉，请求它们现在 404）。
  版本：图 `?v=11`、`mfg.css?v=38` / `lc.css?v=34`（五处 `<link>` 一起改）。
  验法：`node tools/make-cloud-tiles.js` 顺手写 `%TEMP%\jup\cloud-preview.html`（放大 100 倍看曲线与接缝、
  真实 1.8mm 看粗细）；`check-signin-logo.ps1` 现在断言 `cloud band` / `four runs` / `no corners` / `runs to end` /
  `drawn tile`（`viewBox="0 0 8.4 1.8"` 且**没有** `p-id`）/ `no corner`（404）。
  截图：`shot-login-cloud.bat`（1×）与 `shot-login-cloud3x.bat` + `crop-login-cloud.ps1`（3× 裁角）。
  左/右两条是同一张 1.8×8.4 的图转 90°——`cloud-compare.html`（`make-compare.js` 生成）把它与 top 旋转版并排放，
  证明两者只差相位，不是画错。

- **出库单（Step 237）**：锁料只是把料替项目留着，**真正从货架拿走要有一张单**。开发页的
  `#devoutbound`（在「释放本项目的锁料」下面）把这一版还要用的料写成清单，仓库照单捡料，回来一次扣库存。
  - **实体**：`MfgOutbound`（`outboundId` = `OUT-yyMMdd-NN`、`projectCode`、`bomVersion`、`outboundDate`、
    `statusId`、`lineCount`、`totalQty`/`issuedQty`、`operatorName`、`note`）+ `MfgOutboundItem`
    （`outboundId` + `lineSeq` 联合主键、`componentCode` 是 **name(100)**、`componentName`、`designators`、
    `qty`、`issuedQty`）；**表不用手工建**，OFBiz 启动时自己建（日志里的 `[addColumn]`）。
    状态三个：`MfgConstants.OUT_DRAFT` / `OUT_ISSUED` / `OUT_CANCELLED`。
  - **服务**（都在 `MfgDevBomServices`，描述符 `servicedef/devbom-services.xml`）：
    `mfgDevBomOutbound` 按**最新一次导入**的那一版写单（`changeId != DROPPED` 且 qty > 0 的行，行号 10/20/…）；
    **同一版已有待出库的单就不开第二张**（`openOutbound` **只看 DRAFT**，所以作废的那张不会挡住新单）；
    没有可出库的料就把刚建的单头删掉再报错，不留空单。
    `mfgOutboundIssue` **全有或全无**：每行按 FIFO 在可发量里取（`lotsOfComponent`，跳过来料不合格的批次），
    算可发量时**加回本项目在该批次上的预留**（否则自己的锁把自己拦住），写一条 `MFG_MOVE_ISSUE`
    （`referenceNo` = 出库单号、`unitCost` 用批次单价），再 `releaseProjectReservation` 放掉
    `min(取走, 本项目在这个批次上的锁)`，最后 `recalcLotStock`；**任何一行不够就整单返回错误**，
    话术点名「料号 [X] 只够 N，单据要 M：先补货或把这一行改小，整张单还没有出库」。
    `mfgOutboundCancel` 只作废 DRAFT（已出库的拒绝——要退回得走库存流水），只改状态 + note 追加原因，
    **库存一点不动**；OUT 里 `cancelled` 是 String（`<redirect-parameter>` 只吃 String）。
    `mfgOutboundList` 给页面用，屏幕 action 装进 `outboundResult`。
  - **操作人**：页面没有操作人字段（和这一页其它动作一样），所以服务里 `operatorOf(context)` 在没传
    `operatorName` 时**退回会话里的 `userLoginId`**（服务事件的 context 里框架会放 `userLogin`）——
    单据与库存流水于是记得住是谁拿的料。
  - **页面**：有草稿时显示 `#devOutboundTable`（`data-outbound="OUT-…"`、`data-outbound-by="账号"`、
    行上 `data-outbound-line="料号"`）+「按这张单出库」/「撤掉这张单」（`confirm` 里写明库存不动）；
    **没有草稿才显示「转出库单」**（有草稿时那个按钮不该出现，别两边都给）；历史 `#devOutboundHistory`
    （`data-outbound-history`、`data-outbound-by`，状态「已出库 / 已作废 / 待出库」+ 制作人）。
    `dev.ftl` 末尾那段跳转脚本按回来的参数落到 `#devoutbound`（`outboundId` / `issuedQty`）。
  - **巡检** `verify-m60b.ps1`（14 项，`-base` 指哪套实例都行，`-readOnly` 只读）：写单 → 行数与两个按钮 →
    同一版不会再开第二张 → 出库（成功时查 `stockMoves?search=<单号>` 至少两条流水；被拒时页面红字点名缺料、
    草稿保留）→ 作废 → 历史里还留着。**断言只用 ASCII 与 data 属性**，别碰中文。
  - **单号是链接，点开是这张单自己的页面（Step 241）**：`/mfg/control/outbound?outboundId=OUT-…`
    （屏幕 `outbound` + 模板 `webapp/mfg/outbound.ftl`，服务 `mfgOutboundDetail` —— 单头 + 每行
    「这一版要 / 之前已出 / 本次领 / 这张单已出」）。开发页的**历史表单号**和草稿那行提示里的单号都指向它。
    页面上的「按这张单出库」/「撤掉这张单」走**另一对 request-map**（`outboundIssueHere` / `outboundCancelHere`），
    因为它们要 302 回**这张单**而不是回项目页；项目页那两个（`outboundIssue` / `outboundCancel`）照旧回 `dev`。
    单头与每行的映射只在 `MfgDevBomServices.outboundRow(...)` 一份，列表页与单据页共用，别写第二份。
    未知单号**不报错**：页面写「没有这张出库单」并给回项目页的链接（服务对空 id / 查不到都返回成功）。
    页脚有两个链接：回项目页的 `#devoutbound` 一段、`stockMoves?search=<单号>` 看这张单的流水。
    `verify-outbound-page.ps1`（11 项）盯的就是这些，三套实例都能跑。
  - **两个 PowerShell 坑（这次踩的）**：① `@('a=' + $x, 'b=' + $y)` 里**逗号比 `+` 先算**，
    拼出来是 `@('a=',$x,'b=',$y)`，到了服务里就是“缺参数”，看着像服务坏了——拼 `--data-urlencode`
    要一条一条 `$list.Add(...)`；② 服务失败时的红字在 **POST 的那份响应**里，重新 GET 一次页面是看不到的
    （`class="error"` 要读 POST 的 body）。
  - 开发库现状：`OUT-261101-01` 已出库（`NFC COIL` 那批第 3 条发料 −1、第 4 条释放预留 −1），
    其余 `OUT-261101-0x` 是试验后作废的；测试实例 `DEV-261029-02` 那张因缺料被拒后作废。三套实例都已发版。

- **出库单只列差额：按项目累计（Step 238）**：研发 BOM 会改版，第一版领走的料已经在工程师抽屉里，
  第二版再开单不能把整版再要一遍。所以 `mfgDevBomOutbound` 写的是
  **`max(0, 这一版需求 − 本项目已出库)`**，不是整版清单：
  - **需求** `requirementOf` / `requirementRows`：一版里**同一个料号的多行先合并**（`upperCode`，大小写无关；
    `designators` 拼起来），跳过 `DROPPED` 与数量 ≤ 0 的行；
  - **已出库** `issuedForProject`：只数 **`MFG_OUT_ISSUED`** 的单据（`MfgOutboundItem.issuedQty` 求和，按 `upperCode` 归组）——
    作废的和还没出的单算 0，所以**单没出成（作废 / 缺料被拒）时下一张单会重新要**；
    **不要改成读流水**：出库写的 `MFG_MOVE_ISSUE` 只记单号（`referenceNo`）、不记 `devProjectCode`，单据才是“领了没有”的账本；
  - 逐行存 `neededQty`（这一版要）/ `alreadyQty`（之前已出）/ `qty`（本次领），页面三列都显示，
    行上 `data-outbound-needed` / `data-outbound-before` 给巡检断言；
  - **数量变少或停用不回补**（`max(0, …)`）——与 Step 175「减少不回退、停用记研发消耗」同一口径；
  - 差额为 0 时**不开空单**，回「这一版的料都已经出过库了（本项目累计），没有要补的料」。
  **不要做成“按版本 diff（NEW/CHANGED）出库”**：上一张单作废时那些料会永远不被要，料号改名（Step 205）也认不出来。
  单测 `MfgDevBomRulesTest` 五条钉住（合并、跳过停用与空行、只出差额、大小写、减少不回补、作废重问）。
  验法：dev 上 `DEV-261031-04` 那一版已全部出库，再点「转出库单」→ 正确拒绝且不留空单（`verify-m60b.ps1` 7 项分支）；
  test 上 `DEV-261029-02` 什么都没出过 → 仍是整版 12 行（16 项）。三套实例已发版。

- **出入库流水认关键词 `search`（Step 242）**：出库单页脚那个 `stockMoves?search=<单号>` 以前**不管用**——
  `mfgInventoryLedger` 的 IN 里**没有 `search`**、屏幕也没把 `parameters.search` 传进去，OFBiz 于是把它静默丢掉，
  页面永远显示同一张列表（用户报“search 后面随意改，都仍是同一个列表页”）。**跟 Step 179s 的
  `mfgLotSave.amount` 是同一个坑**：服务里读的参数一定要在描述符里声明，否则代码看着对、值永远是空的。
  现在：IN/OUT 都加了 `search`（`servicedef/stock-services.xml`），屏幕 `stockMoves` 加
  `<field-map field-name="search" from-field="parameters.search"/>`，服务里
  `MfgStockServices.ledgerMatches(term, lotId, 料号, 名称, referenceNo, note, operatorName, workOrderId,
  physicalInventoryId, locationId)` **不分大小写、包含即命中**，空串放行。
  `stockMoves.ftl` 多一个「关键词」输入框（回填 `lr.search`）、翻页串以 `search=` 开头、空结果时点名搜的词，
  并且 **`OUT-…` / `PR-…` 直接给那张单据的链接**（草稿还没出库时流水是 0 条，正好指过去看它要出哪些料）。
  **`verify-m60b.ps1` 里那条“流水里至少两条带单号”原来是假通过**：列表没过滤，随便什么词都能过——
  凡是“按关键词查”的断言都要先确认**总数比全表少**（`data-total`），再看每行都带这个词。
  验法：`check-ledger-search.ps1`（7 项：批次号收窄、每行都带它、胡写的词 0 条、空词等于全表、翻页不变；
  dev 2676 条 / test 7178 条都过）、`verify-outbound-page.ps1` 现在 15 项（dev，已出库的单
  `OUT-261101-01` 有 26 条流水 = 13 条发料 + 13 条释放预留）与 11 项（test，没有已出库的单时自动跳过那三条）、
  `check-prod-237.ps1` 16 项（多比 `stockMoves.ftl` / `stock-services.xml`，并用 `javap` 确认 jar 里有
  `ledgerMatches`）。单测 `findsTheMovementsOfOneDocument` 钉住匹配规则。

- **作废只留「已作废」，原因另存（Step 243）**：用户看到出库单页面上写着「已作废：verify」，问这是什么意思——
  那是**我们自己巡检脚本**（`verify-m60b.ps1` 传 `reason=verify`）和页面按钮（原来塞 `reason=页面上作废`）
  写进备注的字，而状态列本来就已经写着「已作废」，等于把调用方的随手字印到了单据上。
  现在：
  - `MfgOutbound` 多三列 **`cancelReason` / `cancelDate` / `cancelByUserLoginId`**（OFBiz 启动自己加，
    日志里 `[addColumn] sql=ALTER TABLE OFBIZ.MFG_OUTBOUND ADD CANCEL_REASON VARCHAR(255)` …，不用手工 SQL）；
    `outboundCancel` **只改状态 + 这三个字段，一律不动 `note`**（备注继续只说“按研发 BOM vX 生成”）。
  - 页面：历史与单据页的状态列只有「已作废」，原因放在 `title` 里悬停可见；**单据页**表格下面多一行
    「作废原因：X（时间，账号）」（只有真给了原因才出现）。两个页面的作废按钮不再塞占位 `reason`。
  - **老单的备注里有 `；已作废：X` 尾巴**（Step 237 那版写的）：`MfgDevBomServices.noteWithoutCancellation`
    **读的时候切掉**（存储不动、也不用停实例改库），开头就是「已作废」的整条返回 null；
    单测 `dropsTheCancellationFromTheNoteOfAnOldDocument` 钉住四种形状。
  - 巡检：行上多了 `data-outbound-note` / `data-outbound-reason` 两个属性（都是 ASCII 可断言的），
    `verify-m60b.ps1` 现在 **18 项**（含“原因与备注分开”“备注里不再出现那个词”）、
    `verify-outbound-page.ps1` dev 15 / test 12 项。三套实例已发版。

- **两个页面互相甩的坑：流水页要认得出“这是哪张单”（Step 244）**：用户在单据页点「在库存流水里看这张单」，
  到了流水页却又被空状态里那个「打开出库单」链接带回单据页，看着像“点了跳到错的页面”。（同一张截图里
  备注还是「已作废：verify」，那是**浏览器缓存的旧页**——`curl` 用同一账号拉回来已经是「按研发 BOM v94 生成」，
  Step 243 是生效的；带参数刷新一次就对了。）
  现在：
  - **流水页顶部**（`stockMoves.ftl`，`id="ledgerDocument"`）：关键词以 `OUT-` / `PR-` 开头时先说“搜的是出库单号 /
    到货单号”，并给「打开出库单 X（看这张单本身）」的链接——**有没有流水都显示**，眼睛不会把两个页面搞混。
  - **空状态不再甩链接**（那条链接就是“被弹回去”的观感来源），只说「草稿、已作废的单本来就没有流水
    （单上的料从没动过货架）」。
  - **单据页脚按状态说清楚**：已出库才有「在库存流水里看这张单」；已作废 → “从没动过货架，所以流水里没有它”；
    草稿 → “还没出库，出库之后这里才会出现那个链接”。
  - `verify-outbound-page.ps1` 现在 **17 项**（dev；多两条“已出库的单有流水链接”“流水页认得出单号”）、
    test 12 项；`check-ledger-search.ps1` 7 项、`smoke-dev-pages.ps1` 27 项仍全过。三套实例已发版。

- **出库单记下库管员、领料人、日期、明细（Step 245）**：用户问“没有出库单记录库管员、领料人这些吗”。
  单据本来就有日期 / BOM 版本 / 行数 / 合计 / 已出 / 状态 / 制作 / 备注 + 明细（每行 这一版要 / 之前已出 /
  本次领 / 这张单已出 / 位号），缺的是**领料人**，以及“谁经手把料交出去”：
  - **领料人** `MfgOutbound.receiverName`（自由文本，≤100 字，`receiverProblem` 给中文提示）；
    单据页一张小表单 POST `outboundReceiverSave`（`mfgOutboundReceiverSave`），**任何状态都能改**——
    纸面上的名字经常是事后补登的。项目页历史多一列「领料人」，草稿提示里也写出来。
  - **库管员** = 点「按这张单出库」的那个账号：`outboundIssue` 写 `issuedDate` + `issuedByUserLoginId`；
    `outboundDetail` 优先用存下的，**老单**回落到流水的 `effectiveDate` / `operatorName`
    （`OUT-261101-01` 只显示时间、经办为空，因为它的流水是 Step 237 第一版写的、没带 operatorName）。
  - 页面：单据页三个属性给巡检断言 `data-outbound-issued-at` / `data-outbound-issued-by` /
    `data-outbound-receiver`，出库后表格下面一行「出库：时间，经办 谁（N 条库存流水）」（`id="outboundHanded"`）。
  - **顺手堵的洞**：`outboundIssue` 以前只看“已出库”，**作废的单还能再出库** → 现在拒绝
    「已经作废了，不能再出库；要料就重新生成一张」。
  - 验法（都打测试实例）：`check-outbound-stamp.ps1`（5 项：已出库的单有时间、有领料人表单）、
    `check-outbound-stamp2.ps1`（9 项：把一行 BOM 数量 +1 → 出 1 行单 → 写领料人 → 出库成功 →
    断言 `issued-by=admin` / `issued-at` / 领料人，最后把那一行数量改回去）、
    `check-outbound-cancel.ps1`（8 项：作废原因与备注分开、作废的单不能再出库）、
    `verify-outbound-page.ps1` **21 项**（dev 与 test 都过）、`verify-m60b.ps1` 7~19 项。

- **出库单搬到「库存」下面，归库管员（Step 246）**：用户说“这张表应该在库存那里，归库管员管理”——
  单子是研发 BOM 写的，但料是在货架上捡的，所以**列表与单据页挂在库存区**：
  - 新页面 `/mfg/control/outbounds`（屏幕 `outbounds` + `webapp/mfg/outbounds.ftl`，服务
    `mfgOutboundBrowse`）：全部出库单，按日期倒序，可按**关键词**（单号 / 项目 / 制作 / 领料人 / 备注，
    复用 `MfgStockServices.ledgerMatches`）和**状态**（待出库 / 已出库 / 已作废）筛，`pager.ftl` 翻页；
    行上 `data-outbound-row` / `data-outbound-status` / `data-outbound-receiver` 给巡检断言。
    **状态筛选用 `MfgConstants.OUT_*`**；老单 `statusId` 为空按草稿算（`OUT_DRAFT` 筛选中包含它们）。
  - **导航**：「出库单」放进 `canStock` 那一组（物料批次 / 采购到货 / 库存 / **出库单** / 库位）；
    库存结存页的按钮行也多一个「出库单」，单据页页脚多「全部出库单」。
  - `outbound` 屏幕的 `activeMenu` 从 `dev` 改成 **`outbounds`**（打开单据时导航高亮在库存这一组）。
  - **列表不再读明细**：`outboundHeadRow(head)` 只拿单头上的缓存计数，`outboundRow` = 它 + 明细；
    `mfgOutboundBrowse` 每行只读一行，不会把每张单的领料清单都拉出来。
  - 开发页那一段照旧（生成单据在那里），提示里加了一句“全部出库单在「库存 → 出库单」”。
  - 验法：`verify-outbounds.ps1`（13 项，dev 与 test 都过：列表、每行链到单据、导航高亮、库存页入口、
    三个状态筛选互不串、三种相加等于全部、单号关键词收窄、胡写的词 0 条、单据页回列表）；
    `smoke-dev-pages.ps1` 现在 **28 项**（多了 `outbounds`）、`check-prod-237.ps1` **20 项**
    （多比 `outbounds.ftl` / `stock.ftl` / `decorator.ftl`，`javap` 确认 jar 里有 `outboundBrowse`）。

- **包装 + 二维码标签 + 手机扫码核对（Step 247）**：用户要求“研发产品内部出库时加一个出货包装步骤”——
  电子产品装塑料盒、盒子上贴一张二维码贴纸、手机扫一下就能对着明细核对。**包装是可选的**（小件直接出库）。
  - 状态多一档 **`MFG_OUT_PACKED`（已包装）**：`待出库 → 已包装 → 已出库`。`outboundPack`
    （`mfgOutboundPack`，IN `outboundId` / `packageCount` / `packingNote`）只把草稿改成已包装并记
    `packedDate` / `packedByUserLoginId` / `packageCount` / `packingNote`；已出库、已作废的拒绝。
    **`openOutbound` 把已包装也算“这一版已有未出库的单”**，否则会再写一张重复的要料单
    （坑：`where("projectCode", x, "statusId", A, B)` 是**奇数个参数**，`EntityQuery` 直接抛
    `You must pass an even sized array to the toMap method (size = 5)`——要多状态就查出来自己比，
    或者用 `Op.IN`）。
  - **标签页** `/mfg/control/outboundLabel?outboundId=…`（`outboundLabel.ftl`，**不走装饰器**）：
    80mm × 50mm，`@page size`，左边二维码、右边单号/项目/BOM 版本/行数/合计/箱数/包装人/时间，
    屏幕上看有一个「打印这张标签」按钮（`@media print` 里隐藏）。
  - **二维码**：`/mfg/control/outboundQr?outboundId=…`（事件 `MfgDevBomEvents.labelQr`）——**不自己写编码器**，
    调 OFBiz 自带的 `generateQRCodeImage`（`org.apache.ofbiz.common.qrcode.QRCodeServices`，底层 zxing）
    拿 `BufferedImage` 再 `ImageIO.write` 成 PNG；`verifyOutput=true` 让它生成后再解一遍，等于自检。
    插件 `build.gradle` 依旧没有第三方依赖。
  - **手机核对页** `/mfg/control/outboundCheck?outboundId=…&key=…`（`outboundCheck.ftl`）：不用登录，
    viewport 手机版式，列 料号/名称/位号/数量。**key 是单号的 SHA-256 前 12 位**（`MfgDevBomServices.checkKeyOf`），
    key 不对就什么都不显示——数单号猜不到别的箱子。**`auth="false"` 的 request-map 还不够**：
    `RequestHandler.renderView` 里 `viewMap.isSecurityAuth()` 是
    `"true".equals(auth) || !secureContext`，所以 view-map 要写 **`auth="false" secure-context="true"`**
    两个属性，否则报 `An active login is required for view with name […]`（HTTP 401）。
  - **地址按请求拼**（`MfgDevBomEvents.checkUrlOf`，scheme/host/port 取自 request），所以换成局域网地址/域名
    也能扫；`localhost` 的标签只能用电脑扫。
    **手机要能打开，实例还得认这个 Host**：OFBiz 会拒掉不认识的 Host（
    `Domain 192.168.101.168 not accepted to prevent host header injection`），要把它加进
    `framework/security/config/security.properties` 的 `host-headers-allowed`——**光改这个文件不够**，
    真正跑的是 `build/resources/main/security.properties`（打进了 `ofbiz.jar`），所以改完还要
    `gradle jar` 再重启（`deploy-*.bat` 会一起做）。三套实例都已经加上本机的 `192.168.101.168`
    （脚本 `%TEMP%\jup\allow-lan-host.ps1` + `allow-lan-host2.ps1`）；**网络换了/路由器重新分配地址时，
    这里要跟着改**，否则手机扫出来是“出错了”的页面。
  - 单据页多一列「包装」（N 盒）、状态显示「已包装」，草稿/已包装时显示「装 N 盒 + 包装说明」表单，
    已包装或已出库时给「打印标签」「核对页」两个链接；`outbounds.ftl` 列表与开发页历史的三种状态也带上「已包装」。
  - 验法：`check-outbound-pack.ps1`（**26 项**，test）：给一个料号建批次 → 把一行 BOM 的料号临时换成它
    （这样单据只有 1 行、库存够）→ 转出库单 → 登记包装 2 盒 → 断言状态/箱数/说明 →
    标签页有二维码、**码里是编号+名称+数量且不含 http** → `outboundQr` 回 `image/png`
    （PNG magic + 18 KB）→ **不带 cookie** 打开核对页能看到料号、key 写错则看不到
    → 出库成功且箱数还在 → 标签还能重印 → 最后把那一行的料号与数量改回去；
    草稿/已包装/已出库/标签四个页面各自扫一遍 `FTL stack trace`（半页 + 错误页也能抓到）。
    回归：单测 **251**、`verify-outbound-page.ps1` **22**、`verify-outbounds.ps1` 13、`smoke-dev-pages.ps1` 28、
    `check-prod-237.ps1` **24**（多比两个新模板、`javap` 确认 `outboundPack` / `labelQr`）。三套实例已发版。

- **二维码里放的是清单，不是网址（Step 249）**：用户要求“二维码放名称和数量”。`labelQr` 现在编码
  `MfgDevBomServices.labelTextOf(...)` 的结果：
  ```
  OUT-261101-01
  DEV-261031-04 v94
  1. Capacitor 0603 x2
  2. NFC Coil x1
  …
  13 行 / 共 16 件
  ```
  **不自造编码器**：仍调 OFBiz 的 `generateQRCodeImage`（zxing），并且 `verifyOutput=true` 让它生成后
  **把图解码回文本与原文比对**——所以“服务回了 PNG”就等于“码里确实是这段文字”。
  - **长度有上限**：`MAX_LABEL_BYTES = 900`（码印 37mm 宽，再长模块就太小吃不住）。名字依次按
    24 / 16 / 10 字截断（截断带 `…`）→ 还超就**改用料号** → 再超就只列前几行并写 `…另有 N 行`。
    单测 `writesThePickingListIntoTheLabelCode` / `keepsTheLabelCodeSmallEnoughToScan`。
  - **尺寸坑**：`generateQRCodeImage` 只接受 **20..500 px**（`MAX_SIZE`），传 600 直接回
    `SizeOutOfBorderError`，事件于是 404，页面上就是一个坏图 —— 第一版写了 600 就踩了。现在 500×500。
  - 标签页把码里的文字原样放在隐藏的 `<pre id="qrText" data-qr-text="…">`，巡检断言的
    “有编号行+数量”“没有 http”就是读它；**手机核对页还在**（单据页上的「核对页」链接），
    只是不再由二维码进入。
  - 手机扫出来的就是这段文字，**不需要网络**，也不需要登录——这也是它比放网址更可靠的地方。

- **标签有三种尺寸：二维码跟着胶带一起变小（Step 250）**：用户问“二维码尺寸是多少？有办法做小一些吗？我的标签打印机
  是蓝牙的精臣 D11，大标签打不了”。原来的标签是 **80×50mm、二维码印 37mm**（图 500×500 px）——照片纸能打，
  15mm 宽的胶带不行。现在 `outboundLabel.ftl` 按 **`label`** 参数出三种：

  | 尺寸 | `@page` | 二维码 | 码里的内容 |
  | --- | --- | --- | --- |
  | `big`（默认） | 80×50mm | 37mm | 整份清单（`labelTextOf`，上限 900 字节） |
  | `mid` | 50×30mm | 22mm | 短清单（上限 `LABEL_BYTES_MID` = 300 字节，13 行时改用料号） |
  | `small` | 15×30mm | 13mm | 只有 `OUT-…` + `N行/M件`（`compactLabelTextOf`，25 字节） |

  **码越大越密**：37mm 的码放 900 字节还是能扫（v20 左右、模块 0.38mm）；22mm 只剩 300 字节的余地；
  13mm 放十几行就成一片灰，所以小标签只写单号与件数——清单在单据页和「核对页」上，扫码看清料号靠大标签。
  **参数名不能叫 `size`**：FreeMarker 里 `parameters['size']` / `parameters.size` 取到的是 **Map 自己的
  `size()` 方法**，一比较就报 `Left hand operand is a method+sequence`，页面整片 `FREE MARKER ERROR`
  （踩了两次部署才发现；`parameters['label']` 才是参数）。QR 图的 `?size=` 是给 **Java** 读的，没这个问题。
  三个入口：单据页三个链接（大 / 中 / 小）、标签页右上角的尺寸切换、`outboundQr?size=small|mid`。
  `outboundRow` 一次算好 `labelText` / `labelTextMid` / `labelTextSmall` 三个键，模板与 QR 事件共用，
  不会两边说法不一致；`MfgDevBomEvents.labelTextOf(delegator, id, size)` 按 size 挑上限与图尺寸（500/400/300 px）。
  **顺手修的**：清单刚好全放下时原来会写「…另有 0 行」，现在 `shown >= lines.size()` 直接返回不再加这句。
  蓝牙标签机（精臣 D11）大多只能用它自己的 App 打印，所以标签页下面多了一块「码里的文字」（屏幕上显示、打印时隐藏）：
  点一下全选、复制，在 App 里新建同尺寸标签 → 插入二维码 → 粘进去，码里就是同样的内容。
  **胶带不是 15mm 就改 `@page`**（12mm 胶带的话把小标签写成 12×30、二维码 10mm，仍放得下 `OUT-…\n13行/16件`）。
  验法：`check-outbound-pack.ps1`（测试实例，**38 项**）断言三种标签都渲染完整、中/小标签要的是对的码、
  小码只有两行、小码 PNG 比大码小；`verify-outbound-page.ps1` 22 项、`smoke-dev-pages.ps1` 28 项、
  `check-prod-237.ps1` 24 项、单测 **253**（新增 `cutsTheListShorterWhenTheStickerGetsSmaller` /
  `writesOnlyTheNumberAndTheCountsOnAVerySmallSticker`）。

- **标签只印「二维码 + 项目名」，尺寸再往下压一档（Step 251）**：用户要“大中小的打印内容都改为二维码+项目名，
  看看尺寸能到多少”。所以标签上的单号、BOM 版本、行数、件数、盒数、状态**全部撤掉**，只剩左边二维码、
  右边项目名（`MfgDevProject.projectName`，`projectNameOf` 取；没有就用项目号）。纸于是缩到：

  | 尺寸 | 纸 | 二维码 | 码里的内容（跟着变小） | 每模块 |
  | --- | --- | --- | --- | --- |
  | `big`（默认） | 32×42mm | 32mm（名字 7pt） | 整份清单（名称 + 数量，上限 `MAX_LABEL_BYTES` = 420 字节 → v13 容量 425，13 行那张单 365 字节就是 v12） | 0.44mm |
  | `mid` | 20×26mm | 16mm（名字 5pt） | 单号 + 项目名 + `N行/M件`（`shortLabelTextOf`，43 字节 → v3，37 模块） | 0.43mm |
  | `small` | 15×20mm | 12mm（名字 4.2pt） | 只有 `OUT-…` + `N行/M件`（`compactLabelTextOf`，25 字节 → v2，33 模块） | 0.36mm |
  | `strip` | 50×15mm | 12mm（名字 5pt，在码右边） | 同上（项目名已经印在纸上，码里不重复） | 0.36mm |

  **`strip` 是“横排长条”**（家用标签机 15mm 胶带的常见形状）：二维码在左、项目名在右。
  **它不是长方形码**：QR 的模块矩阵永远是正方形（21×21…177×177，长方的是另一种标准 rMQR，手机系统相机与
  ML Kit 都不支持），zxing 把正方形码**居中**画进给定画布——实测 `encode(msg, QR_CODE, 300, 100)` 得到
  300×100 的图、里面是 75×75 的码 + 两侧白边。所以横条靠在 HTML/CSS 里排（`@page 50mm 15mm` +
  flex 横排），码本身仍按 12mm 正方形输出。量这个行为的程序在 `F:\build-ofbiz\qrshape\QrShape.java`。

  **码里的上限就是那一版能装的全部字节数**：`MAX_LABEL_BYTES` 一开始写成 300，而 v11 能装 321 字节，
  于是 13 行那张单被砍掉一行、码里多出「…另有 1 行」（用户问过这句是什么意思）——现在按 v13 的 425 字节
  留 420（**同一个版本内加字不增加密度**，只有超过容量才会跳版本、模块变小）；另外料号的候选宽度多了
  一个 10（`{24, 16, 10}`），先把整份清单塞进去，实在塞不下才截断并写「…另有 N 行」。
  **页面上不写打印机品牌**（用户说“不用写打印机品牌的名字，我可能会选汉印的 Wi-Fi 打印机”）：只说
  「15mm 胶带的标签机」「标签机 App」，蓝牙还是 Wi-Fi 不影响这一页。

  **项目名在码下面居中、小号字、可以换几行**（用户提的：一开始写在码右边，`word-break: break-all` 把
  “Cost test project” 从中间拆成了「Cost test pr / oject」）。现在 `.label` 是 `flex-direction: column`，
  `.name` 是 `width: 100%; text-align: center; overflow-wrap: break-word`（**小标签用 `anywhere`**：15mm
  宽的胶带实在太窄，一个长英文单词必须能断开）；纸的宽度就是二维码宽度加几个毫米，所以标签是竖长的。

  **下限定在哪由模块尺度决定**：OFBiz 的 `generateQRCodeImage` 调 zxing，不传纠错等级（默认 **L**）、
  静区 **4 个模块**，所以 模块总数 = (4×版本+17) + 8；手机相机大约到 **0.3mm/模块** 就是极限
  （0.4mm 很稳）。所以 25 字节的小码 12mm 还能扫、10mm 已是底线；900 字节的清单要 38mm 才不糊
  （这就是 Step 250 那张大标签为什么缩不下去）。**要更小只能减字数**，减纸是不可能的。
  模板里 `data-label-qr-mm` 把二维码的毫米数写出来给巡检断言；`label=big|mid|small` 是页面参数
  （`size` 在 FreeMarker 里撞 Map 的 `size()`，见 Step 250）。
  **顺手修的**：清单截断时原来只给「…另有 N 行」留了半格预算，实际会把码撑过上限（300 字节的码写成
  313 → 版本跳到 v14、印出来更密）；现在 `budget = maxBytes − summary − 最长的「另有」行`，
  单测按 `MAX_LABEL_BYTES` 断言而不再是写死的 1400。
  验法：单测 **254**（`addsTheProjectNameToTheMiddleSticker` 覆盖项目名、超长截断、没有项目名三种）、
  `check-outbound-pack.ps1` **40 项**（三种纸的尺寸与二维码毫米数、中码里有项目名、小码只有单号与件数）、
  `verify-outbound-page.ps1` 22、`smoke-dev-pages.ps1` 28、`check-prod-237.ps1` 24 全过。
  量二维码模块数的脚本在 `F:\build-ofbiz\probe251\measure3.ps1`（打开发实例，解 PNG 算模块宽度）。

- **二维码中间换成我们自己的 logo（Step 253）**：用户问“二维码中间的 logo 能换成咱们自己的 logo 吗”——
  原来中间那个是 **OFBiz 的**：`generateQRCodeImage` 会把它自己的 `qrcode.default.logoimage`
  （`component://common-theme/webapp/images/ofbiz.png`）盖在每个码的正中间，我们一直没管。
  - **服务的 `logoImage` IN 用不了**：`services_qrcode.xml` 里声明成 `java.awt.image.BufferedImage`，
    而实现是 `(String) context.get("logoImage")` + `FileUtil.getFile(...)`——传 String 报
    `Type check failed for field [logoImage]`，传 BufferedImage 会 ClassCast。只能改**系统属性**：
    `SystemProperty`（`systemResourceId=qrcode` / `qrcode.default.logoimage`），
    `EntityUtilProperties` 先读库再退回 properties 文件（查询带 `.cache()`，所以写进去立刻生效）。
  - **写这个属性必须另开事务**：`mfgQrLogoEnsure` 服务（`devbom-services.xml`，`use-transaction="true"`），
    事件里 `dispatcher.runSync("mfgQrLogoEnsure", ctx, -1, true)`（`requireNewTransaction`）。
    试过在请求线程里直接 `delegator.create`：外层已有事务时 `TransactionUtil.begin()` 返回 false、
    `commit(false)` 是空操作，行一直没提交，QR 服务的新事务**等锁等到 60 秒超时**，贴纸 404。
    每次请求先查一遍也没必要——`MfgDevBomEvents` 里有 `AtomicBoolean QR_LOGO_READY` 只做一次（失败会重置）。
  - 贴图 `webapp/mfg/images/logo-qr.png` 由 `tools/make-qr-logo.ps1` 生成（**白底**方块：页面用的
    `logo-*.png` 是透明底，直接盖会把模块透出来），**36×36 px**。
  - **为什么只有 36px**：纠错等级是 **L**（zxing 默认，服务不暴露这个参数），居中的白块最多吃掉约 7% 面积。
    实测 36px 时三种尺寸都能被 zxing 解码，40px 起 mid/small 就报 `ChecksumException`。**别再往大调**：
    要更大的 logo 只能自己用 zxing 编成 Q/H（需要新增编译期依赖，目前没有），或者把 logo 放到项目名旁边。
  - **`verifyOutput` 不能当保险**：带 logo 的图解码失败时 `result` 是 null，服务**照样返回成功**
    （只打一行 `ChecksumException`）。所以“HTTP 200”不等于能扫——验法看日志：
    `F:\build-ofbiz\label254\sweep.ps1`（挨个尺寸生成贴图 → 复制到部署目录 → 拉三张码 → 数日志里的
    `ChecksumException`），改贴图尺寸后跑一遍。
  - **给 OFBiz 的 PR 材料在 `docs/ofbiz-qrcode-upstream.md`**（用户自己贡献过那个 qrcode 模块，要单独
    提 issue/PR）：`logoImage` 入参类型与实现不一致（完全用不了）、`verifyOutput` 对“带 logo 后解不开的图”
    返回成功、纠错等级写死 L、logo 按原始像素画、`qrcode.formats.supported` 与代码里的
    `qrcode.format.supported` 拼写不一致、透明 logo 没有白底、`AffineTransformOp` 误用。
    **`width`/`height` 那条不是 bug**：二维码符号永远是正方形（21×21…177×177，长方的是另一种标准 rMQR），
    zxing 把它居中画进给定画布——实测 300×100 得到 75×75 的码 + 两侧白边（`F:\build-ofbiz\qrshape\QrShape.java`），
    值得提的只是“服务说明里没写清楚”。**这份文档里逐条写了 file:line、复现、期望和 patch 草稿**，改这块前先看它。

- **PDF417 试过又撤掉了（Step 259 加、Step 260 撤）**：用户问过“家用标签机打的是长条标签，这个能用 zxing 实现吗”
  “PDF417 能放大段文字吗”，按要求做过一档 `label=strip417`（60×15mm 的纸、58×13mm 的码、
  `LABEL_BYTES_SHEET` = 200 字节）。**鸿蒙手机浏览器实测能认**（扫出来是单号 + 项目 + 6 行明细 +
  `…另有 7 行` + `13 行 / 共 16 件`），但用户判断“跟二维码比信息容量没有增大，还是只保留二维码”——
  于是 `MfgDevBomEvents.pdf417` / `pdf417Of`、`outboundPdf417` 请求、模板那一档、两条单测、
  巡检里那一组断言**全部删掉**，标签回到 big / mid / small / strip 四档（单测回到 254）。
  回归：`check-outbound-pack.ps1` **45 项**、`verify-outbound-page.ps1` 22、`verify-outbounds.ps1` 13、
  `smoke-dev-pages.ps1` 28、`check-prod-237.ps1` 24 全过，三套实例已发版（`outboundPdf417` 现在是
  “Unknown request”，标签页上也看不到那一档了）。
  **为什么容量上不去（别再提这个方案）**：PDF417 一个码字要 **17 个模块宽 + 3 个模块高的行**，
  203 dpi 的家用热敏机**两个点 = 0.25mm** 才算印得干净（一个点印不出来），58×13mm 的纸只放得下
  ~240×52 个模块，换算下来就是 200 字节左右；而 QR 是二维满铺，32×42 的大贴纸能装 420 字节。
  同一条 15mm 胶带上，真正装得下整份清单的还是 32×42 的二维码，PDF417 只多出几行，不值一套渲染代码。
  **万一将来又要做**：zxing 就在 `ofbiz.jar` 里（OFBiz 把 `com.google.zxing.core` shade 进去了），
  常量叫 **`BarcodeFormat.PDF_417`**（写成 `PDF417` 报“找不到符号”），没有 `ASPECT_RATIO`，
  `PDF417_DIMENSIONS` 也基本不生效；量原始模块数的探针在 `F:\build-ofbiz\probe259\Sheet259c.java`
  （`width/height` 传 1×1 就得到原始模块数，传大画布它只做整数放大）。

- **用本机蓝牙直连精臣 D11 打标签（Step 261）**：用户手头是精臣 D11（热敏，蓝牙），要求「用本机蓝牙搜索、连接、把
  QR 标签打出来」。**走浏览器而不是服务端**：Windows 上的 Java 没有能用的 BLE 库（BlueCove 只到经典蓝牙、
  不支持 BLE），而 Chrome / Edge 的 **Web Bluetooth** 用的就是本机蓝牙；页面把标签画成 1 位位图、直接写 GATT，
  **OFBiz 一行 Java 都没加**，插件 `build.gradle` 依然没有第三方依赖。
  - **文件**：驱动 `webapp/mfg/js/niimbot.js`（协议 + 连接 + 打印流程，纯 ES5、无依赖）；页面侧的画图与按钮在
    `outboundLabel.ftl` 里（`#d11Print` / `#d11Test` / 纸长 / 份数 / 浓度 + 日志框）。
  - **前提**：Chrome / Edge，且地址是 **`http://localhost:端口`**（生产 http 8090 / 测试 8095 / 开发 8080）。
    **自签证书的 https 不算安全上下文，`navigator.bluetooth` 直接不可用**——页面会自己说出来该换什么地址；
    HarmonyOS 浏览器、微信内置浏览器、Firefox、Safari 都没有 Web Bluetooth。
  - **D11 的硬件口径**：203 dpi = **8 点/mm**，打印头 **96 点 = 12mm**，所以纸只能 12mm 宽；页面上纸长可选
    12×22 / **12×30（默认）** / 12×40 三档（点数是 `mm × 8`）。别把**宽度**做成可选的：宽度不是纸决定的，
    是打印头决定的。
  - **协议**（社区逆向，出处见下）：GATT service `e7810a71-73ae-499d-8c15-faa9aef0c3f2`、characteristic
    `bef8d6c9-9c21-4c9e-b632-bd58c1009f9f`（WRITE_NO_RESPONSE + NOTIFY）；帧 `55 55 cmd len …data crc AA AA`，
    `crc = cmd ^ len ^ 每个 data 字节`；**连接包是唯一在整帧外面再套一个 `0x03` 的**：
    `03 55 55 C1 01 01 C1 AA AA`。打印一条：
    `0x23 标签类型[1]` → `0x21 浓度[1..3]` → `0x01 开始[1]` → `0x20 允许清除[1]` → `0x03 开页[1]` →
    `0x13 页面尺寸[行(2) 列(2)]` → `0x15 份数(2)` → 每行一个 `0x85` → `0xE3 关页[1]` →
    **`0xA3` 轮询到 `page == 份数`** → `0xF3 结束[1]`。应答码默认 `cmd+1`，只有 `0x20/0x21/0x23/0x13/0x15/0xA3`
    这一族是 **`cmd+16`**。
  - **行包（0x85）的布局别想当然**：数据 = `行号(2,大端) + 三段 4 字节的黑点数(3) + 重复次数(1) + 位图(stride 字节)`，
    `stride = ceil(宽/8) = 12`，**高位在左（0x80 是最左边那一点）、1 = 打黑**。黑点数是**分三段（每 4 字节一段）**
    报的，不是"总数"——B1 那套文档写的 total 模式在 D11 上不适用（D11 的实测实现是三个 chunk 计数）。
  - **几件必须留着的事**：① `0xE3` 之后**必须**轮询 `0xA3` 到 `page == 份数` 再发 `0xF3`，不然纸停在半路；
    ② 行包是"不回应答"的写，行与行之间停 **10ms**（`paceMs`），一口气灌会丢行；③ 连接后的握手
    （`0xA5` / `0xDC`）是**尽力而为**——B1 那一代不给这套就不打印，D11 的老固件又不需要，所以 400ms 没应答就跳过；
    ④ 设备名按 `D1` / `D11` / `D110` / `B1` / `B2` 前缀过滤。
  - **打在纸上的内容**（96 点宽，全是白底黑字，**不做抖动**——抖出来是一片灰麻点，热敏头更糊）：
    最上面 **QR 96×96 点（12mm）**，下面依次是 **单号（20px 起，放不下就缩到 10px，还放不下才截断）**、
    **项目名（13px，最多两行，英文尽量在空格处断）**、**`N行/M件`（13px）**；超出纸长的行整行不画。
    QR 用的是**小码**（`size=small`，25 字节 → v2 → 33 模块），12mm 时每模块 2.9 点 = 0.36mm，
    正好在手机可读的边缘；大码（整份清单 420 字节 v13 → 73 模块）在 12mm 上只有 1.3 点/模块，**扫不出来**，
    所以蓝牙打印固定用小码。页面里那张隐藏的 `<img id="d11Qr">` 就是为了少跑一次请求。
  - **踩过的坑**：① `parseInt(item.font, 10)` 拿到的是 `NaN`（font 是 `"bold 20px …"`），
    `fillText(..., NaN)` 什么都不画——字号要单独存一个字段；② 服务返回的中文已经是数字实体
    （`&#x884c;`），**别再 `?html`**，要读的内容放进**元素文本**（`textContent` 会解码）而不是属性；
    ③ PS 5.1 的 `@"…"@` here-string 会把 `` `n `` 变成**真换行**，写出来的 `.ps1` 就被拆成两行
    （`check-outbound-pack.ps1` 中过一次），拼接时用 `[char]10` 或单引号；④ 带中文的 `.ps1` 要存成
    **UTF-8 带 BOM**，否则 PS 5.1 按 ANSI 读、引号会被弄坏。
  - **验法（没有真机也能验的部分）**：`%TEMP%\jup\js-check\niimbot-test.js`（假 BLE 设备，**25 项**：
    连接包字节、设备过滤器、七个设置命令的顺序与载荷、`0x13` 是"行在前列在后"、240 个行包的行号连续、
    三段点数、`0xA3` 轮询后才 `0xF3`、没有蓝牙/不是安全上下文时的话术）与
    `d11-page-test.js`（假 DOM + 假 canvas，**22 项**：点按钮真的取小码、连上、按纸长/份数/浓度发位图、
    22mm 时 176 行、测试条 88 行且第一行整条黑带）；另有 `F:\build-ofbiz\shot-d11-bitmap.ps1` 把页面里真正会发出去的
    位图用假驱动画成 3 倍大截图（`F:\build-ofbiz\d11\bitmap-preview.png`）——**改排版先看这张**。
    巡检：`check-outbound-pack.ps1` **52 项**（多了 7 项：页面有蓝牙块、加载驱动、预加载小码、驱动里是那个
    service UUID）；`verify-outbound-page` 22、`verify-outbounds` 13、`smoke-dev-pages` 28、
    `check-prod-237` 24、单测 254 全过。**真机还没打过**：第一件事是在单据页打开标签页、点「打印测试条」，
    日志框会逐条打印每个命令与应答，出问题照着日志排查。
  - **协议出处**：`kjy00302/niimprint`（Python，README 明说在 D11 上测过——命令序列与行包格式按它来）与
    `iscarelli/niimbot-web-bluetooth` 的 `docs/protocol-v4.md`（Web Bluetooth 的 UUID、帧、各命令）；
    **不覆盖** D11_H / B1 Pro（300 dpi、144/567 点、另一套 v4 流程）——要用那些机器得另加一套参数。

- **真机第一轮：D11 只答连接包，其余命令全沉默（Step 262）**：用户插上 D11-B3180030 点「打印测试条」，日志是
  `已选择 D11-B3180030 / 连接包 035555c10101c1aaaa / 打印机已应答连接（1） / 握手 a5 没有应答 / 握手 dc 没有应答 /
  等 33 超时（3000ms）`——**蓝牙链路和 GATT 都没问题**（连接包的 `C2 01` 真收到了），但从 `0x23` 起打印机一个字都不回。
  - **先修掉自己的一个真 bug**：连接包里写完那帧以后，代码又调了 `request(0xC1, [], …)`，而 `request()` **自己会再写一帧**
    ——等于给打印机**两个连接包**，第二个还是 `len=0` 的畸形包（`55 55 C1 00 C1 AA AA`）。老固件很可能因此把链路晾了。
    现在只发一次连接包（没应答才把**同一个带 `0x03` 的**包再发一遍），发完**停 250ms** 再发命令。
  - **策略改成"不等应答也往下走"**：设置类命令走 `soft()`——等 1.2s，没应答就记一句、继续；**连两条没应答就不再等**
    （不再一条一条白等），行照发；`0xA3` 轮询**连三次没回应就收工**；最后 `print()` 返回 `{printed:false}`，
    页面显示"位图已全部发出、但打印机没有回报进度——看纸出没出来"。绝不把 240 行卡在半路。
  - **日志里 `←` 开头的是打印机原话**（每个收到的帧都记命令码 + 前 32 字节）——下一轮排查全靠它。
    另外加了「诊断（只问不打印）」按钮（`#d11Probe`）：`0xA5[01]`、`0xDC[04]`、`0xDC[03]`（打印头宽度）、
    `0x40[08]`（型号）、`0x40[01]`、`0x40[0b]`、`0x40[09]`、`0x1A[01]` 逐条问，把应答写进日志。
  - **还没确认的（等诊断日志）**：① 这台机器是不是"设置命令不回应答但照打"（新策略正好能过）；
    ② 会不会是**新一代 D11 固件用 v4 流程**（300dpi / 144 点、`PrintStart` 9 字节带 speed、没有 `0x03` 开页）——
    `0x40[08]` 回上来的型号号能定这件事（`0x1000`=B1、`0x1001`=B1 Pro、`0x1200`=M2-H 那张表在 `docs/protocol-v4.md`）；
    ③ 打印头到底是 96 点还是 144 点（`0xDC[03]` 的 4-5 字节）。
  - 验法：手势不用改，重新点一遍「打印测试条」；日志现在会逐条打出 `→`（我们发的）与 `←`（它回的）。
    JS 单测加了"只答连接包的假打印机"：**33 项**（新增"连接包只发了一次""诊断发了 8 条探针""不回应答不抛异常、
    24 行照发、照样发结束命令"）+ 页面测试 22 项；`check-outbound-pack.ps1` **53 项**（多"页面有诊断按钮"）。
  - **这台工作台的坑**：PowerShell 会话跑过一串 `deploy-*.bat` 之后有时会丢 PATH（`node`、`cmd`、`echo`、`Get-Content`
    全报"不是内部或外部命令"）。用**绝对路径** `C:\Program Files\nodejs\node.exe`，或者把命令写成 `.bat`
    （`F:\build-ofbiz\run-js-tests.bat`）用 create_and_run_task 跑；`cmd` 里的 `&` 在 PowerShell 下要先 `cmd /c` 包一层。

- **真机第一轮之后：别再等一个它从来不答的进度（Step 263）**：用户把 D11-B3180030 的诊断日志和两张照片贴回来——
  测试条与 QR 标签**都印出来了**，但日志里 `0xA3`（打印进度）**一次都没回**，旧代码为此白等 12 秒才走完一单。
  现在 `print()` 的顺序是：发位图 → **先挂 `0xE0`（这一页印完）的监听** → 发 `0xE3` 关页 →
  成功判据是 `0xE0` 或关页应答 `0xE4`（真机两者都有）→ 都没有才去轮询 `0xA3`（5 秒、两轮无回应就收工）→ 发 `0xF3`。
  **`0xE0` 的监听必须在 `0xE3` 之前挂**：这台机器关页后会**主动**发 `0xE0 0001`，晚一步就收不到。
  同时把几处“明知它不答还要等”的地方收掉：`hello()` 第一条 `0xA5` 没应答就**不再试** `0xDC[04]`/`0xDC[03]`
  （`silentHello`）；`soft()` 在第一条没应答之后窗口从 1.2 秒缩到 0.5 秒（两条之后干脆不等）。
  同样 120 行的标签：旧 12 秒 → 现在 **约 3 秒**。
  **它答什么、不答什么**（2026-11-02 实测，改代码前先看这张表）：答连接包 `C1→C2 01`、`21→31`、`01→02`、`03→04`、
  `13→14`、`15→16`、`E3→E4 01`、`F3→F4 01`、`40[08]→48 02`（型号 `0x0200` = D11）；
  **不回** `0x23` 标签类型、`0x20` 允许清除、`0xA5`/`0xDC` 握手、`0x1A`、`0xA3` 进度；关页后主动推 `0xE0 0001`。
  所以 `0x23`/`0x20` 是“发了但不回、照样生效”，**不要因为没回执就判定打印失败**。
  另外两件顺手修的：① 连接日志原来打成「打印机已应答连接（194）」（打的是命令字节），现在是**数据首字节**；
  ② 项目名换行阈值从 `space > take * 0.6` 收到 **0.35**——真机印出来是 “Cost test proje / ct”，
  现在按空格断成 “Cost test / project”（`outboundLabel.ftl` 的 `wrapLines`）。
  JS 单测加了一台**按真机脾气应答的假打印机**（`d11Driver()`：答连接与设置命令、`0xA3` 不回、关页后推 `0xE0`）：
  `niimbot-test.js` **39 项**（多 6 项：结果说打完了、不到 5 秒、120 行全发、**一次 `0xA3` 都没发**、收到过 `0xE0`、
  `0x23`/`0x20` 没应答也不影响后面的命令）、`d11-page-test.js` **22 项**（把“轮询过打印状态”改成“收到这一页印完的事件”）。
  回归：单测 254、`check-outbound-pack.ps1` 53、`verify-outbound-page.ps1` 22、`verify-outbounds.ps1` 13、
  `smoke-dev-pages.ps1` 28 全过；三套实例的 `js/niimbot.js` 与 `outboundLabel.ftl` 逐文件 SHA256 一致
  （生产 8453 的 admin 口令已经被改过，所以生产只验“发出去的驱动是新的”+ 文件哈希，没有跑页面巡检）。
  看图：`F:\build-ofbiz\shot-d11-bitmap3.ps1`（只写 `d11\harness.html`，**别覆盖 `js-check\d11-label-test.html`**，
  那是页面测试的夹具）+ `shot-d11-263.bat`（Edge headless，窗口要拉到 2400 高才看得到画出来的位图）。
  **改 JS 测试文件里的中文断言别用 `.ps1` 做 `String.Replace`**：PS 5.1 按 ANSI 读 `.ps1`，中文变乱码、
  `Replace` 静默不命中（这次两处断言就是这么没改上，跑完还是旧名字），直接编辑文件或用带 BOM 的脚本。

- **点打印报 “GATT Server is disconnected”：先重启电脑的蓝牙（Step 266）**：2026-11-02 用户点「打印」，
  系统弹框里选到了 `D11-B3180030`，随后红字
  `GATT Server is disconnected. Cannot retrieve services. (Re)connect first with device.gatt.connect.`。
  **重启电脑后就好了**——那是 Windows 蓝牙栈的状态，不是页面或代码（服务器侧全部正常：标签页有
  `data-d11-print`、`niimbot.js` 200、`outboundQr` 200）。所以遇到这句先按顺序试：
  ① 关掉手机里的精臣 App、关掉其它还开着的标签页（BLE 只认一个中心）；② 打印机断电再上电；
  ③ **重启电脑蓝牙/电脑**（这次就是这一条）。
  顺手把代码也做厚了一点（`niimbot.js`）：`openGatt()` 在 `getPrimaryService` 报这句时**先 `disconnect()`、
  停 600ms 再连，最多三次**（这种情况 `gatt.connect()` 会先 resolve、链路紧跟着被对端断掉）；三次都不行时把
  Chrome 的原话换成能操作的中文（点名手机 App / 另一个标签页）；`device.addEventListener('gattserverdisconnected')`
  把 `characteristic` 清掉，页面下次点打印会自己重连，而不是往一个死通道上写。
  回归：`%TEMP%\jup\js-check\gatt-retry-test.js`（**11 项**：第一次就断能自己连上、只发一次连接包、
  一直接不住时三次为止且话术点到了手机/标签页、掉线后 `characteristic` 被清掉），`run-js-tests.bat` 已加进这一套
  （39 + 22 + 11）。**`js/` 是静态文件**，改完直接复制进三套实例的 `plugins/mfg/webapp/mfg/js/` 就生效，不必重启
  （`deploy-niimbot.ps1`）。

- **待办：B1 Pro（300dpi、50mm 宽）的代码已写好，等真机验（2026-11-03 立的，Step 285 已按 v4 改完）**：用户问过“B1 Pro 是 50mm 宽的吧？
  买 50×30mm 的标签纸吗”，确认过规格——**B1 Pro 是 300dpi、标签宽 20–50mm、长 8–200mm，起始套装就是 50×30mm（230 张）**，
  买 50×30 没问题；它是**自己的标签纸**，D11 的 12mm 胶带装不上去（反之亦然）。
  **打印头 567 点 ≈ 48mm**（左右各留 1mm 白边），**不是 50mm**。它走的是**另一套 v4 流程**
  （`PrintStart` 9 字节带 speed、没有 `0x03` 开页那一步），`niimbot.js` 现在只写了
  **D11/D110 这一代**（203dpi、96 点、`0x03` 开页），所以买回来直接点「打印」不会工作。
  真要做的时候按这个顺序（用户已认可）：① `niimbot.js` 的位图参数按机型分辨（96 点 / 567 点，页高 mm×8 与 mm×300/25.4）；
  ② 补 v4 的打印流程分支（`0x01` 的 data 长度与 speed、去掉 `0x03` 开页、行包 `0x85` 的 stride 变成 ceil(567/8)=71 字节）；
  ③ 标签页加「50×30」纸型，纸上一律用**大码**（32×32mm，整份清单 420 字节装得下，比 12mm 上的小码有用得多）；
  ④ 假打印机单测覆盖两套流程（`gatt-retry-test.js` 里那台假机器按 96 点写的，要参数化）。
  **协议差异只信实测**：`F:\build-ofbiz\run-js-tests.bat` 那套假打印机是照 D11 的脾气写的，B1 Pro 的应答表得用
  真机日志（页面上的「诊断」按钮 + `←` 那几行）重新填，别照抄。
  **Step 285 已按上表做完 ①②③④**（纸型选择、v4 流程、40×30 与 50×30、两套流程的单测），
  **Step 286 用真机日志纠了偏差**：这台 B1 是 **203dpi / 384 点**、走老流程（v4 留给 B1 Pro），
  按 300dpi 发出去的第一次打的是空白条——细节见 Step 285/286 那一节。

- **测试数据把开发库灌满了：清一次，并让 IT 打测试实例（Step 239）**：几个月下来开发库里
  **383 个开发项目**、268 个型号、728 个工单、3959 个批次、13192 条流水、1152 张到货单，几乎全是
  `mfg-it.bat` 与 `verify-m*.ps1` 造出来的（IT 每跑一次就建 4 个项目 + 2 个型号 + 一堆单据）。
  结果就是用户「在产品开发里找不到自己的板子」——列表最上面全是今天的空项目。
  两件事：
  ① **`mfg-it.bat` 默认打测试实例 8095**（`-Dofbiz.url`，可用 `OFBIZ_IT_URL` 覆盖），开发库不再被灌；
  ② **`tools/purge-test-data.sql`**：停实例 → 备份 `runtime\data\derby` → ij 跑它 → 起实例。
     它**只删带标识的测试数据**（IT 的型号 `ITMFG`/`COSTM`/`ITFZ…`/`RSVM…`/`RSV…`/`INV…`、IT 的料号、
     IT 的客户名与供应商名），**保留** `DEV-261031-04`（手工导入真板子 Fritzing BOM 的那个项目，
     连它的 12 张出库单）与真实采购的批次；开发层则**只留这一个项目**（EOL 的测试项目连
     steps / gates / issues / devBom / outbound 一起删，并删掉它们压在货架上的预留流水，最后按
     `recalcLotStock` 的公式重算每个批次的在库/预留/可用）。
     实测：项目 383→1、型号 268→150、工单 728→57、批次 3959→3042、流水 13192→3581、
     到货单 1152→1084、`itu*` 测试账号全部停用（`USER_LOGIN` 有外键，只能停不能删——和 Step 126 一样）。
     **两个坑**：① **先把 id 收进 `SESSION.*` 临时表再删**——写成 `IN (SELECT … 大表)` Derby 会对每一行
     重跑子查询，一条 delete 跑了十分钟（第一版就是这么被 kill 的）；② 子表先删（实体有真外键），
     顺序不是装饰。验法 `verify-purge.ps1`（14 项：只剩一个项目、BOM 13 行还在、出库历史还在、
     型号/工单/批次里查不到 IT 的东西）。
  **注意**：`DEV-261031-04` 的**名称还是「Cost test project」**、型号已经清空（它本来就是 IT 建的项目，
  后来往里手工导入了真板子 BOM）——要改名就在「立项 / 修改项目」表单里改，研发 BOM 挂在项目上、
  与型号无关。
  **Step 240 又把 `verify-m*.ps1` 留下的那批也清了**（同一个 `tools/purge-test-data.sql` 的第 4 段）：
  这些脚本会签字——型号 `PS…`（页面脚本）/ `LCIT…`（学习曲线）/ `B5X` / `orpah-client-demo-bb`，
  店铺名 `PS taobao`、`Page supplier`、`pcb shop`、`old parts shop`、`undated shop`，客户名 `PS …`、
  `ACME`、`Taobao buyer`，库位 `PS-A-…`，软件台账 `Page quote …`。**真实采购按店铺名区分**（`risym`、
  淘宝店铺的中文名等），所以那批批次留着。清完：型号 150→0、工单 57→0、SN 589→0、售后 184→0、
  出库单以外的单据基本归零，批次 3042→**2457**、到货单 1084→**887**（剩下的都是真实采购），
  出库单仍是 7 张（都属于 `DEV-261031-04`）。
  验法 `smoke-dev-pages.ps1`（27 项：21 个页面都能渲染且没有 FTL 报错、项目页 13 行 BOM + 出库历史还在、
  型号列表为空、批次台账仍有真实采购）。

## 兄弟组件 langhua-ofbiz-learningcurve

- 部署到 `plugins/learningcurve`；`deploy-lc.bat`（`lc-deploy.txt`）、`run-tests.bat`（40 个单元测试，需要 jama
  `C:\Users\...\.m2\repository\gov\nist\math\jama\1.0.3\jama-1.0.3.jar`）、`lc-it.bat`（52 项）、
  `verify-lc.ps1`（84 项页面巡检）
- **它与本组件有数据联动（两个服务）**：`learningCurveMesBatches` 读本组件的 `MfgWorkOrder` + `MfgReport`，
  把每个工单折成一个批次（数量 = 报工合格数之和，数值 = 报工工时之和）喂给学习曲线；
  `learningCurveMesPeriods` 按 `reportDate` 分日/ISO 周/月，一个期间一个批次——与本组件报表页同一口径；
  因此改 `MfgReport` 的字段或语义时要同步检查那边
- 联动入口：报表页 `/mfg/control/reports` 尾部的「喂进学习曲线」链接带 `mesGroupBy` + `mesFrom` + `mesTo`，
  目标 `/learningcurve/control/main`（两个 webapp 会话不共享）；学习曲线那边只有带了这些参数才用期间取点，
  否则直接打开仍是样例数据
- **学习曲线能把工时写回型号**（Step 47）：那边 `learningCurveApplyStandardHours` 直接改
  `MfgProduct.standardHours` + `standardHoursSource='LEARNING_CURVE'` + `standardHoursBaseQty` + `standardHoursEstimateRef`，
  所以改 `MfgProduct` 工时字段时要同步检查那边；`productSave` 发现数值变了会把来源退回 `MANUAL`
- **`snPrefix` 是 `very-short`（10 字符）且默认取型号编码**：型号编码超过 10 位又不给 `snPrefix` 时，
  过去是 Derby 报错→错误页（HTTP 200，巡检看不出来），现在 `productSave` 直接返回中文错误；
  巡检脚本建型号用 `PSLC<HHmmss>` 这种 10 位码
- **密码算法：PBKDF2WithHmacSHA512 + 210000 次，前提是打了 `../ofbiz-patches/` 的 HashCrypt 补丁（Step 118/120）**：
  三套实例的 `framework/security/config/security.properties` 现在都是
  `password.encrypt=true` / `password.encrypt.hash.type=PBKDF2WithHmacSHA512` / `password.encrypt.pbkdf2.iterations=210000`
  （改完**必须重启实例**）。新密码写成 `{PBKDF2-SHA512}210000$<base64盐>$<base64摘要>`；
  老的 `$SHA$…` / `{SHA}…` / 裸 hex 各按自身前缀校验，所以升级算法**不用让任何人重设密码**。
  **24.09.07 原版 PBKDF2 是坏的**：`HashCrypt.doComparePbkdf2` 把盐多做了一次 `Arrays.toString`
  （`Arrays.toString(Base64.decode(parts[1]…))`），与写入时的 `salt.getBytes()` 不是同一串，PBKDF2 写进去的密码
  **永远验不过**（与 HMAC 选 SHA1/256/384/512 无关，bug 在选算法之前）。实测：打补丁前切到
  `PBKDF2WithHmacSHA512`/`PBKDF2WithHmacSHA256` + 210000，`mfgUserResetPassword` 写出的 `{PBKDF2-…}` 登录都回登录页；
  打上 `../ofbiz-patches/apply-hashcrypt-pbkdf2.ps1`（就是 upstream trunk 那一行回移）后立刻正常。
  **换 OFBiz 版本 / 重新解包实例 = 补丁丢失**，那时 `hash.type` 得先改回 `SHA-512`，否则一改密码就登不进去；
  重打补丁用 `powershell -File ../ofbiz-patches/apply-hashcrypt-pbkdf2.ps1 -Instance <实例目录>`（幂等，自带 `gradle jar`）。
  **别再折腾“换更强算法”**：JDK（到最新 GA）的 `SecretKeyFactory` 只有 PBKDF2 家族，**没有 Argon2/scrypt/bcrypt**，
  换 JDK 只带来 TLS/抗量子（ML-KEM、ML-DSA）的收益，不会让口令更难破；强度旋钮是 `pbkdf2.iterations`。
  真要 Argon2id 得引库（Bouncy Castle `Argon2BytesGenerator` 或 argon2-jvm）**并再改一次 `HashCrypt`**
  （`comparePassword` 没有外来算法的插槽），代价与取舍见 `../ofbiz-patches/README.md` 第 5 节——**已评估，不做**。
- **两套实例并存要改的不只是 web 端口**：管理套接字（`AdminServerContainer`，默认 `127.0.0.1:10523`）不在
  `framework/*/ofbiz-component.xml` 里，而是系统属性 `ofbiz.admin.port`；没改的话第二个实例启动到
  `admin-container` 就 `Couldn't create server socket` 退出。`start-prod.bat` 用 `JAVA_TOOL_OPTIONS=-Dofbiz.admin.port=10623`
- **导入用 CSV 同时接受逗号与 Tab**（`splitCsvLine`），并忽略 UTF-8 BOM（`parseBomCsv`/`parseLotCsv` 里的 `\uFEFF`）：
  这样从 Excel 选一块直接粘贴就能用；`#` 开头是注释，所以表头行必须写成 `#料号,名称,...`，否则会被当成料号
- **`<ofbiz-component>` 没有 `title` 属性**：24.09 的 XSD 不认，启动/`loadAll` 会报 `cvc-complex-type.3.2.2`（只是 warning 级别，但污染日志）
- **权限种子只能引用全新库里存在的组**：授给 `FULLADMIN`（新建库里不存在）会违反外键 `SEC_GRP_PERM_GRP`，
  让 `--load-data` 整个回滚、`loadAll` 失败——踩过；只授 `SUPER`
- 两个组件的关系图画在 `langhua-ofbiz-mfg/README.md` 的「与学习曲线组件的关系」（mermaid，
  两组件结构一致时的单一出处；孪生份在学习曲线 README 的「与 MES 联动」）
- 屏幕 `main` / `records` / `recordDetail`，模板 `estimation.ftl` / `records.ftl` / `recordDetail.ftl`
- 同一套装饰器做法：`lc-decorator` + `webapp/learningcurve/decorator.ftl` + `css/lc.css`，
  `pageTitle`（学习曲线估算 / 估算记录 / 估算详情）、`activeMenu`（estimate / records）
- 三个模板保留自己的 `<h1>`；`recordDetail.ftl` 里还有「记录不存在」分支和 CSV/返回链接那一段，别删
- 趋势图是手写 SVG：`<text>` 默认黑色，必须 `svg text { fill: var(--fg-muted) }` 才能在深色底上看见
