/**
 * Data exchange: export (all entity sets as JSON, or one set as CSV/JSON) and import
 * (JSON document of the export, or CSV/JSON for one entity set). "Check" runs the import as dry
 * run; "Import" writes only if every row is valid. Users are never exported or imported.
 */
sap.ui.define([
	"uim/sme/controller/BaseController",
	"uim/sme/model/entities",
	"uim/sme/model/download",
	"sap/ui/model/json/JSONModel",
	"sap/m/MessageBox",
	"sap/m/MessageToast"
], function (BaseController, entities, download, JSONModel, MessageBox, MessageToast) {
	"use strict";

	return BaseController.extend("uim.sme.controller.Transfer", {
		onInit() {
			this.getView().setModel(new JSONModel({
				sets: [], targets: [], exportSet: "Experts", importTarget: "_all", fileName: "", busy: false,
				summary: "", summaryType: "Information", results: [], allResults: [], onlyErrors: false
			}), "tr");
			this.getRouter().getRoute("transfer").attachPatternMatched(this._onMatched, this);
		},

		async _onMatched() {
			await this.getOwnerComponent().ready;
			this.getOwnerComponent().getModel("appView").setProperty("/title", this.text("page_transfer"));
			const sets = entities.groups.flatMap((g) => g.sets).filter((s) => !entities.get(s).adminOnly)
				.map((s) => ({ key: s, text: this.text("set_" + s) }));
			const m = this.getView().getModel("tr");
			m.setProperty("/sets", sets);
			m.setProperty("/targets", [{ key: "_all", text: this.text("importAll") }].concat(sets));
		},

		async _download(url, fallback) {
			try {
				const res = await this.getSession().request("GET", url);
				if (!res.ok) throw new Error((await res.json()).error.message);
				download.saveBlob(await res.blob(), download.fileName(res, fallback));
			} catch (e) {
				MessageBox.error(e.message || this.text("networkError"));
			}
		},

		onExportAll() { this._download("odata/data/export", "sme-export.json"); },

		onExportSet(e) {
			const format = e.getSource().data("format");
			const set = this.getView().getModel("tr").getProperty("/exportSet");
			this._download(`odata/data/export/${set}?format=${format}`, `${set}.${format}`);
		},

		onReset() {
			const m = this.getView().getModel("tr");
			m.setProperty("/summary", "");
			m.setProperty("/results", []);
		},

		onFile(e) {
			const file = e.getParameter("files") && e.getParameter("files")[0];
			const m = this.getView().getModel("tr");
			this.onReset();
			this._content = null;
			m.setProperty("/fileName", "");
			if (!file) return;
			const reader = new FileReader();
			reader.onload = () => {
				this._content = reader.result;
				this._isCsv = /\.csv$/i.test(file.name) || !/^\s*[[{]/.test(reader.result.replace(/^﻿/, ""));
				m.setProperty("/fileName", file.name);
			};
			reader.onerror = () => MessageBox.error(this.text("fileReadError"));
			reader.readAsText(file, "utf-8");
		},

		async onImport(e) {
			const apply = e.getSource().data("apply") === "true";
			const m = this.getView().getModel("tr");
			const target = m.getProperty("/importTarget");
			if (!this._content) return;
			if (target === "_all" && this._isCsv) {
				MessageBox.warning(this.text("csvNeedsSet"));
				return;
			}
			if (apply) {
				const ok = await new Promise((resolve) => MessageBox.confirm(this.text("importConfirm", [m.getProperty("/fileName")]),
					{ onClose: (a) => resolve(a === MessageBox.Action.OK) }));
				if (!ok) return;
			}
			const url = (target === "_all" ? "odata/data/import" : "odata/data/import/" + target) + "?dryRun=" + !apply;
			m.setProperty("/busy", true);
			try {
				const res = await this.getSession().request("POST", url, this._content,
					{ "Content-Type": this._isCsv ? "text/csv;charset=utf-8" : "application/json" });
				let rep;
				try { rep = await res.json(); } catch (x) { throw new Error(res.statusText); }
				if (rep.error) throw new Error(rep.error.message);
				this._showReport(rep);
				if (rep.applied) MessageToast.show(this.text("importDone"));
			} catch (err) {
				m.setProperty("/summary", err.message || this.text("networkError"));
				m.setProperty("/summaryType", "Error");
				m.setProperty("/results", []);
			} finally {
				m.setProperty("/busy", false);
			}
		},

		_showReport(rep) {
			const m = this.getView().getModel("tr");
			const results = rep.results.map((r) => Object.assign(r, {
				actionText: this.text("action_" + r.action),
				state: r.action === "error" ? "Error" : r.action === "create" ? "Success" : "Information",
				icon: r.action === "error" ? "sap-icon://error" : r.action === "create" ? "sap-icon://add" : "sap-icon://edit",
				setText: this.text("set_" + r.entitySet)
			}));
			results.sort((a, b) => (a.action === "error" ? 0 : 1) - (b.action === "error" ? 0 : 1));
			m.setProperty("/allResults", results);
			m.setProperty("/onlyErrors", rep.failed > 0);
			this.onOnlyErrors();
			const counts = [rep.created, rep.updated, rep.failed];
			if (rep.failed) {
				m.setProperty("/summary", this.text("importFailed", counts));
				m.setProperty("/summaryType", "Error");
			} else if (rep.applied) {
				m.setProperty("/summary", this.text("importApplied", counts));
				m.setProperty("/summaryType", "Success");
			} else {
				m.setProperty("/summary", this.text("importChecked", counts));
				m.setProperty("/summaryType", "Information");
			}
		},

		onOnlyErrors() {
			const m = this.getView().getModel("tr");
			const all = m.getProperty("/allResults");
			m.setProperty("/results", m.getProperty("/onlyErrors") ? all.filter((r) => r.action === "error") : all);
		}
	});
});
