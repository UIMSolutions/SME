/**
 * Global search over all master data (OData function Search(Query='…')). Results are grouped by
 * entity set; a result opens the entry in its list.
 */
sap.ui.define([
	"uim/sme/controller/BaseController",
	"uim/sme/model/entities",
	"sap/ui/model/json/JSONModel"
], function (BaseController, entities, JSONModel) {
	"use strict";

	return BaseController.extend("uim.sme.controller.Search", {
		onInit() {
			this.getView().setModel(new JSONModel({ query: "", results: [], busy: false, message: "", noData: "" }), "search");
			this.getRouter().getRoute("search").attachPatternMatched(this._onMatched, this);
		},

		async _onMatched(e) {
			const query = (e.getParameter("arguments")["?query"] || {}).q || "";
			await this.getOwnerComponent().ready;
			this.getOwnerComponent().getModel("appView").setProperty("/title", this.text("search"));
			const m = this.getView().getModel("search");
			m.setProperty("/query", query);
			if (query) this._run(query);
			else {
				m.setProperty("/results", []);
				m.setProperty("/noData", this.text("searchHint"));
			}
			setTimeout(() => this.byId("globalSearch").focus(), 0);
		},

		onSearch() {
			const q = (this.getView().getModel("search").getProperty("/query") || "").trim();
			// keep the query in the URL (back button, bookmarks)
			this.getRouter().navTo("search", { "?query": q ? { q } : {} }, true);
		},

		async _run(query) {
			const m = this.getView().getModel("search");
			m.setProperty("/message", "");
			if (query.trim().length < 2) {
				m.setProperty("/results", []);
				m.setProperty("/noData", this.text("searchTooShort"));
				return;
			}
			m.setProperty("/busy", true);
			try {
				const isAdmin = this.getSession().getModel().getProperty("/isAdmin");
				const r = await this.api("GET", "Search(Query='" + encodeURIComponent(query.replace(/'/g, "''")) + "')?$top=100", null, true);
				const results = r.value.filter((h) => entities.get(h.EntitySet) && (!entities.get(h.EntitySet).adminOnly || isAdmin))
					.map((h) => Object.assign(h, {
						group: this.text("set_" + h.EntitySet),
						icon: entities.get(h.EntitySet).icon,
						fieldLabel: h.Field ? this.text("f_" + h.Field) : ""
					}));
				m.setProperty("/results", results);
				m.setProperty("/noData", this.text("searchNoResults", [query]));
				m.setProperty("/message", results.length ? this.text("searchCount", [results.length]) : "");
			} catch (err) {
				m.setProperty("/results", []);
				m.setProperty("/noData", err.message || this.text("networkError"));
			} finally {
				m.setProperty("/busy", false);
			}
		},

		onResult(e) {
			const hit = e.getSource().getBindingContext("search").getObject();
			this.getRouter().navTo("list", { entity: hit.EntitySet, "?query": { id: hit.ID } });
		}
	});
});
