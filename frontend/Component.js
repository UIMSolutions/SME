sap.ui.define([
	"sap/ui/core/UIComponent",
	"sap/ui/model/json/JSONModel",
	"uim/sme/model/models",
	"uim/sme/model/session"
], function (UIComponent, JSONModel, models, Session) {
	"use strict";

	return UIComponent.extend("uim.sme.Component", {
		metadata: { manifest: "json", interfaces: ["sap.ui.core.IAsyncContentCreation"] },

		init() {
			// The session must exist before UIComponent#init creates the root view.
			const appView = new JSONModel({ busy: true, title: "", showBack: false });
			this.setModel(appView, "appView");
			const serviceUrl = this.getManifestEntry("/sap.app/dataSources/mainService/uri");
			this.session = new Session({
				apiUrl: serviceUrl,
				onExpired: (reason) => this.getRouter().navTo("login", { "?query": { reason } }, true)
			});
			this.ready = this.session.restore().catch(() => false).finally(() => appView.setProperty("/busy", false));

			UIComponent.prototype.init.apply(this, arguments);

			this.setModel(models.createDeviceModel(), "device");
			this.setModel(this.session.getModel(), "session");
			// route only once we know whether someone is signed in (no flash of the home page)
			this.ready.then((signedIn) => {
				const router = this.getRouter();
				if (!signedIn && !/login/.test(window.location.hash)) router.navTo("login", {}, true);
				router.initialize();
			});
		},

		destroy() {
			if (this.session) this.session.destroy();
			UIComponent.prototype.destroy.apply(this, arguments);
		}
	});
});
