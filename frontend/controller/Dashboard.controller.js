/**
 * Dashboard: KPI tiles (one headline number each) and cards with horizontal bars
 * (one series per card, value as text next to the label, tooltip on hover). Data from
 * GET odata/analytics/dashboard; the tables behind every card are on the Analysis page.
 */
sap.ui.define([
	"uim/sme/controller/BaseController",
	"uim/sme/model/formatter",
	"sap/ui/model/json/JSONModel",
	"sap/m/MessageBox"
], function (BaseController, formatter, JSONModel, MessageBox) {
	"use strict";

	return BaseController.extend("uim.sme.controller.Dashboard", {
		formatter,

		onInit() {
			this.getView().setModel(new JSONModel({ busy: false, today: "", kpiTiles: [], cards: [] }), "dash");
			this.getRouter().getRoute("dashboard").attachPatternMatched(this._onMatched, this);
		},

		async _onMatched() {
			await this.getOwnerComponent().ready;
			this.getOwnerComponent().getModel("appView").setProperty("/title", this.text("page_dashboard"));
			this.onRefresh();
		},

		async onRefresh() {
			const m = this.getView().getModel("dash");
			m.setProperty("/busy", true);
			try {
				const d = await this.loadDashboard();
				m.setProperty("/today", d.today);
				m.setProperty("/kpiTiles", this._kpis(d));
				m.setProperty("/cards", this._cards(d));
			} catch (e) {
				if (e.status !== 401) MessageBox.error(e.message || this.text("networkError"));
			} finally {
				m.setProperty("/busy", false);
			}
		},

		/** Shared with the Analysis page. */
		async loadDashboard() {
			const res = await this.getSession().request("GET", "odata/analytics/dashboard");
			if (!res.ok) {
				let msg = res.statusText;
				try { msg = (await res.json()).error.message; } catch (e) { /* keep */ }
				throw Object.assign(new Error(msg), { status: res.status });
			}
			return res.json();
		},

		_kpis(d) {
			const k = d.kpis;
			const t = (key, value, icon, target, color, footer) => ({
				title: this.text("kpi_" + key), subtitle: "", value: String(value), icon, target,
				color: color || "Neutral", footer: footer || ""
			});
			return [
				t("projectsOpen", k.projectsOpen, "sap-icon://capital-projects", "manage/Projects"),
				t("massnahmenOpen", k.massnahmenOpen, "sap-icon://activity-items", "manage/Massnahmen"),
				t("arbeitspaketeOpen", k.arbeitspaketeOpen, "sap-icon://task", "manage/Arbeitspakete"),
				t("openEffort", k.openEffortDays, "sap-icon://time-entry-request", "analysis?tab=workload", "Neutral",
					this.text("ofTotal", [k.effortDays])),
				t("overdue", k.overdue, "sap-icon://alert", "analysis?tab=overdue", k.overdue ? "Critical" : "Good"),
				t("ideasOpen", k.ideasOpen, "sap-icon://lightbulb", "manage/Ideen"),
				t("solutionsInUse", k.solutionsInUse, "sap-icon://puzzle", "manage/Loesungen"),
				t("findings", k.findings, "sap-icon://quality-issue", "analysis?tab=quality", k.findings ? "Critical" : "Good")
			];
		},

		/** Converts {key,count}[] into bars; widths relative to the largest value (one scale per card). */
		_bars(items, labelFn, navFn) {
			const max = Math.max(1, ...items.map((i) => i.count));
			return items.map((i) => ({
				label: labelFn(i), valueText: String(i.count), percent: Math.round(i.count * 100 / max),
				state: "Information", nav: navFn ? navFn(i) : ""
			}));
		},

		_cards(d) {
			const st = (k) => this.text("enum_" + k);
			const card = (id, icon, bars, tab) => ({ id, icon, title: this.text("card_" + id), bars, tab: tab || "", empty: this.text("noData") });
			const projects = d.projects.map((p) => ({
				label: p.name,
				valueText: p.percent + " % · " + this.text("effortDone", [p.doneEffortDays, p.effortDays]),
				percent: p.percent, state: p.overdue ? "Warning" : "Information", nav: "manage/Projects?id=" + p.id
			}));
			const workload = d.workload.filter((w) => w.openEffortDays > 0 || w.openArbeitspakete > 0).slice(0, 6);
			const maxW = Math.max(1, ...workload.map((w) => w.openEffortDays));
			return [
				card("projectProgress", "sap-icon://capital-projects", projects, "projects"),
				card("projectStatus", "sap-icon://capital-projects", this._bars(d.projectStatus, (i) => st(i.key))),
				card("massnahmeStatus", "sap-icon://activity-items", this._bars(d.massnahmeStatus, (i) => st(i.key))),
				card("arbeitspaketStatus", "sap-icon://task", this._bars(d.arbeitspaketStatus, (i) => st(i.key))),
				card("workload", "sap-icon://employee", workload.map((w) => ({
					label: w.name, valueText: this.text("effortOpen", [w.openEffortDays, w.openArbeitspakete]),
					percent: Math.round(w.openEffortDays * 100 / maxW), state: "Information", nav: "manage/Experts?id=" + w.expertId
				})), "workload"),
				card("overdue", "sap-icon://alert", d.overdue.slice(0, 6).map((o) => ({
					label: o.label + (o.responsible ? " (" + o.responsible + ")" : ""),
					valueText: this.text("daysOverdue", [o.daysOverdue]),
					percent: Math.min(100, Math.round(o.daysOverdue * 100 / 90)), state: "Error",
					nav: "manage/" + o.entitySet + "?id=" + o.id
				})), "overdue"),
				card("ideaStatus", "sap-icon://lightbulb", this._bars(d.ideaStatus, (i) => st(i.key))),
				card("solutionStatus", "sap-icon://puzzle", this._bars(d.solutionStatus, (i) => st(i.key))),
				card("themeCoverage", "sap-icon://lightbulb", this._bars(d.themeCoverage, (i) => i.key), "themes"),
				card("productUsage", "sap-icon://product", this._bars(d.productUsage.slice(0, 6).map((p) =>
					({ key: p.name, count: p.usecases, id: p.id })), (i) => i.key, (i) => "manage/Products?id=" + i.id), "products")
			];
		},

		_go(hash) {
			const [path, query] = hash.split("?");
			const q = Object.fromEntries(new URLSearchParams(query || ""));
			const parts = path.split("/");
			if (parts[0] === "manage") this.getRouter().navTo("list", { entity: parts[1], "?query": q });
			else this.getRouter().navTo(parts[0], Object.keys(q).length ? { "?query": q } : {});
		},

		onKpi(e) { this._go(e.getSource().getBindingContext("dash").getProperty("target")); },
		onBar(e) { this._go(e.getSource().getBindingContext("dash").getProperty("nav")); },
		onCardDetails(e) {
			this.getRouter().navTo("analysis", { "?query": { tab: e.getSource().getBindingContext("dash").getProperty("tab") } });
		},
		onAnalysis() { this.getRouter().navTo("analysis"); }
	});
});
