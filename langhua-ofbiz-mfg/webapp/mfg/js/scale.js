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
     * @param {Object} options 见文件头
     * @return {Promise} 解析成 `{stop}`；连不上或设备不对时 reject
     */
    function weigh(options) {
        var opts = options || {};
        var log = opts.onLog || function () {};
        if (!lib.supported()) {
            return Promise.reject(new Error(lib.whyNotSupported()));
        }
        var probe = new lib.Probe(log);
        var watcher = new lib.StableWatcher(
            opts.windowMs > 0 ? opts.windowMs : DEFAULT_WINDOW_MS,
            opts.tolerance === undefined ? DEFAULT_TOLERANCE : opts.tolerance);
        var settled = false;

        probe.onReading = function (reading) {
            /* 只认这台秤的重量帧（0xc7 帧由驱动解出来，单位是克） */
            if (!reading || reading.unit !== 'g' || String(reading.source).indexOf('0xc7') < 0) {
                return;
            }
            var grams = Math.abs(reading.value);
            var state = watcher.feed(grams);
            if (opts.onValue) {
                opts.onValue(grams, state);
            }
            if (!settled && state.stable) {
                settled = true;
                if (opts.onStable) {
                    opts.onStable(grams, state);
                }
            }
        };

        return probe.connect([SERVICE]).then(function (rows) {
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

    root.mfgScale = {
        weigh: weigh,
        supported: lib.supported,
        whyNotSupported: lib.whyNotSupported,
        service: SERVICE,
        characteristic: CHARACTERISTIC
    };
}(typeof window !== 'undefined' ? window : this));
