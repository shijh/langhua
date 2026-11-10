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

package org.langhua.ofbiz.mfg;

import java.io.IOException;
import java.util.HashMap;
import java.util.Map;

import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

import org.apache.ofbiz.base.util.Debug;
import org.apache.ofbiz.base.util.UtilHttp;
import org.apache.ofbiz.entity.GenericValue;
import org.apache.ofbiz.service.GenericServiceException;
import org.apache.ofbiz.service.LocalDispatcher;
import org.apache.ofbiz.service.ServiceUtil;

/**
 * Web events of the stock pages. They only translate between the page and the services, so the rules
 * stay in {@link MfgStockServices}.
 *
 * <p>The 「称」 button asks {@code partUom} right before it opens the Bluetooth picker: a part counted
 * in pieces has no business being weighed (Step 320), and the part number may have been typed into
 * the form a second ago, so the answer has to come from the server rather than from the page.
 */
public final class MfgStockEvents {

    private static final String MODULE = MfgStockEvents.class.getName();

    private MfgStockEvents() {
    }

    /**
     * Answers, and when {@code unitOfMeasure} is posted also writes, how one part is counted.
     *
     * <p>The answer is {@code {"ok":true,"componentCode":"…","unitOfMeasure":"克","weighs":true}};
     * a part without a master record answers {@code unitOfMeasure} {@code null} and {@code weighs}
     * {@code false}, which is the page's rule for "counted by hand".
     *
     * @param request the request, carrying {@code componentCode} and optionally {@code unitOfMeasure}
     * @param response the response, receives the JSON
     * @return {@code success}, {@code error} when the answer could not be written
     */
    public static String partUom(HttpServletRequest request, HttpServletResponse response) {
        Map<String, Object> parameters = UtilHttp.getParameterMap(request);
        LocalDispatcher dispatcher = (LocalDispatcher) request.getAttribute("dispatcher");
        GenericValue userLogin = (GenericValue) request.getSession().getAttribute("userLogin");
        String code = MfgSupport.toText(parameters.get("componentCode"));
        String unit = null;
        Boolean weighs = Boolean.FALSE;
        String message = null;
        if (dispatcher == null) {
            message = "服务不可用，请刷新页面后重试";
        } else if (code == null) {
            message = "没给料号";
        } else {
            Map<String, Object> context = new HashMap<>();
            context.put("userLogin", userLogin);
            context.put("componentCode", code);
            if (parameters.containsKey("unitOfMeasure")) {
                context.put("unitOfMeasure", MfgSupport.toText(parameters.get("unitOfMeasure")));
            }
            try {
                Map<String, Object> result = dispatcher.runSync("mfgPartUom", context, -1, true);
                if (ServiceUtil.isError(result)) {
                    message = ServiceUtil.getErrorMessage(result);
                } else {
                    unit = (String) result.get("unitOfMeasure");
                    weighs = (Boolean) result.get("weighs");
                }
            } catch (GenericServiceException e) {
                Debug.logError(e, "Could not look the unit of a part up", MODULE);
                message = "查不到这个料号的计量方式：" + e.getMessage();
            }
        }
        try {
            response.setContentType("application/json; charset=UTF-8");
            response.setHeader("Cache-Control", "no-store");
            response.getWriter().write("{\"ok\":" + (message == null)
                    + ",\"componentCode\":" + MfgBomEvents.jsonString(code)
                    + ",\"unitOfMeasure\":" + MfgBomEvents.jsonString(unit)
                    + ",\"weighs\":" + Boolean.TRUE.equals(weighs)
                    + ",\"message\":" + MfgBomEvents.jsonString(message) + "}");
            response.getWriter().flush();
        } catch (IOException e) {
            Debug.logError(e, "Could not write the answer of the part unit lookup", MODULE);
            return "error";
        }
        return "success";
    }

    /**
     * Saves the unit from the form on the part page and goes back to it, so the page needs no script.
     *
     * <p>The parts of the number are what the redirect carries: a {@code <redirect-parameter>} only
     * accepts a String request attribute, so the flag is written as {@code uomSaved}.
     *
     * @param request the request, form encoded ({@code componentCode}, {@code unitOfMeasure})
     * @param response the response
     * @return {@code success} with the redirect, {@code error} when it was refused
     */
    public static String partUomSave(HttpServletRequest request, HttpServletResponse response) {
        Map<String, Object> parameters = UtilHttp.getParameterMap(request);
        LocalDispatcher dispatcher = (LocalDispatcher) request.getAttribute("dispatcher");
        GenericValue userLogin = (GenericValue) request.getSession().getAttribute("userLogin");
        String code = MfgSupport.toText(parameters.get("componentCode"));
        String unit = MfgSupport.toText(parameters.get("unitOfMeasure"));
        if (dispatcher == null) {
            request.setAttribute("errorMessageList", java.util.Collections.singletonList("服务不可用，请刷新页面后重试"));
            return "error";
        }
        if (code == null) {
            request.setAttribute("errorMessageList", java.util.Collections.singletonList("没给料号"));
            return "error";
        }
        Map<String, Object> context = new HashMap<>();
        context.put("userLogin", userLogin);
        context.put("componentCode", code);
        context.put("unitOfMeasure", unit == null ? "" : unit);
        try {
            Map<String, Object> result = dispatcher.runSync("mfgPartUom", context, -1, true);
            if (ServiceUtil.isError(result)) {
                request.setAttribute("errorMessageList",
                        java.util.Collections.singletonList(ServiceUtil.getErrorMessage(result)));
                return "error";
            }
            request.setAttribute("componentCode", code);
            request.setAttribute("uomSaved", "Y");
            return "success";
        } catch (GenericServiceException e) {
            Debug.logError(e, "Could not save the unit of a part", MODULE);
            request.setAttribute("errorMessageList",
                    java.util.Collections.singletonList("保存计量方式失败：" + e.getMessage()));
            return "error";
        }
    }
}
