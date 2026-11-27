/**
 * Client-side downloads: CSV from table data (";" separated, UTF-8 BOM - opens directly in
 * Excel) and saving a Blob (e.g. an authenticated export response) under a file name.
 */
sap.ui.define([], function () {
	"use strict";

	function cell(v) {
		let s = v === null || v === undefined ? "" : String(v);
		if (/^[=+\-@]/.test(s) && isNaN(Number(s))) s = "'" + s; // no spreadsheet formulas
		return /[;"\r\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
	}

	return {
		toCsv(header, rows) {
			return "﻿" + [header].concat(rows).map((r) => r.map(cell).join(";")).join("\r\n") + "\r\n";
		},

		saveBlob(blob, fileName) {
			const url = URL.createObjectURL(blob);
			const a = document.createElement("a");
			a.href = url;
			a.download = fileName;
			document.body.appendChild(a);
			a.click();
			a.remove();
			setTimeout(() => URL.revokeObjectURL(url), 1000);
		},

		saveCsv(fileName, header, rows) {
			this.saveBlob(new Blob([this.toCsv(header, rows)], { type: "text/csv;charset=utf-8" }), fileName);
		},

		/** File name from a Content-Disposition header, or the fallback. */
		fileName(res, fallback) {
			const m = /filename="([^"]+)"/.exec(res.headers.get("Content-Disposition") || "");
			return m ? m[1] : fallback;
		}
	};
});
