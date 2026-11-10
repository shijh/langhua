/*
 * Copyright (C) 2010-2026 Tianjin Langhua Ltd.
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

/**
 * 「称重」用的一层薄封装：连上这台蓝牙秤、**等读数稳定 1.5 秒**，再把克数交回给页面。
 *
 * 页面里按顺序引入（bleprobe.js 是驱动，本文件只是把它包成「点一下称一次」）：
 *   <script src="/mfg/js/bleprobe.js"></script>
 *   <script src="/mfg/js/scale.js"></script>
 *
 * 用法：
 *   mfgScale.weigh({
 *       onLog: function (line) { … },          // 进度（选设备、已连上、稳定了…）
 *       onValue: function (grams, state) { … }, // 每一包都回调，state 里带 stable
 *       onStable: function (grams) { … }        // 稳定后回调一次，这里才写单据
 *   }).then(function (session) { session.stop(); });
 *
 * 选设备时默认只列名字以 `PC-C02` 开头的（这台秤叫 PC-C02Pro），免得在耳机手表里找；
 * 传 `namePrefix: null` 就列出全部设备（名字没命中时的退路）。
 * 名字没命中时 reject 的错误带 `notFound: true`——`requestDevice` 要求用户手势，
 * 所以不在这里自己重试，由页面给一个按钮让用户另点一次。
 *
 * 为什么要求稳定：称重入账不能把跳动的数写进单据，1.5 秒内波动 ≤ 0.2 g 才算数（与探测页同一套判据）。
 */
