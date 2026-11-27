sap.ui.define([
	"uim/sme/controller/BaseController",
	"uim/sme/model/entities",
	"sap/ui/model/json/JSONModel"
], function (BaseController, entities, JSONModel) {
	"use strict";

	return BaseController.extend("uim.sme.controller.Home", {
		onInit() {
			this.getView().setModel(new JSONModel({ groups: [] }), "home");
			this.getRouter().getRoute("home").attachPatternMatched(this._onMatched, this);
		},

		async _onMatched() {
			await this.getOwnerComponent().ready;
			if (!this.getSession().isAuthenticated()) return;
			const isAdmin = this.getSession().getModel().getProperty("/isAdmin");
			const insights = {
				id: "insights", title: this.text("group_insights"), visible: true,
				tiles: entities.pages.map((p) => ({
					route: p.route, title: this.text("page_" + p.route), subtitle: this.text("pageSub_" + p.route),
					icon: p.icon, count: ""
				}))
			};
			const groups = entities.groups.map((g) => ({
				id: g.id,
				title: this.text("group_" + g.id),
				visible: g.sets.some((s) => !entities.get(s).adminOnly || isAdmin),
				tiles: g.sets.filter((s) => !entities.get(s).adminOnly || isAdmin).map((s) => ({
					set: s,
					title: this.text("set_" + s),
					subtitle: this.text("manage"),
					icon: entities.get(s).icon,
					count: "…"
				}))
			}));
			const model = this.getView().getModel("home");
			model.setProperty("/groups", [insights].concat(groups));
			// counts in parallel; a failing count just stays empty
			groups.forEach((g, i) => g.tiles.forEach(async (t, ti) => {
				const gi = i + 1; // after the insights group
				try {
					const r = await this.api("GET", t.set + "?$top=0&$count=true", null, true);
					model.setProperty(`/groups/${gi}/tiles/${ti}/count`, String(r["@odata.count"]));
				} catch (e) {
					model.setProperty(`/groups/${gi}/tiles/${ti}/count`, "");
				}
			}));
		},

		onSearch(e) {
			const q = (e.getParameter("query") || "").trim();
			if (q) this.getRouter().navTo("search", { "?query": { q } });
		},

		onTile(e) {
			const ctx = e.getSource().getBindingContext("home");
			if (ctx.getProperty("route")) this.getRouter().navTo(ctx.getProperty("route"));
			else this.getRouter().navTo("list", { entity: ctx.getProperty("set") });
		}
	});
});
