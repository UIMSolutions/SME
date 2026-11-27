/**
 * Analyses: one tab per analysis with a sortable, filterable table and CSV download.
 * Same data source as the dashboard (odata/analytics/dashboard). A row opens the entry.
 */
sap.ui.define([
	"uim/sme/controller/BaseController",
	"uim/sme/controller/Dashboard.controller",
	"uim/sme/model/download",
	"uim/sme/model/formatter",
	"sap/ui/model/json/JSONModel",
	"sap/ui/model/Sorter",
	"sap/m/Button",
	"sap/m/Column",
	"sap/m/ColumnListItem",
	"sap/m/IconTabFilter",
	"sap/m/MessageBox",
	"sap/m/ObjectStatus",
	"sap/m/OverflowToolbar",
	"sap/m/ProgressIndicator",
	"sap/m/SearchField",
	"sap/m/Table",
	"sap/m/Text",
	"sap/m/Title",
	"sap/m/ToolbarSpacer"
], function (BaseController, DashboardController, download, formatter, JSONModel, Sorter, Button, Column, ColumnListItem,
	IconTabFilter, MessageBox, ObjectStatus, OverflowToolbar, ProgressIndicator, SearchField, Table, Text, Title, ToolbarSpacer) {
	"use strict";

	return BaseController.extend("uim.sme.controller.Analysis", {
		onInit() {
			this.getView().setModel(new JSONModel({ busy: false, tab: "projects", data: {} }), "an");
			this.getRouter().getRoute("analysis").attachPatternMatched(this._onMatched, this);
		},

		/** Table definitions: columns (key, type) and how a row navigates. */
		_defs() {
			const st = (k) => (k ? this.text("enum_" + k) : "");
			const set = (k) => this.text("one_" + k);
			return [
				{ id: "projects", icon: "sap-icon://capital-projects", rows: (d) => d.projects,
					nav: (r) => ["Projects", r.id],
					columns: [["name", "text"], ["status", "enum"], ["responsible", "text"], ["massnahmen", "number"],
						["arbeitspakete", "number"], ["doneArbeitspakete", "number"], ["effortDays", "number"],
						["doneEffortDays", "number"], ["percent", "percent"], ["overdue", "number"]] },
				{ id: "workload", icon: "sap-icon://employee", rows: (d) => d.workload,
					nav: (r) => ["Experts", r.expertId],
					columns: [["name", "text"], ["projects", "number"], ["massnahmen", "number"], ["arbeitspakete", "number"],
						["openArbeitspakete", "number"], ["effortDays", "number"], ["openEffortDays", "number"]] },
				{ id: "overdue", icon: "sap-icon://alert", rows: (d) => d.overdue.map((o) => Object.assign({ kind: set(o.entitySet) }, o)),
					nav: (r) => [r.entitySet, r.id],
					columns: [["label", "text"], ["kind", "text"], ["responsible", "text"], ["dueDate", "date"], ["daysOverdue", "overdue"]] },
				{ id: "products", icon: "sap-icon://product", rows: (d) => d.productUsage,
					nav: (r) => ["Products", r.id],
					columns: [["name", "text"], ["productGroup", "text"], ["platforms", "number"], ["usecases", "number"],
						["massnahmen", "number"], ["loesungsbausteine", "number"], ["loesungen", "number"]] },
				{ id: "themes", icon: "sap-icon://lightbulb", rows: (d) => d.themeCoverage,
					nav: null,
					columns: [["key", "text"], ["count", "number"]] },
				{ id: "quality", icon: "sap-icon://quality-issue",
					rows: (d) => d.findings.map((f) => Object.assign({ kind: set(f.entitySet), ruleText: this.text("rule_" + f.rule) }, f)),
					nav: (r) => [r.entitySet, r.id],
					columns: [["severity", "severity"], ["label", "text"], ["kind", "text"], ["ruleText", "text"]] }
			].map((d) => Object.assign(d, { st }));
		},

		async _onMatched(e) {
			const q = e.getParameter("arguments")["?query"] || {};
			await this.getOwnerComponent().ready;
			this.getOwnerComponent().getModel("appView").setProperty("/title", this.text("page_analysis"));
			const m = this.getView().getModel("an");
			if (!this._built) { this._build(); this._built = true; }
			if (q.tab) m.setProperty("/tab", q.tab);
			m.setProperty("/busy", true);
			try {
				const d = await DashboardController.prototype.loadDashboard.call(this);
				const data = {};
				this._defs().forEach((def) => { data[def.id] = { rows: def.rows(d), visible: def.rows(d), query: "" }; });
				m.setProperty("/data", data);
			} catch (err) {
				if (err.status !== 401) MessageBox.error(err.message || this.text("networkError"));
			} finally {
				m.setProperty("/busy", false);
			}
		},

		_build() {
			const bar = this.byId("tabs");
			this._defs().forEach((def) => {
				const base = "an>/data/" + def.id;
				const table = new Table({
					growing: true, growingThreshold: 50, sticky: ["ColumnHeaders", "HeaderToolbar"],
					noDataText: this.text("noData"),
					headerToolbar: new OverflowToolbar({ content: [
						new Title({ text: this.text("tab_" + def.id), level: "H2" }),
						new ToolbarSpacer(),
						new SearchField({ width: "14rem", liveChange: (e) => this._filter(def, e.getParameter("newValue")) }),
						new Button({ icon: "sap-icon://excel-attachment", text: this.text("csv"), tooltip: this.text("downloadCsv"),
							press: () => this._csv(def) })
					] })
				});
				const cells = [];
				def.columns.forEach(([key, type], i) => {
					const numeric = ["number", "percent", "overdue"].includes(type);
					table.addColumn(new Column({
						header: new Text({ text: this.text("col_" + key) }),
						hAlign: numeric ? "End" : "Begin",
						minScreenWidth: i < 2 ? "" : "Tablet", demandPopin: i >= 2
					}));
					const path = "an>" + key;
					if (type === "percent") cells.push(new ProgressIndicator({ percentValue: "{" + path + "}", displayValue: "{" + path + "} %",
						width: "8rem", displayAnimation: false }));
					else if (type === "severity") cells.push(new ObjectStatus({
						text: { path, formatter: (v) => this.text("sev_" + v) },
						icon: { path, formatter: (v) => (v === "warning" ? "sap-icon://warning" : "sap-icon://hint") },
						state: { path, formatter: (v) => (v === "warning" ? "Warning" : "Information") } }));
					else if (type === "overdue") cells.push(new ObjectStatus({ text: "{" + path + "}", state: "Error", icon: "sap-icon://alert" }));
					else if (type === "enum") cells.push(new Text({ text: { path, formatter: def.st } }));
					else if (type === "date") cells.push(new Text({ text: { path, formatter: formatter.date } }));
					else cells.push(new Text({ text: "{" + path + "}" }));
				});
				table.bindItems({
					path: base + "/visible",
					template: new ColumnListItem({ type: def.nav ? "Navigation" : "Inactive", cells,
						press: (e) => {
							const [entity, id] = def.nav(e.getSource().getBindingContext("an").getObject());
							this.getRouter().navTo("list", { entity, "?query": { id } });
						} }),
					templateShareable: false
				});
				bar.addItem(new IconTabFilter({
					key: def.id, icon: def.icon, text: this.text("tab_" + def.id),
					count: "{= ${" + base + "/rows} ? ${" + base + "/rows}.length : '' }",
					content: [table]
				}));
			});
		},

		onTab(e) {
			this.getRouter().navTo("analysis", { "?query": { tab: e.getParameter("key") } }, true);
		},

		_filter(def, q) {
			const m = this.getView().getModel("an");
			const rows = m.getProperty("/data/" + def.id + "/rows") || [];
			const needle = (q || "").toLowerCase();
			m.setProperty("/data/" + def.id + "/visible", !needle ? rows
				: rows.filter((r) => def.columns.some(([k]) => String(r[k] === undefined ? "" : r[k]).toLowerCase().includes(needle))));
		},

		_csv(def) {
			const rows = this.getView().getModel("an").getProperty("/data/" + def.id + "/visible") || [];
			const header = def.columns.map(([k]) => this.text("col_" + k));
			download.saveCsv("sme-" + def.id + ".csv", header, rows.map((r) => def.columns.map(([k, type]) =>
				type === "enum" ? def.st(r[k]) : type === "severity" ? this.text("sev_" + r[k]) : r[k])));
		}
	});
});