(function (root) {
    'use strict';

    var lib = root.mfgBleProbe;
    if (!lib) {
        return;
    }

    /* 这台秤的服务与特征值（实测：fff0 / fff1，见 AGENTS 的 Step 308~314） */
    var SERVICE = '0000fff0-0000-1000-8000-00805f9b34fb';
    var CHARACTERISTIC = '0000fff1-0000-1000-8000-00805f9b34fb';

    /*
     * 台面上的这台秤广播的名字是 PC-C02Pro（2026-11-11 截图）。
     * 按前缀过滤，系统设备列表里就只剩它，不用在耳机手表里找；
     * 没命中时不自己重试（requestDevice 要求用户手势，弹过一次就失效了），
     * 把 notFound 交给页面—— 由它给一个「列出全部设备」的按钮让用户另点一次。
     */
    var NAME_PREFIX = 'PC-C02';

    var DEFAULT_WINDOW_MS = 1500;
    var DEFAULT_TOLERANCE = 0.2;

    /** 在列出来的服务里找 fff1（重量推送）。 */
    function weightCharacteristicOf(rows) {
        var wanted = CHARACTERISTIC;
        for (var i = 0; i < rows.length; i++) {
            if (String(rows[i].uuid).toLowerCase() !== SERVICE) {
                continue;
            }
            for (var j = 0; j < rows[i].characteristics.length; j++) {
                var one = rows[i].characteristics[j];
                if (String(one.uuid).toLowerCase() === wanted) {
                    return one;
                }
            }
        }
        return null;
    }

    /**
     * 连上秤，等一个稳定的读数。
     *
     * @param {Object} options 见文件头；`namePrefix` 传 null 表示列出全部蓝牙设备
     * @return {Promise} 解析成 `{stop}`；连不上或设备不对时 reject（`notFound` 为真表示名字没命中）
     */
    function weigh(options) {
        var opts = options || {};
        var log = opts.onLog || function () {};
        if (!lib.supported()) {
            return Promise.reject(new Error(lib.whyNotSupported()));
        }
        var prefix = opts.namePrefix === undefined ? NAME_PREFIX : opts.namePrefix;
        var settled = false;
        /* 采用之后不再转发驱动自己的日志（它每收到一包都记一行十六进制），否则刚写的提示会被盖掉 */
        var probe = new lib.Probe(function (line) {
            if (settled) {
                return;
            }
            log(line);
        });
        var watcher = new lib.StableWatcher(
            opts.windowMs > 0 ? opts.windowMs : DEFAULT_WINDOW_MS,
            opts.tolerance === undefined ? DEFAULT_TOLERANCE : opts.tolerance);

        probe.onReading = function (reading) {
            /* 稳定之后就不再理会后面的包：否则页面刚写的「已填入 …」会被下一包读数盖掉 */
            if (settled) {
                return;
            }
            /* 只认这台秤的重量帧（0xc7 帧由驱动解出来，单位是克） */
            if (!reading || reading.unit !== 'g' || String(reading.source).indexOf('0xc7') < 0) {
                return;
            }
            var grams = Math.abs(reading.value);
            /* 稳定判据的分辨率跟着秤的单位走：克是 0.1 g（容差 0.2 g），盎司一档是 0.01 oz ≈ 0.28 g（容差 0.6 g） */
            watcher.tolerance = reading.shownUnit === 'oz' ? 0.6 : 0.2;
            var state = watcher.feed(grams);
            if (opts.onValue) {
                opts.onValue(grams, state, reading);
            }
            if (state.stable) {
                settled = true;
                if (opts.onStable) {
                    opts.onStable(grams, state, reading);
                }
            }
        };

        return probe.connect([SERVICE], prefix ? { namePrefix: prefix } : null).then(function (rows) {
            var characteristic = weightCharacteristicOf(rows || []);
            if (!characteristic) {
                probe.disconnect();
                throw new Error('这台设备上没有 fff0 / fff1：它可能不是那种秤。');
            }
            return probe.subscribe(characteristic.object).then(function () {
                log('已连上秤：把东西放上去，读数稳定 1.5 秒后自动采用');
                return {
                    stop: function () {
                        probe.disconnect();
                    }
                };
            });
        });
    }

    /** 0.1 g 精度的秤：照它自己的分辨率写，不要自己再加位。 */
    function gramsText(grams) {
        return (Math.round(grams * 10) / 10).toFixed(1);
    }

    /**
     * 把页面上所有「称」按钮接起来。按钮可能长在会被整块换掉的列表里，所以监听挂在 document 上。
     *
     * 按钮上用哪个属性说明「称出来的数填到哪儿」：
     *   `data-weigh-target="<输入框的 id>"`  —— 输入框就在同一张表单里
     *   `data-weigh="<表单的 id>"`           —— 输入框在这张表单之外（靠 form="…" 绑过去，到货单行就是这样）
     *
     * @param {Object} options `hint` 状态行的 id、`text` 状态文字那个 span 的 id、
     *                         `all`「列出全部蓝牙设备」那个按钮的 id（可空）、
     *                         `done` 采用之后那句提示（写清点哪个按钮才真的存进去）
     * @return {Object} `{stop, say}`：`stop()` 断开正在进行的这一次，`say()` 写状态行
     */
    function weighButtons(options) {
        var opts = options || {};
        var done = opts.done || '确认后提交才写进单据';
        var hint = opts.hint ? document.getElementById(opts.hint) : null;
        var text = opts.text ? document.getElementById(opts.text) : null;
        var allButton = opts.all ? document.getElementById(opts.all) : null;
        var active = null;
        var abandoned = false;
        var activeButton = null;
        var pendingInput = null;
        var pendingButton = null;

        function say(line, style) {
            if (hint) {
                hint.className = style || 'hint';
            }
            if (text) {
                text.textContent = line;
            }
        }

        function offerAll(show) {
            if (allButton) {
                allButton.hidden = !show;
            }
        }

        function stop() {
            abandoned = true;
            if (active) {
                active.stop();
                active = null;
            }
            if (activeButton) {
                activeButton.disabled = false;
                activeButton = null;
            }
        }

        function inputOf(button) {
            var target = button.getAttribute('data-weigh-target');
            if (target) {
                return document.getElementById(target);
            }
            var formId = button.getAttribute('data-weigh');
            return formId ? document.querySelector('input[name="qty"][form="' + formId + '"]') : null;
        }

        /** 这一行是哪个料号：`data-part`（固定）或 `data-part-from`（读那个输入框，料号是手填的）。 */
        function partOf(button) {
            var fixed = button.getAttribute('data-part');
            if (fixed) {
                return fixed;
            }
            var from = button.getAttribute('data-part-from');
            if (!from) {
                return '';
            }
            var field = document.getElementById(from);
            return field ? String(field.value || '').trim() : '';
        }

        /**
         * 这个料该不该称：只有按「克」计量的料才称（个 / 盘 / 米 都数，不称）。
         *
         * 手填料号的地方（工单发料、手工登一笔）只能在点的时候问服务；查不到就不拦人（照老办法称）。
         * @return {Promise} 解析成 true 表示可以称
         */
        function weighsByWeight(code) {
            if (!code) {
                return Promise.resolve(true);
            }
            return fetch('/mfg/control/partUom?componentCode=' + encodeURIComponent(code),
                { credentials: 'same-origin' })
                .then(function (answer) {
                    return answer.ok ? answer.json() : null;
                })
                .then(function (body) {
                    return !body || body.weighs !== false;
                })
                .catch(function () {
                    return true;
                });
        }

        /** 开始称一次：prefix 为空 = 列出全部蓝牙设备（名字没命中时的退路）。 */
        function start(input, button, prefix) {
            abandoned = false;
            activeButton = button;
            pendingInput = input;
            pendingButton = button;
            if (button) {
                button.disabled = true;
            }
            say(prefix
                ? '正在查找 ' + prefix + ' 开头的蓝牙设备…（浏览器会弹出设备列表）'
                : '正在打开系统的蓝牙设备列表…（自己选那台秤）');
            weigh({
                namePrefix: prefix,
                onLog: function (line) { say(line); },
                onValue: function (grams, state) {
                    say(state.stable
                        ? '读数 ' + gramsText(grams) + ' g，稳定 ✓ 正在写入'
                        : '读数 ' + gramsText(grams) + ' g（正在变化，等它稳…）');
                },
                onStable: function (grams, state, reading) {
                    input.value = gramsText(grams);
                    /* 秤切到盎司时，秤上显示的不是这个数——写清换算，免得以为填错了 */
                    var shown = reading && reading.shownUnit === 'oz'
                        ? '（秤上显示 ' + reading.shownValue + ' oz）' : '';
                    say('已填入 ' + gramsText(grams) + ' g' + shown + '，' + done, 'ok');
                    offerAll(false);
                    stop();
                }
            }).then(function (session) {
                /* 已经采用或取消了就立刻断开，别把蓝牙链留着 */
                if (abandoned) {
                    session.stop();
                    return;
                }
                active = session;
            }).catch(function (error) {
                say((error && error.message) || String(error), 'error');
                /* 名字过滤没命中：requestDevice 要求用户手势，不能自己重试，给一个按钮让人另点一次 */
                offerAll(!!(error && error.notFound));
                stop();
            });
        }

        document.addEventListener('click', function (event) {
            var closest = event.target && event.target.closest;
            if (!closest) {
                return;
            }
            var all = closest.call(event.target, '[data-weigh-all]');
            if (all) {
                event.preventDefault();
                if (!pendingInput) {
                    return;
                }
                offerAll(false);
                start(pendingInput, pendingButton, null);
                return;
            }
            var button = closest.call(event.target, '[data-weigh], [data-weigh-target]');
            if (!button) {
                return;
            }
            event.preventDefault();
            if (activeButton) {
                stop();
                return;
            }
            var input = inputOf(button);
            if (!input) {
                say('这一格的输入框找不到了，刷新一次页面再试', 'error');
                return;
            }
            var code = partOf(button);
            if (!code) {
                start(input, button, NAME_PREFIX);
                return;
            }
            /* 先确认这个料是按克计量的：个 / 盘 / 米 的料不该称（Step 320） */
            say('正在确认 ' + code + ' 是不是按克计量…');
            weighsByWeight(code).then(function (ok) {
                if (!ok) {
                    say(code + ' 是按「个」计量的，不用称（要按克称，去它的「资料」页把计量方式改成按克）', 'error');
                    return;
                }
                start(input, button, NAME_PREFIX);
            });
        });

        return { stop: stop, say: say };
    }

    root.mfgScale = {
        weigh: weigh,
        weighButtons: weighButtons,
        gramsText: gramsText,
        namePrefix: NAME_PREFIX,
        supported: lib.supported,
        whyNotSupported: lib.whyNotSupported,
        service: SERVICE,
        characteristic: CHARACTERISTIC
    };
}(typeof window !== 'undefined' ? window : this));
