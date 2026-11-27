sap.ui.define([
	"sap/ui/core/mvc/Controller",
	"sap/ui/core/UIComponent",
	"sap/m/MessageBox"
], function (Controller, UIComponent, MessageBox) {
	"use strict";

	return Controller.extend("uim.sme.controller.BaseController", {
		getRouter() { return UIComponent.getRouterFor(this); },
		getSession() { return this.getOwnerComponent().session; },
		text(key, args) { return this.getOwnerComponent().getModel("i18n").getResourceBundle().getText(key, args); },

		/**
		 * OData call through the session (bearer token, CSRF, 401 handling).
		 * Resolves to the parsed JSON (or true for 204). On failure shows the error unless
		 * `quiet` and rejects with an Error carrying `status` and `target`.
		 */
		async api(method, path, body, quiet) {
			let res;
			try {
				res = await this.getSession().api(method, path, body);
			} catch (e) {
				if (!quiet) MessageBox.error(this.text("networkError"));
				throw e;
			}
			if (res.status === 401) throw Object.assign(new Error("unauthorized"), { status: 401 });
			if (!res.ok) {
				let msg = res.statusText, target = "";
				try {
					const e = (await res.json()).error;
					msg = e.message;
					target = e.target || "";
				} catch (e) { /* keep status text */ }
				if (!quiet) MessageBox.error(msg);
				throw Object.assign(new Error(msg), { status: res.status, target });
			}
			return res.status === 204 ? true : res.json();
		}
	});
});
