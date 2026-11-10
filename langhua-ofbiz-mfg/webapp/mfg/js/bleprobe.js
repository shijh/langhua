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
 * 蓝牙低功耗（BLE）探测：把一台设备的 GATT 树列出来，订阅所有能推送的特征值，把收到的原始字节
 * 按十六进制 / ASCII 打出来；认得出标准体重秤（0x181D / 0x2A9D）时顺便把读数算成 kg。
 *
 * 为什么先做探测、不写死某个型号：体重秤的协议各家不同——标准体重秤服务只有少数几家在用，
 * 国产称重模块多半是厂商自定义服务（常见 fff0 / ffe0 / Nordic 透传），帧格式没人能凭空猜出来。
 * 所以第一步是把「它有什么服务、推什么字节」看清楚，验通了再固化成正式功能（这和标签机
 * niimbot.js 的路子一样：先诊断，后成型）。
 *
 * 与 niimbot.js 一样：纯 ES5、无第三方依赖、不碰服务端。
 */
(function (root) {
    'use strict';

    /**
     * Chrome 只把 `optionalServices` 里列出来的服务交给页面（`acceptAllDevices: true` 时尤其如此），
     * 所以先给它一张宽一点的清单。清单之外的服务的特征值页面根本拿不到，页面上可以手动补。
     */
    var DEFAULT_SERVICES = [
        '00001800-0000-1000-8000-00805f9b34fb', // 通用访问
        '00001801-0000-1000-8000-00805f9b34fb', // 通用属性
        '00001809-0000-1000-8000-00805f9b34fb', // 体温计
        '0000180a-0000-1000-8000-00805f9b34fb', // 设备信息（型号、序列号在这儿）
        '0000180f-0000-1000-8000-00805f9b34fb', // 电池
        '0000181b-0000-1000-8000-00805f9b34fb', // 体成分
        '0000181c-0000-1000-8000-00805f9b34fb', // 用户数据
        '0000181d-0000-1000-8000-00805f9b34fb', // 体重秤（标准）
        '00001826-0000-1000-8000-00805f9b34fb', // 健身机
        '0000ff00-0000-1000-8000-00805f9b34fb', // 以下都是厂商自定义的常用号段
        '0000ff10-0000-1000-8000-00805f9b34fb',
        '0000ffa0-0000-1000-8000-00805f9b34fb',
        '0000ffb0-0000-1000-8000-00805f9b34fb',
        '0000ffd0-0000-1000-8000-00805f9b34fb',
        '0000ffe0-0000-1000-8000-00805f9b34fb',
        '0000ffe5-0000-1000-8000-00805f9b34fb',
        '0000fff0-0000-1000-8000-00805f9b34fb',
        '0000fff7-0000-1000-8000-00805f9b34fb',
        '0000fff8-0000-1000-8000-00805f9b34fb',
        '6e400001-b5a3-f393-e0a9-e50e24dcca9e'  // Nordic UART（很多透传模块用它）
    ];

    /** 认得出来的服务，页面上显示中文，省得对着 16 位数字猜。 */
    var KNOWN_SERVICES = {
        '00001800-0000-1000-8000-00805f9b34fb': '通用访问',
        '00001801-0000-1000-8000-00805f9b34fb': '通用属性',
        '00001805-0000-1000-8000-00805f9b34fb': '当前时间',
        '00001809-0000-1000-8000-00805f9b34fb': '体温计',
        '0000180a-0000-1000-8000-00805f9b34fb': '设备信息',
        '0000180f-0000-1000-8000-00805f9b34fb': '电池',
        '0000181b-0000-1000-8000-00805f9b34fb': '体成分',
        '0000181c-0000-1000-8000-00805f9b34fb': '用户数据',
        '0000181d-0000-1000-8000-00805f9b34fb': '体重秤（标准）',
        '0000181e-0000-1000-8000-00805f9b34fb': '绑定管理',
        '00001826-0000-1000-8000-00805f9b34fb': '健身机',
        '6e400001-b5a3-f393-e0a9-e50e24dcca9e': 'Nordic 透传'
    };

    var WEIGHT_SCALE_SERVICE = '0000181d-0000-1000-8000-00805f9b34fb';
    var WEIGHT_MEASUREMENT = '00002a9d-0000-1000-8000-00805f9b34fb';
    var BODY_COMPOSITION_MEASUREMENT = '00002a9e-0000-1000-8000-00805f9b34fb';

    /** 每个特征值最多留这么多字节（文本帧会分几包到，认数字要在拼起来的缓冲里找）。 */
    var MAX_BUFFER = 64;

    /** 字节解读表最多列这么多行（一包 20 个字节就 19 行，再多也没人看）。 */
    var MAX_WINDOWS = 24;

    /** 这台桌面秤的重量帧：10 字节，帧头 0xc7（见 {@link parseScaleFrame}）。 */
    var SCALE_FRAME_LENGTH = 10;
    var SCALE_HEADER = 0xc7;

    /*
     * 第 9 个字节（b8）是**秤当前用的单位**，它决定 b5..b7 那个整数是什么意思：
     *   0x14 → 秤在克，整数按 0.1 g（14.5 g = 145、1791.1 g = 17911）
     *   0x28 → 秤切到了盎司，整数按 0.01 oz（18.20 oz = 1820）
     * 也就是说这个整数永远是「秤上显示的数字去掉小数点」。
     */
    var SCALE_UNIT_GRAMS = 0x14;
    var SCALE_UNIT_OUNCES = 0x28;

    var PROPERTY_ORDER = ['read', 'write', 'writeWithoutResponse', 'notify', 'indicate',
        'broadcast', 'authenticatedSignedWrites', 'reliableWrite', 'writableAuxiliaries'];

    function sleep(ms) {
        return new Promise(function (resolve) {
            setTimeout(resolve, ms);
        });
    }

    function messageOf(error) {
        return String((error && error.message) || error || '');
    }

    /** 把 DataView / Uint8Array / ArrayBuffer / 普通数组一律变成 0..255 的数组。 */
    function bytesOf(value) {
        if (!value) {
            return [];
        }
        if (typeof Uint8Array !== 'undefined' && value instanceof Uint8Array) {
            return Array.prototype.slice.call(value);
        }
        if (typeof ArrayBuffer !== 'undefined' && value instanceof ArrayBuffer) {
            return Array.prototype.slice.call(new Uint8Array(value));
        }
        if (typeof value.getUint8 === 'function' && typeof value.byteLength === 'number') {
            var out = [];
            for (var i = 0; i < value.byteLength; i++) {
                out.push(value.getUint8(i));
            }
            return out;
        }
        var list = [];
        for (var j = 0; j < value.length; j++) {
            list.push(value[j] & 0xFF);
        }
        return list;
    }

    function hexOf(bytes) {
        var text = '';
        for (var i = 0; i < bytes.length; i++) {
            var one = bytes[i] & 0xFF;
            text += (one < 16 ? '0' : '') + one.toString(16);
        }
        return text;
    }

    /** 可打印的字符照原样，其余画成 `.`——文本帧一眼就认出来了。 */
    function asciiOf(bytes) {
        var text = '';
        for (var i = 0; i < bytes.length; i++) {
            var one = bytes[i] & 0xFF;
            text += (one >= 32 && one <= 126) ? String.fromCharCode(one) : '.';
        }
        return text;
    }

    /**
     * 把一包字节当文本读：全是 ASCII 就照原样，出现高位字节时试着按 UTF-8 解（秤推中文单位时
     * 才有用），解不开再退回 {@link asciiOf} 的 `.` 写法。
     */
    function textOf(bytes) {
        var hasHigh = false;
        for (var i = 0; i < bytes.length; i++) {
            if ((bytes[i] & 0xFF) > 127) {
                hasHigh = true;
                break;
            }
        }
        if (!hasHigh) {
            return asciiOf(bytes);
        }
        if (typeof TextDecoder !== 'undefined') {
            try {
                return new TextDecoder('utf-8', { fatal: true }).decode(new Uint8Array(bytes));
            } catch (notUtf8) {
                return asciiOf(bytes);
            }
        }
        return asciiOf(bytes);
    }

    /** Bluetooth 的 16 位短 UUID 都长成 0000xxxx-0000-1000-8000-00805f9b34fb，显示时只留 xxxx。 */
    function shortUuid(uuid) {
        var text = String(uuid || '').toLowerCase();
        var match = /^0000([0-9a-f]{4})-0000-1000-8000-00805f9b34fb$/.exec(text);
        return match ? match[1] : text;
    }

    function serviceNameOf(uuid) {
        return KNOWN_SERVICES[String(uuid || '').toLowerCase()] || '';
    }

    function isScaleService(uuid) {
        return String(uuid || '').toLowerCase() === WEIGHT_SCALE_SERVICE;
    }

    function propertyText(properties) {
        var text = [];
        var props = properties || {};
        for (var i = 0; i < PROPERTY_ORDER.length; i++) {
            if (props[PROPERTY_ORDER[i]]) {
                text.push(PROPERTY_ORDER[i]);
            }
        }
        return text.join(' ');
    }

    function round3(value) {
        return Math.round(value * 1000) / 1000;
    }

    /** 1 盎司 = 28.349523125 克（国际常衡盎司，厨秤用的就是它）。 */
    var OUNCE_GRAMS = 28.349523125;

    function gramsToOunces(grams) {
        return grams / OUNCE_GRAMS;
    }

    function ouncesToGrams(ounces) {
        return ounces * OUNCE_GRAMS;
    }

    /**
     * 标准体重秤的测量帧（0x2A9D）。
     *
     * 字节：flags(1) + 重量(2，小端) [+ 时间戳(7)] [+ 用户号(1)] [+ BMI(2) + 身高(2)]。
     * flags 的 bit0 是单位：0 = 公制（分辨率 0.005 kg），1 = 英制（0.01 lb）。
     *
     * @param {Array} bytes 收到的字节
     * @return {Object} `{value, unit, source, detail}`，帧太短时返回 null
     */
    function parseWeightScale(bytes) {
        if (!bytes || bytes.length < 3) {
            return null;
        }
        var flags = bytes[0] & 0xFF;
        var raw = (bytes[1] & 0xFF) | ((bytes[2] & 0xFF) << 8);
        var imperial = (flags & 0x01) === 1;
        var value = imperial ? raw * 0.01 : raw * 0.005;
        var detail = 'flags=0x' + flags.toString(16) + '，原始值=' + raw;
        if (flags & 0x02) {
            detail += '，带时间戳';
        }
        if (flags & 0x04) {
            detail += '，带用户号';
        }
        if (flags & 0x08) {
            detail += '，带身高与 BMI';
        }
        return {
            value: round3(value),
            unit: imperial ? 'lb' : 'kg',
            source: '标准体重秤（0x181D / 0x2A9D）',
            detail: detail
        };
    }

    /**
     * 从字节流里认读数：很多秤（尤其透传模块）推的是文本帧，例如
     * `ST,GS,+  1.234kg`、`US,GS,+00.500 kg`、`1.234KG`。这里只做“数字 + 单位”的扫描，
     * 认不出就返回 null——猜不出来时宁可让人看原始字节。
     *
     * @param {Array} bytes 拼起来的字节缓冲
     * @return {Object} `{value, unit, source, detail}` 或 null
     */
    function guessReading(bytes) {
        var text = textOf(bytes);
        var match = /(-?\d+(?:[.,]\d+)?)\s*(kg|公斤|千克|lbs|lb|g|克|斤)/i.exec(text);
        if (!match) {
            return null;
        }
        var value = parseFloat(String(match[1]).replace(',', '.'));
        var unit = String(match[2]).toLowerCase();
        if (unit === 'g' || unit === '克') {
            value = value / 1000;
            unit = 'kg';
        } else if (unit === '斤') {
            value = value / 2;
            unit = 'kg';
        } else if (unit === '公斤' || unit === '千克') {
            unit = 'kg';
        } else if (unit === 'lbs') {
            unit = 'lb';
        }
        if (!isFinite(value)) {
            return null;
        }
        return {
            value: round3(value),
            unit: unit,
            source: '从文本里认出的读数',
            detail: '文本：' + text.replace(/\s+/g, ' ').trim()
        };
    }

    /**
     * 这台桌面秤（小白秤 / 烘焙营养秤，5 kg / 0.1 g）的 10 字节重量帧，**实测**出来的格式：
     *
     * ```
     *  b0      0xc7            帧头
     *  b1..b3  07 02 11        固定（含义未定）
     *  b4      01 / 81         状态：最高位 = 负号（去皮之后是 81）
     *  b5..b7  00 45 f7        重量，**3 字节大端**，含义看 b8（见下）
     *  b8      0x14 / 0x28     单位：0x14 = 按 0.1 g，0x28 = 按 0.01 oz（秤切到盎司）
     *  b9                      b0..b8 的异或校验
     * ```
     *
     * 实测：14.5 g / −14.5 g / 1791.1 g / −1274.1 g（b8 = `14`）与 −18.20 oz（b8 = `28`），
     * 重量与校验逐条对得上。**那个整数永远是“秤上显示的数字去掉小数点”**：
     * 克这一档是 0.1 g，盎司这一档是 0.01 oz——两档不能混着用（1820 按 0.1 g 读是 182.0 g，
     * 按 0.01 oz 读是 18.20 oz = 516.0 g，相差近三倍）。
     *
     * 空秤时还有另一种 `a7 …` 的 9 字节帧（不是重量帧），这里不认，交回给文本帧的兜底。
     *
     * 返回的 `value` 一律是**克**（页面与称重按钮都按克记账），`shownValue` / `shownUnit`
     * 是秤自己显示的那个数字，`detail` 里两种都写出来。
     *
     * @param {Array} bytes 这一包的字节
     * @return {Object} `{value, unit, shownValue, shownUnit, source, detail, checksumOk}`，不是这种帧时返回 null
     */
    function parseScaleFrame(bytes) {
        if (!bytes || bytes.length !== SCALE_FRAME_LENGTH || (bytes[0] & 0xFF) !== SCALE_HEADER) {
            return null;
        }
        var raw = ((bytes[5] & 0xFF) << 16) | ((bytes[6] & 0xFF) << 8) | (bytes[7] & 0xFF);
        var negative = (bytes[4] & 0x80) !== 0;
        var marker = bytes[8] & 0xFF;
        var sum = 0;
        for (var i = 0; i < SCALE_FRAME_LENGTH - 1; i++) {
            sum ^= bytes[i] & 0xFF;
        }
        var checksumOk = sum === (bytes[SCALE_FRAME_LENGTH - 1] & 0xFF);

        var ounces = marker === SCALE_UNIT_OUNCES;
        var shown = ounces ? raw / 100 : raw / 10;
        var grams = ounces ? shown * OUNCE_GRAMS : shown;
        var sign = negative ? -1 : 1;
        var detail = ounces
            ? '3 字节大端 ÷ 100 = ' + round3(shown).toFixed(2) + ' oz（原值 ' + raw + '）= '
                + round3(grams).toFixed(1) + ' g'
            : '3 字节大端 × 0.1 g（原值 ' + raw + '）';
        if (marker !== SCALE_UNIT_GRAMS && marker !== SCALE_UNIT_OUNCES) {
            detail += '，**单位字节 ' + hexOf([marker]) + ' 没见过**（按克算，可能不对）';
        }
        detail += negative ? '，负号在第 4 字节的最高位' : '';
        detail += checksumOk ? '，校验对' : '，**校验不对**（可能是坏帧）';

        return {
            value: sign * round3(grams),
            unit: 'g',
            shownValue: sign * round3(shown),
            shownUnit: ounces ? 'oz' : 'g',
            source: ounces ? '桌面秤（0xc7 帧 · 盎司）' : '桌面秤（0xc7 帧）',
            detail: detail,
            checksumOk: checksumOk
        };
    }

    /**
     * 一帧数据怎么读：先认这台桌面秤的 0xc7 重量帧，再看标准体重秤，最后才看文本帧。
     *
     * @param {String} uuid 特征值 UUID
     * @param {Array} packet 这一包字节
     * @param {Array} buffer 这个特征值上拼起来的缓冲（文本帧会分几包到）
     * @return {Object} 读数或 null
     */
    function parseReading(uuid, packet, buffer) {
        var id = String(uuid || '').toLowerCase();
        if (id === WEIGHT_MEASUREMENT) {
            var measured = parseWeightScale(packet);
            if (measured) {
                return measured;
            }
        }
        if (id === BODY_COMPOSITION_MEASUREMENT) {
            return null;
        }
        var known = parseScaleFrame(packet);
        if (known) {
            return known;
        }
        return guessReading(buffer || packet);
    }

    /**
     * 对照：把一行窗口的几种读法与「秤上显示的值」比一遍，返回第一种对得上的读法。
     *
     * 两种端序、两种单位都要试——这台桌面秤实测是**大端**（`00 91` 大端 = 145 = 14.5 g），
     * 只试小端会一行都对不上。
     *
     * **负值按绝对值比**：去皮之后的 −14.5 g 里，重量那两个字节仍是 145（绝对值），
     * 负号在状态字节的高位（实测第 4 字节 `01` → `81`），不在这两个字节里。
     *
     * @param {Object} row {@link byteWindows} 的一行
     * @param {Number} value 秤上显示的数字（可以是负数）
     * @param {String} unit `g` 或 `oz`
     * @return {Object} `{order, scale, value}`，对不上时返回 null
     */
    function matchWindow(row, value, unit) {
        var target = Math.abs(Number(value));
        if (!row || !(target > 0) || !isFinite(target)) {
            return null;
        }
        var list;
        if (unit === 'oz') {
            list = [
                { order: '小端', scale: '按 0.01 oz', value: row.littleHundredthOz, tol: 0.02 },
                { order: '大端', scale: '按 0.01 oz', value: row.bigHundredthOz, tol: 0.02 },
                { order: '小端', scale: '按克推送（换算）', value: gramsToOunces(row.littleTenthGrams), tol: 0.02 },
                { order: '大端', scale: '按克推送（换算）', value: gramsToOunces(row.bigTenthGrams), tol: 0.02 }
            ];
        } else {
            list = [
                { order: '小端', scale: '按 0.1 g', value: row.littleTenthGrams, tol: 0.05 },
                { order: '大端', scale: '按 0.1 g', value: row.bigTenthGrams, tol: 0.05 },
                { order: '小端', scale: '按 1 g', value: row.little, tol: 0.05 },
                { order: '大端', scale: '按 1 g', value: row.big, tol: 0.05 }
            ];
        }
        for (var i = 0; i < list.length; i++) {
            if (Math.abs(list[i].value - target) <= list[i].tol) {
                return { order: list[i].order, scale: list[i].scale, value: list[i].value };
            }
        }
        return null;
    }

    /** 页面上那个「发一条命令」框：`01`、`01 1b 07`、`0x01,0x1b` 都认（一个字节写两位）。 */
    function parseHexInput(text) {
        var raw = String(text || '').replace(/0x/gi, ' ').replace(/[,;|]+/g, ' ').trim();
        if (!raw) {
            throw new Error('没有要发的字节');
        }
        var parts = raw.split(/\s+/);
        var bytes = [];
        for (var i = 0; i < parts.length; i++) {
            if (!/^[0-9a-fA-F]{1,2}$/.test(parts[i])) {
                throw new Error('「' + parts[i] + '」不是十六进制字节（一个字节写两位）');
            }
            bytes.push(parseInt(parts[i], 16));
        }
        return bytes;
    }

    function twoHex(value) {
        var one = value & 0xFF;
        return (one < 16 ? '0' : '') + one.toString(16);
    }

    /**
     * 把一包字节按**两字节窗口**解读一遍。
     *
     * 为什么：厂商自定义的秤几乎都把重量放在相邻两个字节里，但小端 / 大端、0.1 g / 1 g / 0.01 oz
     * 各种写法都有。与其猜，不如把每个窗口的几种算法都算出来——**放上一个已知重量的东西，
     * 哪一行的数与秤上显示的对得上，那两个字节就是重量**，单位看它落在哪一列。
     *
     * 5 kg / 0.1 g 的桌面秤：0.1 g 为一个单位时最大 50000，正好是两个字节（0..65535）装得下，
     * 所以最有可能的是「按 0.1 g」那一列；秤切到盎司时（176.37 oz）按 0.01 oz 是 17637，同样装得下。
     *
     * @param {Array} bytes 这一包的字节
     * @param {Array} previous 上一包（用来标出哪两个字节变了），可空
     * @return {Array} 每行 `{offset, raw, little, littleTenthGrams, littleHundredthOz, big,
     *                 bigTenthGrams, bigHundredthOz, changed}`
     */
    function byteWindows(bytes, previous) {
        var rows = [];
        if (!bytes || bytes.length < 2) {
            return rows;
        }
        var sameLength = !!previous && previous.length === bytes.length;
        var limit = Math.min(bytes.length - 1, MAX_WINDOWS);
        for (var i = 0; i < limit; i++) {
            var low = bytes[i] & 0xFF;
            var high = bytes[i + 1] & 0xFF;
            var little = low | (high << 8);
            var big = (low << 8) | high;
            rows.push({
                offset: i + '-' + (i + 1),
                raw: twoHex(low) + ' ' + twoHex(high),
                little: little,
                /* 0.1 g 是一个单位时除以 10 得克；1 g 是一个单位时原值就是克（小端那一列） */
                littleTenthGrams: little / 10,
                /* 0.01 oz 是一个单位时除以 100 得盎司 */
                littleHundredthOz: little / 100,
                big: big,
                bigTenthGrams: big / 10,
                bigHundredthOz: big / 100,
                changed: sameLength && ((previous[i] & 0xFF) !== low || (previous[i + 1] & 0xFF) !== high)
            });
        }
        return rows;
    }

    /**
     * 稳定判定：最近 `windowMs` 里的读数都落在 `tolerance` 以内，才算「稳定」。
     *
     * 为什么要有它：秤每秒推一包，东西刚放上去时会跳几下（±几克）。称重入库不能把跳动的数写进单据，
     * 所以要求**连续 1.5 秒不跳**（且这个窗口真的被覆盖到）才采用。
     *
     * @param {Number} windowMs 观察窗口，默认 1500 ms
     * @param {Number} tolerance 允许的波动（克），默认 0.2 g
     */
    function StableWatcher(windowMs, tolerance) {
        this.windowMs = windowMs > 0 ? windowMs : 1500;
        this.tolerance = (tolerance === undefined || tolerance === null) ? 0.2 : tolerance;
        this.readings = [];
    }

    /** 清空（换一件东西、重连时用）。 */
    StableWatcher.prototype.reset = function () {
        this.readings = [];
    };

    /**
     * 喂一个读数。
     *
     * @param {Number} grams 这一包的重量（克）
     * @param {Number} now 时间戳，测起来方便，不传就用当前时间
     * @return {Object} `{value, spread, count, stable}`
     */
    StableWatcher.prototype.feed = function (grams, now) {
        var at = (typeof now === 'number') ? now : Date.now();
        var value = Number(grams);
        if (!isFinite(value)) {
            return { value: 0, spread: 0, count: this.readings.length, stable: false };
        }
        this.readings.push({ at: at, grams: value });
        var cutoff = at - this.windowMs;
        while (this.readings.length > 1 && this.readings[0].at < cutoff) {
            this.readings.shift();
        }
        var min = Infinity;
        var max = -Infinity;
        for (var i = 0; i < this.readings.length; i++) {
            min = Math.min(min, this.readings[i].grams);
            max = Math.max(max, this.readings[i].grams);
        }
        var first = this.readings[0].at;
        var last = this.readings[this.readings.length - 1].at;
        /* 窗口真的被覆盖到（不然一秒都不到的两个读数也会被当成“稳了”） */
        var covered = (last - first) >= this.windowMs * 0.8;
        var spread = (max - min);
        return {
            value: value,
            spread: spread,
            count: this.readings.length,
            stable: this.readings.length >= 2 && covered && spread <= this.tolerance
        };
    };

    /** 这台浏览器能不能用蓝牙：要有 Web Bluetooth，且页面是安全上下文（https 或 localhost）。 */
    function supported() {
        return typeof root.navigator !== 'undefined'
            && !!root.navigator.bluetooth
            && root.isSecureContext !== false;
    }

    /** 不能用的原因，直接给页面显示（中文）。 */
    function whyNotSupported() {
        if (typeof root.navigator === 'undefined' || !root.navigator.bluetooth) {
            return '这个浏览器没有蓝牙接口：请用电脑上的 Chrome 或 Edge 打开本页'
                + '（手机自带浏览器、微信内置浏览器、Firefox、Safari 都不支持 Web Bluetooth）。';
        }
        if (root.isSecureContext === false) {
            return '这个地址不是安全上下文，浏览器不给用蓝牙。请改用 http://localhost:端口 打开'
                + '（自签证书的 https 被浏览器当成不安全），例如 http://localhost:8095/mfg/control/scaleProbe';
        }
        return '';
    }

    /**
     * 一台设备。
     *
     * @param {function} log 进度回调，收一行中文
     */
    function Probe(log) {
        this.log = log || function () {};
        this.device = null;
        this.services = [];
        this.buffers = {};
        this.onTree = null;
        this.onReading = null;
    }

    Probe.prototype.supported = supported;
    Probe.prototype.whyNotSupported = whyNotSupported;

    /**
     * 弹系统设备列表、连 GATT、把服务和特征值列出来。
     *
     * @param {Array} serviceUuids 允许访问的服务（不传就用 {@link DEFAULT_SERVICES}）
     * @param {Object} options `{namePrefix}`：只列出名字以它开头的设备（不传就列出全部）
     * @return {Promise} 解析成服务清单
     */
    Probe.prototype.connect = function (serviceUuids, options) {
        var self = this;
        var opts = options || {};
        if (!supported()) {
            return Promise.reject(new Error(whyNotSupported()));
        }
        var optional = (serviceUuids && serviceUuids.length) ? serviceUuids : DEFAULT_SERVICES;
        /* acceptAllDevices 与 filters 不能同时给：改名过滤时只给 filters（名字比较区分大小写） */
        var request = { optionalServices: optional };
        if (opts.namePrefix) {
            request.filters = [{ namePrefix: opts.namePrefix }];
            self.log('正在查找名字以 ' + opts.namePrefix + ' 开头的蓝牙设备…');
        } else {
            request.acceptAllDevices = true;
            self.log('正在打开系统的蓝牙设备列表…（秤要先上电，让它开始广播）');
        }
        return root.navigator.bluetooth.requestDevice(request).then(function (device) {
            self.device = device;
            self.log('已选择：' + (device.name || '(没有名字)'));
            device.addEventListener('gattserverdisconnected', function () {
                self.device = null;
                self.log('连接断了（秤休眠、超出范围，或被手机 App 抢走）。要接着试就再点一次「搜索」');
            });
            return device.gatt.connect();
        }).then(function (server) {
            self.log('已连上 GATT，开始列服务…');
            return server.getPrimaryServices();
        }).then(function (services) {
            var rows = [];
            var chain = Promise.resolve();
            services.forEach(function (service) {
                chain = chain.then(function () {
                    var row = { uuid: service.uuid, name: serviceNameOf(service.uuid), characteristics: [] };
                    rows.push(row);
                    return service.getCharacteristics().then(function (characteristics) {
                        characteristics.forEach(function (one) {
                            row.characteristics.push({
                                uuid: one.uuid,
                                properties: one.properties || {},
                                object: one
                            });
                        });
                    }).catch(function (error) {
                        self.log('服务 ' + shortUuid(service.uuid) + ' 的特征值读不出来：' + messageOf(error));
                    });
                });
            });
            return chain.then(function () {
                self.services = rows;
                self.log('一共 ' + rows.length + ' 个服务：');
                rows.forEach(function (row) {
                    self.log('  ' + shortUuid(row.uuid) + (row.name ? '  ' + row.name : ''));
                    row.characteristics.forEach(function (one) {
                        self.log('      ' + shortUuid(one.uuid) + '  [' + propertyText(one.properties) + ']');
                    });
                });
                if (self.onTree) {
                    self.onTree(rows);
                }
                return rows;
            });
        }).catch(function (error) {
            var wrapped = new Error(explain(error));
            /* 页面可以根据它决定“要不要改成列出全部设备”（名字过滤没命中时） */
            wrapped.notFound = /NotFoundError|No compatible devices/i.test(
                String((error && error.name) || '') + ' ' + messageOf(error));
            throw wrapped;
        });
    };

    /** 订阅一个特征值的通知（notify / indicate），每收到一包就回调一次。 */
    Probe.prototype.subscribe = function (characteristic) {
        var self = this;
        var one = characteristic;
        if (!one || typeof one.startNotifications !== 'function') {
            return Promise.reject(new Error('这个特征值不能订阅'));
        }
        one.addEventListener('characteristicvaluechanged', function (event) {
            self.receive(one.uuid, bytesOf(event.target.value));
        });
        return one.startNotifications().then(function () {
            self.log('已订阅 ' + shortUuid(one.uuid) + '，踩一下秤（或等它自己推）');
        });
    };

    /** 收一包数据：打日志、拼缓冲、试着认出读数。 */
    Probe.prototype.receive = function (uuid, bytes) {
        var key = String(uuid || '').toLowerCase();
        var buffer = (this.buffers[key] || []).concat(bytes);
        if (buffer.length > MAX_BUFFER) {
            buffer = buffer.slice(buffer.length - MAX_BUFFER);
        }
        this.buffers[key] = buffer;
        this.log('← ' + shortUuid(uuid) + '  ' + hexOf(bytes) + '  |' + asciiOf(bytes) + '|'
            + '  （' + bytes.length + ' 字节）');
        if (this.onPacket) {
            this.onPacket(uuid, bytes);
        }
        var reading = parseReading(uuid, bytes, buffer);
        if (reading && this.onReading) {
            this.onReading(reading);
        }
        return reading;
    };

    /** 读一次（有些设备的重量只能读、不推送）。 */
    Probe.prototype.read = function (characteristic) {
        var self = this;
        var one = characteristic;
        if (!one || typeof one.readValue !== 'function') {
            return Promise.reject(new Error('这个特征值不能读'));
        }
        return one.readValue().then(function (value) {
            var bytes = bytesOf(value);
            self.log('读 ' + shortUuid(one.uuid) + ' → ' + hexOf(bytes) + '  |' + asciiOf(bytes) + '|');
            var buffer = self.buffers[String(one.uuid).toLowerCase()] || bytes;
            var reading = parseReading(one.uuid, bytes, buffer);
            if (reading && self.onReading) {
                self.onReading(reading);
            }
            return bytes;
        }).catch(function (error) {
            self.log('读 ' + shortUuid(one.uuid) + ' 失败：' + messageOf(error));
            throw error;
        });
    };

    /** 往一个特征值写一串字节（有的秤要先收一条“开机 / 换单位”才会推数据）。 */
    Probe.prototype.send = function (characteristic, bytes) {
        var self = this;
        var one = characteristic;
        var properties = (one && one.properties) || {};
        var done = null;
        if (!one) {
            return Promise.reject(new Error('先选一个特征值'));
        }
        if (properties.write && typeof one.writeValueWithResponse === 'function') {
            done = one.writeValueWithResponse(new Uint8Array(bytes));
        } else if (properties.write && typeof one.writeValue === 'function') {
            done = one.writeValue(new Uint8Array(bytes));
        } else if (properties.writeWithoutResponse && typeof one.writeValueWithoutResponse === 'function') {
            done = one.writeValueWithoutResponse(new Uint8Array(bytes));
        }
        if (!done) {
            return Promise.reject(new Error('这个特征值不能写（' + shortUuid(one.uuid) + '）'));
        }
        return Promise.resolve(done).then(function () {
            self.log('→ ' + shortUuid(one.uuid) + '  ' + hexOf(bytes) + '  |' + asciiOf(bytes) + '|');
        });
    };

    /** 主动断开（秤一般自己会断，但连着不放会让下一次选不上它）。 */
    Probe.prototype.disconnect = function () {
        if (this.device && this.device.gatt) {
            try {
                this.device.gatt.disconnect();
            } catch (ignore) {
                // 本来就断了
            }
        }
        this.device = null;
        this.services = [];
        this.buffers = {};
    };

    /** Chrome 的原话对着工位上的人说不通，翻成人话。 */
    function explain(error) {
        var text = messageOf(error);
        if (/NotFoundError|No compatible devices|no devices/i.test(String((error && error.name) || '') + ' ' + text)) {
            return '浏览器没找到符合条件的蓝牙设备：它可能没在广播（先上电）、名字不一样，或者正被手机 App 连着。';
        }
        if (/User cancelled|chooser/i.test(text)) {
            return '这次没有选设备（弹框被取消或关掉了）。再点一次「搜索蓝牙设备」。';
        }
        if (/No Services|SecurityError/i.test(text)) {
            return '这台设备上没被允许访问任何服务：把它的服务 UUID 加进页面上的清单，再连一次。'
                + '（浏览器原话：' + text + '）';
        }
        if (/GATT Server is disconnected|NetworkError|not found/i.test(text)) {
            return '蓝牙通道没接上：秤可能正被手机 App 或另一个标签页连着，或者刚上电还没准备好。'
                + '把那边断开、等两秒再点一次。（浏览器原话：' + text + '）';
        }
        return '连不上：' + text;
    }

    root.mfgBleProbe = {
        Probe: Probe,
        StableWatcher: StableWatcher,
        defaultServices: DEFAULT_SERVICES,
        supported: supported,
        whyNotSupported: whyNotSupported,
        hexOf: hexOf,
        asciiOf: asciiOf,
        textOf: textOf,
        shortUuid: shortUuid,
        serviceNameOf: serviceNameOf,
        isScaleService: isScaleService,
        propertyText: propertyText,
        bytesOf: bytesOf,
        parseWeightScale: parseWeightScale,
        parseScaleFrame: parseScaleFrame,
        guessReading: guessReading,
        parseReading: parseReading,
        parseHexInput: parseHexInput,
        byteWindows: byteWindows,
        matchWindow: matchWindow,
        ounceGrams: OUNCE_GRAMS,
        gramsToOunces: gramsToOunces,
        ouncesToGrams: ouncesToGrams,
        sleep: sleep
    };
}(typeof window !== 'undefined' ? window : this));
