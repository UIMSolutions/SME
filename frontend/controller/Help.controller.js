/**
 * Help page: general topics (from i18n, HTML) plus one topic per entity set, generated from the
 * entity configuration (description, required fields, relations). ?topic=<id> opens one topic.
 */
sap.ui.define([
	"uim/sme/controller/BaseController",
	"uim/sme/model/entities",
	"sap/ui/model/json/JSONModel"
], function (BaseController, entities, JSONModel) {
	"use strict";

	const GENERAL = [
		{ id: "overview", icon: "sap-icon://hint" },
		{ id: "navigation", icon: "sap-icon://navigation-right-arrow" },
		{ id: "editing", icon: "sap-icon://edit" },
		{ id: "hierarchy", icon: "sap-icon://org-chart" },
		{ id: "search", icon: "sap-icon://search" },
		{ id: "rules", icon: "sap-icon://validate" },
		{ id: "dashboard", icon: "sap-icon://business-objects-experience" },
		{ id: "analysis", icon: "sap-icon://horizontal-bar-chart" },
		{ id: "transfer", icon: "sap-icon://upload-to-cloud" },
		{ id: "roles", icon: "sap-icon://role" },
		{ id: "session", icon: "sap-icon://locked" }
	];

	return BaseController.extend("uim.sme.controller.Help", {
		onInit() {
			this.getView().setModel(new JSONModel({ filter: "", topics: [], visible: [] }), "help");
			this.getRouter().getRoute("help").attachPatternMatched(this._onMatched, this);
		},

		async _onMatched(e) {
			const topic = (e.getParameter("arguments")["?query"] || {}).topic || "overview";
			await this.getOwnerComponent().ready;
			this.getOwnerComponent().getModel("appView").setProperty("/title", this.text("help"));
			const isAdmin = this.getSession().getModel().getProperty("/isAdmin");
			const topics = GENERAL.map((t) => ({
				id: t.id, icon: t.icon, set: "",
				title: this.text("helpTopic_" + t.id),
				html: this.text("helpText_" + t.id)
			})).concat(entities.groups.flatMap((g) => g.sets)
				.filter((s) => !entities.get(s).adminOnly || isAdmin)
				.map((s) => ({
					id: s, set: s, icon: entities.get(s).icon,
					title: this.text("set_" + s),
					html: entities.helpHtml(s, this.text.bind(this))
				})));
			topics.forEach((t) => { t.expanded = t.id === topic; });
			const m = this.getView().getModel("help");
			m.setProperty("/topics", topics);
			m.setProperty("/filter", "");
			this.onFilter();
			// bring the requested topic into view
			setTimeout(() => {
				const box = this.byId("topics");
				const panel = box.getItems().find((p) => p.getBindingContext("help").getProperty("id") === topic);
				if (panel && panel.getDomRef()) panel.getDomRef().scrollIntoView({ block: "start" });
			}, 300);
		},

		onFilter() {
			const m = this.getView().getModel("help");
			const q = (m.getProperty("/filter") || "").toLowerCase().trim();
			const strip = (h) => h.replace(/<[^>]+>/g, " ");
			const topics = m.getProperty("/topics");
			const visible = !q ? topics : topics.filter((t) => (t.title + " " + strip(t.html)).toLowerCase().includes(q));
			if (q) visible.forEach((t) => { t.expanded = true; });
			m.setProperty("/visible", visible);
		},

		onOpenSet(e) {
			const set = e.getSource().getBindingContext("help").getProperty("set");
			this.getRouter().navTo("list", { entity: set });
		}
	});
});
