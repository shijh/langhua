<#ftl encoding="UTF-8">
<#--
  蓝牙秤探测（Step 308）：先看清楚一台 BLE 设备有什么服务、推什么字节，再决定要不要把它做成正式功能。

  为什么单独一页：体重秤的协议各家不同——标准体重秤服务（0x181D / 0x2A9D）只有少数几家在用，
  国产称重模块多半是厂商自定义服务（fff0 / ffe0 / Nordic 透传），帧格式只能从真机字节里认。
  所以这一页只做三件事：连上、把 GATT 树列出来、把收到的通知按十六进制 + ASCII 打出来。

  前提与标签机那一页一样：Chrome / Edge，且地址是 http://localhost:端口（自签证书的 https 不算安全上下文）。
-->
<h1>蓝牙秤探测</h1>
<p class="hint">
    用本机蓝牙读一台 BLE 设备（新买的电子秤）的原始数据：连上以后把它的服务 / 特征值列出来，
    能推送的自动订阅，收到什么都按<b>十六进制 + ASCII</b> 打在下面。
    这个页面只读不写库，也不会改任何单据——验通了再把「读数」接进正式功能。
    台面上那台秤在系统蓝牙列表里的名字是 <b>PC-C02Pro</b>（到货单里的「称」按钮会按这个名字找到它）。
</p>

<fieldset id="bleProbe" data-ble-probe="1" data-ble-supported="">
    <legend>第 1 步　连上秤</legend>
    <p>
        <button type="button" id="bleScan" data-ble-scan="1">搜索蓝牙设备</button>
        <button type="button" id="bleDisconnect" class="secondary" data-ble-disconnect="1">断开</button>
        <span id="bleState" class="hint" data-ble-state="">还没有连</span>
    </p>
    <p class="hint" id="bleSupport" data-ble-support=""></p>
    <details>
        <summary class="hint">允许访问的服务（连上却看不到服务时，把它的 UUID 加一行再连）</summary>
        <p class="hint">
            浏览器只把这张清单里的服务交给页面，所以清单外的服务列不出来（浏览器会报
            <code>No Services</code>）。一行一个 UUID；<code>0x181d</code> 这种短写法也认。
        </p>
        <textarea id="bleServices" rows="8" cols="52" data-ble-services="1"></textarea>
    </details>
    <p class="hint">
        秤只在广播时才看得见：先装上电池 / 上电，有的要<b>踩一下</b>或按一下按钮才会亮起蓝牙。
        手机上的秤 App 先关掉——BLE 一次只让一个中心连着。
    </p>
</fieldset>

<fieldset>
    <legend>第 2 步　它有什么</legend>
    <div id="bleTree" class="ble-tree" data-ble-tree="1" data-ble-has-scale="">
        <p class="hint">连上以后这里会列出服务与特征值。</p>
    </div>
</fieldset>

