sap.ui.define([
	"uim/sme/controller/BaseController",
	"uim/sme/model/formatter",
	"sap/m/ActionSheet",
	"sap/m/Button",
	"sap/m/Dialog",
	"sap/m/Input",
	"sap/m/Label",
	"sap/m/MessageToast",
	"sap/m/Text",
	"sap/m/VBox"
], function (BaseController, formatter, ActionSheet, Button, Dialog, Input, Label, MessageToast, Text, VBox) {
	"use strict";

	return BaseController.extend("uim.sme.controller.App", {
		formatter,

		onInit() {
			this.getRouter().attachRouteMatched((e) => {
				const name = e.getParameter("name");
				const appView = this.getOwnerComponent().getModel("appView");
				appView.setProperty("/showBack", name !== "home" && name !== "login");
				if (name === "home" || name === "login") appView.setProperty("/title", "");
			});
		},

		onHome() {
			this.getRouter().navTo("home");
		},

		onSearch() {
			this.getRouter().navTo("search");
		},

		onHelp() {
			// context help: open the topic of the entity set currently shown
			const hash = window.location.hash;
			const m = /manage\/(\w+)/.exec(hash) || /^#\/?(dashboard|analysis|transfer|search)/.exec(hash);
			this.getRouter().navTo("help", { "?query": m ? { topic: m[1] } : {} });
		},

		onAvatar(e) {
			const avatar = e.getParameter("avatar");
			const session = this.getSession().getModel();
			if (!this._userMenu) {
				this._userMenu = new ActionSheet({
					placement: "Bottom",
					title: "{session>/user/DisplayName}",
					buttons: [
						new Button({ text: "{session>/user/Username} ({session>/user/Role})", enabled: false }),
						new Button({ text: this.text("changePassword"), icon: "sap-icon://key",
							visible: "{= ${session>/method} === 'local'}", press: () => this._openPasswordDialog() }),
						new Button({ text: this.text("signOut"), icon: "sap-icon://log", press: () => this.onSignOut() })
					]
				});
				this.getView().addDependent(this._userMenu);
			}
			this._userMenu.setModel(session, "session");
			this._userMenu.openBy(avatar);
		},

		async onSignOut() {
			await this.getSession().logout();
			this.getRouter().navTo("login", {}, true);
		},

		_openPasswordDialog() {
			const current = new Input({ type: "Password" });
			const next = new Input({ type: "Password" });
			const repeat = new Input({ type: "Password" });
			const message = new Text({ visible: false }).addStyleClass("sapUiTinyMarginTop sapThemeCriticalText");
			const dialog = new Dialog({
				title: this.text("changePassword"),
				contentWidth: "22rem",
				content: new VBox({ items: [
					new Label({ text: this.text("currentPassword"), labelFor: current, required: true }), current,
					new Label({ text: this.text("newPassword"), labelFor: next, required: true }), next,
					new Label({ text: this.text("repeatPassword"), labelFor: repeat, required: true }), repeat,
					new Text({ text: this.text("passwordPolicy") }).addStyleClass("sapUiTinyMarginTop"),
					message
				] }).addStyleClass("sapUiSmallMargin"),
				beginButton: new Button({ text: this.text("save"), type: "Emphasized", press: async () => {
					const show = (t) => { message.setText(t); message.setVisible(true); };
					if (next.getValue() !== repeat.getValue()) return show(this.text("passwordMismatch"));
					try {
						await this.getSession().changePassword(current.getValue(), next.getValue());
						dialog.close();
						MessageToast.show(this.text("passwordChanged"));
					} catch (err) {
						show(err.message);
					}
				} }),
				endButton: new Button({ text: this.text("cancel"), press: () => dialog.close() }),
				afterClose: () => dialog.destroy()
			});
			this.getView().addDependent(dialog);
			dialog.open();
		}
	});
});
