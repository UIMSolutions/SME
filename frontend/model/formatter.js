sap.ui.define([
	"sap/ui/core/format/DateFormat"
], function (DateFormat) {
	"use strict";

	const dateFmt = DateFormat.getDateInstance({ style: "medium" });
	const dateTimeFmt = DateFormat.getDateTimeInstance({ style: "medium" });

	return {
		/** "2026-11-27" -> localized medium date; "" for empty. */
		date(iso) {
			if (!iso) return "";
			const [y, m, d] = iso.split("-").map(Number);
			return dateFmt.format(new Date(y, m - 1, d));
		},

		dateTime(iso) {
			return iso ? dateTimeFmt.format(new Date(iso)) : "";
		},

		/** Resolves one id or a list of ids to labels using a lookup map {id: label}. */
		refs(value, lookup) {
			const ids = Array.isArray(value) ? value : (value ? [value] : []);
			return ids.map((id) => (lookup && lookup[id]) || id).join(", ");
		},

		initials(name) {
			return (name || "?").split(/\s+/).filter(Boolean).slice(0, 2).map((p) => p[0].toUpperCase()).join("");
		},

		statusState(status) {
			return { active: "Information", inProgress: "Information", completed: "Success", done: "Success",
				onHold: "Warning", open: "None", planned: "None", cancelled: "Error", high: "Error",
				medium: "Warning", low: "Success" }[status] || "None";
		}
	};
});