<fieldset>
    <legend>第 3 步　它推什么</legend>
    <p>
        当前读数：<b id="bleReading" class="ble-reading" data-ble-reading="">—</b>
        <span id="bleStable" class="hint" data-ble-stable=""></span>
    </p>
    <p class="hint" id="bleSource" data-ble-source="">
        认得出的协议会直接显示读数：标准体重秤（0x181D）按规范算成 kg；你这台桌面秤（<code>c7</code> 开头的
        10 字节帧、3 字节大端 × 0.1 g、第 4 字节最高位是负号、末字节是异或校验）已经写进解码里；
        文本帧（例如 <code>ST,GS,+  1.234kg</code>）也会自动认出来。别的协议看下面的原始字节。
    </p>
    <p id="bleBytes" class="ble-bytes" data-ble-bytes="">还没有收到数据：连上以后秤一般每隔一秒推一包。</p>
    <p>
        对照：秤上显示
        <input type="number" id="bleTarget" step="0.1" size="8" placeholder="例如 -14.5" data-ble-target="1"/>
        <select id="bleUnit" data-ble-unit="1">
            <option value="g" selected>克（g）</option>
            <option value="oz">盎司（oz）</option>
        </select>
        <span class="hint">（填上它，表里对得上的那一行会打 ★；<b>负数照填</b>，重量按绝对值比，
            负号在状态字节里——这台秤实测是第 4 字节的最高位：`01` → `81`）</span>
    </p>
    <div id="bleWindows" class="ble-windows" data-ble-windows="1"></div>
    <p id="bleVerdict" class="ble-verdict" data-ble-verdict=""></p>
    <p class="hint">
        这张表把每一包都按<b>两字节窗口</b>算了一遍：「小端」「大端」是两种字节序的整数，
        「小端 0.1g」「大端 0.1g」是把每个单位当 0.1 g 时的克数（这台 5 kg / 0.1 g 的秤实测是
        <b>大端 0.1 g</b>：`00 91` = 145 = 14.5 g）。
        做法：先在秤上切回克，放一件已知重量的东西，把秤上的数字填进对照框（单位选克），
        对得上的那一行会变绿打 ★，上面那一行直接写出“哪两个字节、怎么读”；
        再把秤切到盎司、单位换成盎司，看同一件东西是否还是同一行。
    </p>
    <p>
        发一条命令（可选）：
        <input type="text" id="bleWrite" size="34" placeholder="十六进制，例如 01 或 1b 07" data-ble-write="1"/>
        <select id="bleChar" data-ble-char="1"><option value="">（连上后选特征值）</option></select>
        <button type="button" id="bleSend" data-ble-send="1">发出去</button>
    </p>
    <p class="hint">
        有的秤要先收一条“开机 / 换单位 / 连续传输”才会推数据，命令看它的 App 抓包或说明书。
    </p>
    <p>
        <button type="button" id="bleCopy" class="secondary" data-ble-copy="1">复制日志</button>
        <button type="button" id="bleClear" class="secondary" data-ble-clear="1">清空日志</button>
    </p>
    <pre id="bleLog" class="ble-log" data-ble-log="1"></pre>
    <p class="hint">
        把上面的日志发我（<code>←</code> 开头是秤推的，<code>→</code> 是我们发的）就能定协议：
        哪一包里的哪两个字节是重量、单位是什么。
    </p>
</fieldset>

<#-- 静态 js 要带版本号：浏览器会缓存它，改了文件不加 v 就还是跑旧脚本（改一次加一） -->
<script src="/mfg/js/bleprobe.js?v=2"></script>
<script>
    (function () {
        var lib = window.mfgBleProbe;
        var box = document.getElementById('bleProbe');
        var scanButton = document.getElementById('bleScan');
        var disconnectButton = document.getElementById('bleDisconnect');
        var state = document.getElementById('bleState');
        var support = document.getElementById('bleSupport');
        var servicesBox = document.getElementById('bleServices');
        var tree = document.getElementById('bleTree');
        var reading = document.getElementById('bleReading');
        var source = document.getElementById('bleSource');
        var logBox = document.getElementById('bleLog');
        var writeBox = document.getElementById('bleWrite');
        var charSelect = document.getElementById('bleChar');
        var sendButton = document.getElementById('bleSend');
        var bytesLine = document.getElementById('bleBytes');
        var windowsBox = document.getElementById('bleWindows');
        var targetBox = document.getElementById('bleTarget');
        var unitBox = document.getElementById('bleUnit');
        var verdictLine = document.getElementById('bleVerdict');
        var stableLine = document.getElementById('bleStable');
        var copyButton = document.getElementById('bleCopy');
        var clearButton = document.getElementById('bleClear');
        if (!lib || !box) { return; }

        var probe = new lib.Probe(log);
        var writable = [];
        /* 稳定判定：称重入账要求 1.5 秒内波动 ≤ 0.2 g（与 js/scale.js 同一套判据） */
        var watcher = new lib.StableWatcher(1500, 0.2);
        /* 每两个字节一组的变化次数：有东西放上去以后只有重量那两组会一直涨 */
        var changedCount = {};
        var previousPacket = null;
        var lastRows = [];
        var targetGrams = 0;
        var targetValue = 0;
        var targetUnit = 'g';

        function stamp() {
            var now = new Date();
            function two(n) { return (n < 10 ? '0' : '') + n; }
            return two(now.getHours()) + ':' + two(now.getMinutes()) + ':' + two(now.getSeconds());
        }

        function log(line) {
            logBox.textContent += stamp() + '  ' + line + '\n';
            logBox.scrollTop = logBox.scrollHeight;
        }

        function say(text, style) {
            state.className = style ? style : 'hint';
            state.textContent = text;
        }

        function el(tag, className) {
            var node = document.createElement(tag);
            if (className) { node.className = className; }
            return node;
        }

        function clear(node) {
            while (node.firstChild) { node.removeChild(node.firstChild); }
        }

        /* 读数：数字照原样，单位单独写，方便一眼看出 kg 还是 lb；秤切到盎司时两种都写出来 */
        function showReading(found) {
            var text = found.value + ' ' + found.unit;
            if (found.shownUnit && found.shownUnit !== found.unit) {
                text = found.shownValue + ' ' + found.shownUnit + ' = ' + found.value + ' ' + found.unit;
            }
            reading.textContent = text;
            reading.setAttribute('data-ble-reading', text);
            source.textContent = found.source + (found.detail ? '　' + found.detail : '');
            log('≈ 读数 ' + text + '　' + found.source);
            if (found.unit !== 'g' || String(found.source).indexOf('0xc7') < 0 || !stableLine) {
                return;
            }
            /* 稳定判据的分辨率跟着秤的单位走：克是 0.1 g，盎司一档是 0.01 oz ≈ 0.28 g */
            watcher.tolerance = found.shownUnit === 'oz' ? 0.6 : 0.2;
            var state = watcher.feed(Math.abs(found.value));
            stableLine.setAttribute('data-ble-stable', state.stable ? 'Y' : 'N');
            stableLine.className = state.stable ? 'ok' : 'hint';
            stableLine.textContent = state.stable
                ? '稳定 ✓（1.5 秒内波动 ' + state.spread.toFixed(1) + ' g，可采用）'
                : '正在变化（最近 ' + state.count + ' 包，波动 ' + state.spread.toFixed(1) + ' g）';
        }

        /* GATT 树：服务一行，下面一张小表列特征值与属性 */
        function renderTree(services) {
            clear(tree);
            writable = [];
            var scale = false;
            services.forEach(function (row) {
                if (lib.isScaleService(row.uuid)) { scale = true; }
                var block = el('div', 'ble-service');
                block.setAttribute('data-ble-service', row.uuid);
                var head = el('p');
                var code = el('code');
                code.textContent = lib.shortUuid(row.uuid);
                head.appendChild(code);
                if (row.name) {
                    var name = el('span', 'hint');
                    name.textContent = '　' + row.name;
                    head.appendChild(name);
                }
                block.appendChild(head);
                var table = el('table', 'inner');
                var headRow = el('tr');
                ['特征值', '属性', '用途', '操作'].forEach(function (title) {
                    var th = el('th');
                    th.textContent = title;
                    headRow.appendChild(th);
                });
                table.appendChild(headRow);
                row.characteristics.forEach(function (one) {
                    table.appendChild(characteristicRow(one));
                });
                block.appendChild(table);
                tree.appendChild(block);
            });
            tree.setAttribute('data-ble-has-scale', scale ? 'Y' : 'N');
            if (!scale) {
                var note = el('p', 'hint');
                note.textContent = '这台设备没有标准体重秤服务（0x181D）：大概率是厂商自定义协议，'
                    + '踩一下秤，看下面第 3 步的原始字节。';
                tree.appendChild(note);
            }
            fillWriteTargets(services);
            autoSubscribe(services);
        }

        function characteristicRow(one) {
            var row = el('tr');
            row.setAttribute('data-ble-characteristic', one.uuid);
            var id = el('td');
            var code = el('code');
            code.textContent = lib.shortUuid(one.uuid);
            id.appendChild(code);
            row.appendChild(id);

            var props = el('td');
            props.textContent = lib.propertyText(one.properties) || '—';
            row.appendChild(props);

            var use = el('td');
            var uses = [];
            if (one.properties.notify || one.properties.indicate) { uses.push('推送读数'); }
            if (one.properties.read) { uses.push('可以读一次'); }
            if (one.properties.write || one.properties.writeWithoutResponse) { uses.push('可以写命令'); }
            use.textContent = uses.join(' / ') || '—';
            row.appendChild(use);

            var actions = el('td');
            if (one.properties.read) {
                var readButton = el('button', 'secondary');
                readButton.type = 'button';
                readButton.textContent = '读一次';
                readButton.setAttribute('data-ble-read', one.uuid);
                readButton.addEventListener('click', function () {
                    probe.read(one.object).catch(function () {
                        say('这一项读不出来', 'error');
                    });
                });
                actions.appendChild(readButton);
            }
            if (one.properties.notify || one.properties.indicate) {
                var status = el('span', 'hint');
                status.setAttribute('data-ble-subscribed', 'N');
                status.textContent = '　未订阅';
                actions.appendChild(status);
                one.status = status;
            }
            row.appendChild(actions);
            return row;
        }

        /* 能推送的一律先订阅上：踩一下秤就该出数，不用再点一遍 */
        function autoSubscribe(services) {
            services.forEach(function (row) {
                row.characteristics.forEach(function (one) {
                    if (!(one.properties.notify || one.properties.indicate)) { return; }
                    probe.subscribe(one.object).then(function () {
                        if (!one.status) { return; }
                        one.status.textContent = '　已订阅';
                        one.status.setAttribute('data-ble-subscribed', 'Y');
                    }).catch(function (error) {
                        log('订阅 ' + lib.shortUuid(one.uuid) + ' 失败：' + ((error && error.message) || error));
                    });
                });
            });
        }

        function fillWriteTargets(services) {
            clear(charSelect);
            var none = el('option');
            none.value = '';
            none.textContent = '（选要写的特征值）';
            charSelect.appendChild(none);
            writable = [];
            services.forEach(function (row) {
                row.characteristics.forEach(function (one) {
                    if (!(one.properties.write || one.properties.writeWithoutResponse)) { return; }
                    writable.push(one);
                    var option = el('option');
                    option.value = String(writable.length - 1);
                    option.textContent = lib.shortUuid(row.uuid) + ' / ' + lib.shortUuid(one.uuid);
                    charSelect.appendChild(option);
                });
            });
            if (writable.length === 1) {
                charSelect.value = '0';
            }
        }

        probe.onTree = renderTree;
        probe.onReading = showReading;

        /*
         * 每一包都过一遍：先把原始字节写出来（一个字节两位，带偏移），再把两字节窗口的表算出来。
         * 厂商自定义协议只能这么读——重量在哪两个字节里、是什么单位，靠「表里的数跟秤上显示的对上」定。
         */
        probe.onPacket = function (uuid, bytes) {
            var hex = lib.hexOf(bytes);
            var spaced = hex.replace(/(..)/g, '$1 ').replace(/\s+$/, '');
            bytesLine.textContent = '最新一包（' + bytes.length + ' 字节，来自 ' + lib.shortUuid(uuid) + '）：'
                + spaced;
            bytesLine.setAttribute('data-ble-bytes', hex);
            var rows = lib.byteWindows(bytes, previousPacket);
            rows.forEach(function (row) {
                if (row.changed) {
                    changedCount[row.offset] = (changedCount[row.offset] || 0) + 1;
                }
            });
            previousPacket = bytes;
            lastRows = rows;
            drawWindows();
        };

        /* 秤上显示多少（克或盎司）就填多少：对得上的那一行打 ★，并在表下面写出结论 */
        function matchesTarget(row) {
            return !!lib.matchWindow(row, targetValue, targetUnit);
        }

        function drawWindows() {
            clear(windowsBox);
            if (!lastRows.length) { return; }
            var table = el('table', 'inner');
            var head = el('tr');
            ['位置', '原始', '小端', '大端', '小端 0.1g（克）', '大端 0.1g（克）', '变化']
                .forEach(function (title) {
                    var th = el('th');
                    th.textContent = title;
                    head.appendChild(th);
                });
            table.appendChild(head);
            var found = null;
            lastRows.forEach(function (row) {
                var match = lib.matchWindow(row, targetValue, targetUnit);
                var count = changedCount[row.offset] || 0;
                var line = el('tr');
                line.setAttribute('data-ble-window', row.offset);
                if (match) {
                    line.className = 'match';
                    line.setAttribute('data-ble-match', match.order + ' ' + match.scale);
                    if (!found) { found = { row: row, match: match }; }
                } else if (row.changed) {
                    line.className = 'changed';
                }
                function cell(text, className) {
                    var td = el('td', className || '');
                    td.textContent = text;
                    line.appendChild(td);
                    return td;
                }
                cell(row.offset);
                cell(row.raw, 'num nowrap');
                cell(String(row.little), 'num');
                cell(String(row.big), 'num');
                cell(row.littleTenthGrams.toFixed(1), 'num');
                cell(row.bigTenthGrams.toFixed(1), 'num');
                cell((count ? String(count) : '—') + (match ? ' ★' : ''), 'num');
                table.appendChild(line);
            });
            windowsBox.appendChild(table);
            showVerdict(found);
        }

        /* 结论行：直接说出“重量在哪两个字节、怎么读”，不用再对着十六进制看 */
        function showVerdict(found) {
            if (!verdictLine) { return; }
            if (!(Math.abs(targetValue) > 0)) {
                verdictLine.className = 'ble-verdict';
                verdictLine.textContent = '';
                verdictLine.removeAttribute('data-ble-verdict');
                return;
            }
            if (!found) {
                verdictLine.className = 'ble-verdict';
                verdictLine.textContent = '这一次没有哪两个字节对得上 ' + targetValue
                    + (targetUnit === 'oz' ? ' oz' : ' g') + '：换个重量再试，或者把日志发我。';
                verdictLine.setAttribute('data-ble-verdict', 'none');
                return;
            }
            var raw = found.match.order === '大端' ? found.row.big : found.row.little;
            var unitText = targetUnit === 'oz' ? ' oz' : ' g';
            var shown = found.match.value.toFixed(targetUnit === 'oz' ? 2 : 1) + unitText;
            var signNote = targetValue < 0
                ? '（对照是负值，重量按绝对值算；负号在状态字节的高位里——实测第 4 字节 `01` → `81`）'
                : '';
            verdictLine.className = 'ble-verdict ok';
            verdictLine.textContent = '★ 重量在位置 ' + found.row.offset + '（' + found.row.raw + '）：'
                + found.match.order + '序、' + found.match.scale + ' → ' + shown
                + '（原值 ' + raw + '）' + signNote;
            verdictLine.setAttribute('data-ble-verdict', found.row.offset + ' ' + found.match.order
                + ' ' + found.match.scale);
            /* 读法认出来了，上面的「当前读数」也照这一行写（0x181D 那一路另有解析） */
            reading.textContent = shown;
            reading.setAttribute('data-ble-reading', shown);
        }

        /* 清单：一行一个 UUID；`0x181d` 这种短写法补成 128 位 */
        function servicesFromBox() {
            var lines = String(servicesBox.value || '').split(/\r?\n/);
            var list = [];
            for (var i = 0; i < lines.length; i++) {
                var line = lines[i].replace(/#.*$/, '').trim().toLowerCase();
                if (!line) { continue; }
                var short = /^(?:0x)?([0-9a-f]{4})$/.exec(line);
                if (short) {
                    line = '0000' + short[1] + '-0000-1000-8000-00805f9b34fb';
                }
                list.push(line);
            }
            return list;
        }

        servicesBox.value = lib.defaultServices.join('\n');

        if (!lib.supported()) {
            var why = lib.whyNotSupported();
            support.className = 'error';
            support.textContent = why;
            box.setAttribute('data-ble-supported', 'N');
            scanButton.disabled = true;
            disconnectButton.disabled = true;
            sendButton.disabled = true;
            log(why);
        } else {
            box.setAttribute('data-ble-supported', 'Y');
            support.textContent = '这个浏览器可以用蓝牙。';
        }

        scanButton.addEventListener('click', function () {
            clear(tree);
            tree.removeAttribute('data-ble-has-scale');
            charSelect.value = '';
            reading.textContent = '—';
            reading.setAttribute('data-ble-reading', '');
            bytesLine.textContent = '还没有收到数据：连上以后秤一般每隔一两秒推一包。';
            bytesLine.removeAttribute('data-ble-bytes');
            clear(windowsBox);
            changedCount = {};
            previousPacket = null;
            lastRows = [];
            watcher.reset();
            if (stableLine) {
                stableLine.textContent = '';
                stableLine.removeAttribute('data-ble-stable');
            }
            if (verdictLine) {
                verdictLine.textContent = '';
                verdictLine.removeAttribute('data-ble-verdict');
            }
            say('正在连接…');
            probe.connect(servicesFromBox()).then(function (services) {
                say('已连上：' + services.length + ' 个服务', 'ok');
            }).catch(function (error) {
                var text = (error && error.message) || String(error);
                say(text, 'error');
                log(text);
            });
        });

        disconnectButton.addEventListener('click', function () {
            probe.disconnect();
            say('已断开');
            log('主动断开');
        });

        targetBox.addEventListener('input', function () {
            var value = parseFloat(targetBox.value);
            targetValue = isFinite(value) ? value : 0;
            targetGrams = targetUnit === 'oz' ? lib.ouncesToGrams(targetValue) : targetValue;
            drawWindows();
        });

        /* 单位下拉是后来加的：老页面（模板缓存）里没有它时也不能把整段脚本带崩 */
        if (unitBox) {
            unitBox.addEventListener('change', function () {
                targetUnit = unitBox.value === 'oz' ? 'oz' : 'g';
                var value = parseFloat(targetBox.value);
                targetValue = isFinite(value) ? value : 0;
                targetGrams = targetUnit === 'oz' ? lib.ouncesToGrams(targetValue) : targetValue;
                drawWindows();
            });
        }

        sendButton.addEventListener('click', function () {
            var index = charSelect.value;
            if (index === '') {
                say('先选一个能写的特征值', 'error');
                return;
            }
            var bytes;
            try {
                bytes = lib.parseHexInput(writeBox.value);
            } catch (error) {
                say((error && error.message) || String(error), 'error');
                return;
            }
            probe.send(writable[Number(index)].object, bytes).then(function () {
                say('已发出', 'ok');
            }).catch(function (error) {
                say((error && error.message) || String(error), 'error');
            });
        });

        /* 日志要能整段复制走：截图看不清十六进制，粘成文字最省事 */
        function selectLog() {
            var range = document.createRange();
            range.selectNodeContents(logBox);
            var selection = window.getSelection();
            selection.removeAllRanges();
            selection.addRange(range);
        }

        copyButton.addEventListener('click', function () {
            var text = logBox.textContent;
            if (!text) {
                say('日志还是空的', 'error');
                return;
            }
            if (navigator.clipboard && navigator.clipboard.writeText) {
                navigator.clipboard.writeText(text).then(function () {
                    say('日志已复制（' + text.length + ' 个字符）', 'ok');
                }, function () {
                    selectLog();
                    say('浏览器不让直接写剪贴板，已经全选，按 Ctrl+C', 'warn');
                });
            } else {
                selectLog();
                say('已经全选，按 Ctrl+C', 'warn');
            }
        });

        clearButton.addEventListener('click', function () {
            logBox.textContent = '';
            changedCount = {};
            previousPacket = null;
            lastRows = [];
            clear(windowsBox);
            if (verdictLine) {
                verdictLine.textContent = '';
                verdictLine.removeAttribute('data-ble-verdict');
            }
            say('日志已清空');
        });

        /*
         * 没有真机时验页面用：喂一包假数据给**真实的收包路径**（receive：打日志 → 写表 → 认读数），
         * 只动这一页的显示，不写库、不发蓝牙。
         * 浏览器控制台里 `mfgScaleFeed('c7 07 02 11 01 00 45 f7 14 74')` 就能看到读数与表。
         */
        window.mfgScaleFeed = function (hex) {
            probe.receive('0000fff1-0000-1000-8000-00805f9b34fb', lib.parseHexInput(hex));
        };
    }());
</script>
