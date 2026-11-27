/**
 * Declarative description of every managed entity set: fields, list columns, lookups.
 * The generic List controller builds table and edit dialog from it. Field names are the
 * OData property names of the backend ($metadata); labels come from i18n ("f_<Field>").
 *
 * Field types: text, textarea, email, date, enum, bool, ref (one id), refs (one or more ids),
 * password (write-only, Users).
 *
 * `related`: entity sets that reference this one (inverse of ref/refs). They are loaded via the
 * OData navigation <Set>('<id>')/<Related> and shown in the edit dialog; with `inList` also as
 * a column of the table (column name "rel:<Related>").
 */
sap.ui.define([], function () {
	"use strict";

	const name = (e) => e.Name;
	const enums = {
		ProjectStatus: ["planned", "active", "onHold", "completed", "cancelled"],
		WorkStatus: ["open", "inProgress", "done", "cancelled"],
		IdeaStatus: ["submitted", "evaluating", "accepted", "rejected", "implemented"],
		SolutionStatus: ["draft", "approved", "inUse", "retired"],
		BausteinKind: ["component", "service", "integration", "data", "process"],
		Priority: ["low", "medium", "high"],
		Role: ["viewer", "editor", "admin"]
	};

	const sets = {
		Experts: {
			icon: "sap-icon://customer", group: "people",
			label: (e) => e.FirstName + " " + e.LastName,
			columns: ["LastName", "FirstName", "Email", "ReferatID", "ThemeIDs"],
			related: [
				{ set: "Projects", via: "ResponsibleID" }, { set: "Massnahmen", via: "ResponsibleID" },
				{ set: "Arbeitspakete", via: "ResponsibleID" }, { set: "Ideen", via: "SubmitterID" }
			],
			fields: [
				{ name: "FirstName", type: "text", required: true, max: 100 },
				{ name: "LastName", type: "text", required: true, max: 100 },
				{ name: "Email", type: "email", max: 254 },
				{ name: "Phone", type: "text", max: 50 },
				{ name: "ReferatID", type: "ref", target: "Referate" },
				{ name: "ThemeIDs", type: "refs", target: "Themes", required: true }
			]
		},
		Themes: {
			icon: "sap-icon://lightbulb", group: "people", label: name,
			columns: ["Name", "rel:Experts", "Description"],
			related: [{ set: "Experts", via: "ThemeIDs", inList: true }, { set: "Ideen", via: "ThemeIDs" }],
			fields: [
				{ name: "Name", type: "text", required: true, max: 200 },
				{ name: "Description", type: "textarea", max: 4000 }
			]
		},
		Referate: {
			icon: "sap-icon://building", group: "people",
			label: (e) => e.Code + " – " + e.Name,
			columns: ["Code", "Name", "Head"],
			related: [{ set: "Experts", via: "ReferatID" }, { set: "Projects", via: "ReferatID" }],
			fields: [
				{ name: "Code", type: "text", required: true, max: 20 },
				{ name: "Name", type: "text", required: true, max: 200 },
				{ name: "Head", type: "text", max: 200 },
				{ name: "Description", type: "textarea", max: 4000 }
			]
		},
		Products: {
			icon: "sap-icon://product", group: "products", label: name,
			columns: ["Name", "Vendor", "Version", "ProductGroupID", "PlatformIDs"],
			related: [{ set: "Usecases", via: "ProductIDs" }, { set: "Loesungsbausteine", via: "ProductIDs" }],
			fields: [
				{ name: "Name", type: "text", required: true, max: 200 },
				{ name: "Vendor", type: "text", max: 200 },
				{ name: "Version", type: "text", max: 50 },
				{ name: "ProductGroupID", type: "ref", target: "ProductGroups", required: true },
				{ name: "PlatformIDs", type: "refs", target: "Platforms", required: true },
				{ name: "Description", type: "textarea", max: 4000 }
			]
		},
		ProductGroups: {
			icon: "sap-icon://folder-full", group: "products", label: name,
			columns: ["Name", "rel:Products", "Description"],
			related: [{ set: "Products", via: "ProductGroupID", inList: true }],
			fields: [
				{ name: "Name", type: "text", required: true, max: 200 },
				{ name: "Description", type: "textarea", max: 4000 }
			]
		},
		Platforms: {
			icon: "sap-icon://it-host", group: "products", label: name,
			columns: ["Name", "Vendor", "rel:Products"],
			related: [{ set: "Products", via: "PlatformIDs", inList: true }],
			fields: [
				{ name: "Name", type: "text", required: true, max: 200 },
				{ name: "Vendor", type: "text", max: 200 },
				{ name: "Description", type: "textarea", max: 4000 }
			]
		},
		Usecases: {
			icon: "sap-icon://process", group: "products", label: (e) => e.Title,
			columns: ["Title", "Priority", "ProductIDs", "rel:Massnahmen"],
			related: [{ set: "Massnahmen", via: "UsecaseIDs", inList: true }, { set: "Loesungen", via: "UsecaseIDs" }],
			fields: [
				{ name: "Title", type: "text", required: true, max: 200 },
				{ name: "Priority", type: "enum", values: enums.Priority, defaultValue: "medium" },
				{ name: "ProductIDs", type: "refs", target: "Products", required: true },
				{ name: "Description", type: "textarea", max: 4000 }
			]
		},
		Projects: {
			icon: "sap-icon://capital-projects", group: "projects", label: name,
			columns: ["Name", "Status", "StartDate", "EndDate", "ResponsibleID", "MassnahmeIDs"],
			fields: [
				{ name: "Name", type: "text", required: true, max: 200 },
				{ name: "Status", type: "enum", values: enums.ProjectStatus, defaultValue: "planned" },
				{ name: "StartDate", type: "date" },
				{ name: "EndDate", type: "date" },
				{ name: "ResponsibleID", type: "ref", target: "Experts", required: true },
				{ name: "ReferatID", type: "ref", target: "Referate" },
				{ name: "MassnahmeIDs", type: "refs", target: "Massnahmen", required: true, exclusive: true },
				{ name: "Description", type: "textarea", max: 4000 }
			]
		},
		Massnahmen: {
			icon: "sap-icon://activity-items", group: "projects", label: (e) => e.Title,
			columns: ["Title", "Status", "Priority", "DueDate", "ResponsibleID", "rel:Projects"],
			related: [{ set: "Projects", via: "MassnahmeIDs", inList: true }],
			fields: [
				{ name: "Title", type: "text", required: true, max: 200 },
				{ name: "Status", type: "enum", values: enums.WorkStatus, defaultValue: "open" },
				{ name: "Priority", type: "enum", values: enums.Priority, defaultValue: "medium" },
				{ name: "DueDate", type: "date" },
				{ name: "ResponsibleID", type: "ref", target: "Experts", required: true },
				{ name: "ArbeitspaketIDs", type: "refs", target: "Arbeitspakete", required: true, exclusive: true },
				{ name: "UsecaseIDs", type: "refs", target: "Usecases", required: true },
				{ name: "Description", type: "textarea", max: 4000 }
			]
		},
		Arbeitspakete: {
			icon: "sap-icon://task", group: "projects", label: (e) => e.Title,
			columns: ["Title", "Status", "DueDate", "EffortDays", "ResponsibleID", "rel:Massnahmen"],
			related: [{ set: "Massnahmen", via: "ArbeitspaketIDs", inList: true }],
			fields: [
				{ name: "Title", type: "text", required: true, max: 200 },
				{ name: "Status", type: "enum", values: enums.WorkStatus, defaultValue: "open" },
				{ name: "StartDate", type: "date" },
				{ name: "DueDate", type: "date" },
				{ name: "EffortDays", type: "number", min: 0, defaultValue: 0 },
				{ name: "ResponsibleID", type: "ref", target: "Experts", required: true },
				{ name: "Description", type: "textarea", max: 4000 }
			]
		},
		Ideen: {
			icon: "sap-icon://lightbulb", group: "innovation", label: (e) => e.Title,
			columns: ["Title", "Status", "Priority", "SubmitterID", "ThemeIDs"],
			related: [{ set: "Loesungen", via: "IdeeIDs", inList: false }],
			fields: [
				{ name: "Title", type: "text", required: true, max: 200 },
				{ name: "Status", type: "enum", values: enums.IdeaStatus, defaultValue: "submitted" },
				{ name: "Priority", type: "enum", values: enums.Priority, defaultValue: "medium" },
				{ name: "SubmitterID", type: "ref", target: "Experts" },
				{ name: "ThemeIDs", type: "refs", target: "Themes" },
				{ name: "Benefit", type: "textarea", max: 2000 },
				{ name: "Description", type: "textarea", max: 4000 }
			]
		},
		Loesungen: {
			icon: "sap-icon://puzzle", group: "innovation", label: name,
			columns: ["Name", "Status", "ResponsibleID", "BausteinIDs", "IdeeIDs"],
			fields: [
				{ name: "Name", type: "text", required: true, max: 200 },
				{ name: "Status", type: "enum", values: enums.SolutionStatus, defaultValue: "draft" },
				{ name: "ResponsibleID", type: "ref", target: "Experts" },
				{ name: "BausteinIDs", type: "refs", target: "Loesungsbausteine", required: true },
				{ name: "IdeeIDs", type: "refs", target: "Ideen" },
				{ name: "UsecaseIDs", type: "refs", target: "Usecases" },
				{ name: "Description", type: "textarea", max: 4000 }
			]
		},
		Loesungsbausteine: {
			icon: "sap-icon://tools-opportunity", group: "innovation", label: name,
			columns: ["Name", "Kind", "Version", "ProductIDs", "rel:Loesungen"],
			related: [{ set: "Loesungen", via: "BausteinIDs", inList: true }],
			fields: [
				{ name: "Name", type: "text", required: true, max: 200 },
				{ name: "Kind", type: "enum", values: enums.BausteinKind, defaultValue: "component" },
				{ name: "Version", type: "text", max: 50 },
				{ name: "ResponsibleID", type: "ref", target: "Experts" },
				{ name: "ProductIDs", type: "refs", target: "Products" },
				{ name: "Description", type: "textarea", max: 4000 }
			]
		},
		Users: {
			icon: "sap-icon://key-user-settings", group: "admin", adminOnly: true, label: (e) => e.Username,
			columns: ["Username", "DisplayName", "Email", "Role", "Active"],
			fields: [
				{ name: "Username", type: "text", required: true, max: 64, createOnly: true },
				{ name: "DisplayName", type: "text", max: 200 },
				{ name: "Email", type: "email", max: 254 },
				{ name: "Role", type: "enum", values: enums.Role, defaultValue: "viewer" },
				{ name: "Active", type: "bool", defaultValue: true },
				{ name: "Password", type: "password", requiredOnCreate: true, writeOnly: true }
			]
		}
	};

	const groups = [
		{ id: "people", sets: ["Experts", "Themes", "Referate"] },
		{ id: "products", sets: ["Products", "ProductGroups", "Platforms", "Usecases"] },
		{ id: "projects", sets: ["Projects", "Massnahmen", "Arbeitspakete"] },
		{ id: "innovation", sets: ["Ideen", "Loesungen", "Loesungsbausteine"] },
		{ id: "admin", sets: ["Users"] }
	];

	/** Pages that are not entity lists (start page tiles, help topics). */
	const pages = [
		{ route: "dashboard", icon: "sap-icon://business-objects-experience" },
		{ route: "analysis", icon: "sap-icon://horizontal-bar-chart" },
		{ route: "transfer", icon: "sap-icon://upload-to-cloud", minRole: "viewer" }
	];

	return {
		sets,
		groups,
		pages,
		enums,
		get(setName) { return sets[setName] || null; },
		field(setName, fieldName) { return (sets[setName].fields.find((f) => f.name === fieldName)) || null; },
		/** Entity sets whose labels are needed to display or edit `setName` (incl. related list columns). */
		lookupsFor(setName) {
			const s = sets[setName];
			return [...new Set(s.fields.filter((f) => f.target).map((f) => f.target)
				.concat((s.related || []).filter((r) => r.inList).map((r) => r.set)))];
		},
		/** Ids of `related.set` entries that reference `id` (client-side inverse of ref/refs). */
		referencing(rows, via, id) {
			return rows.filter((r) => (Array.isArray(r[via]) ? r[via].includes(id) : r[via] === id)).map((r) => r.ID);
		},
		/**
		 * Help text of an entity set as HTML for sap.m.FormattedText: description (i18n help_<Set>),
		 * required fields, relations. `text` is the i18n lookup function.
		 */
		helpHtml(setName, text) {
			const s = sets[setName];
			const esc = (x) => String(x).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
			let html = "<p>" + esc(text("help_" + setName)) + "</p>";
			const req = s.fields.filter((f) => f.required).map((f) => {
				const many = f.type === "refs" ? " (" + esc(text(f.exclusive ? "oneOrMoreExclusive" : "oneOrMore")) + ")" : "";
				return "<li>" + esc(text("f_" + f.name)) + many + "</li>";
			});
			if (req.length) html += "<p><strong>" + esc(text("helpRequired")) + "</strong></p><ul>" + req.join("") + "</ul>";
			const refs = s.fields.filter((f) => f.target).map((f) => "<li>" + esc(text("f_" + f.name)) + " → "
				+ esc(text("set_" + f.target)) + " (" + esc(text(f.required ? (f.type === "refs" ? "card1n" : "card11") : (f.type === "refs" ? "card0n" : "card01"))) + ")</li>");
			const inv = (s.related || []).map((r) => "<li>" + esc(text("helpReferencing", [text("set_" + r.set)])) + "</li>");
			if (refs.length || inv.length) html += "<p><strong>" + esc(text("helpRelations")) + "</strong></p><ul>" + refs.concat(inv).join("") + "</ul>";
			return html;
		},

		/** New entity with the declared defaults. */
		blank(setName) {
			const e = {};
			sets[setName].fields.forEach((f) => {
				e[f.name] = f.defaultValue !== undefined ? f.defaultValue : (f.type === "refs" ? [] : (f.type === "ref" || f.type === "date" ? null : ""));
			});
			return e;
		},
		/** Payload for POST/PATCH: only declared, writable fields; "" dates/refs as null. */
		payload(setName, data, isNew) {
			const out = {};
			sets[setName].fields.forEach((f) => {
				if (f.createOnly && !isNew) return;
				let v = data[f.name];
				if (f.type === "password") {
					if (v) out[f.name] = v;
					return;
				}
				if ((f.type === "date" || f.type === "ref") && !v) v = null;
				if (f.type === "number") v = v === "" || v === null || v === undefined ? 0 : parseInt(v, 10);
				if (f.type === "refs") v = Array.isArray(v) ? v : [];
				if (v !== undefined) out[f.name] = v;
			});
			return out;
		},
		/** Client-side check of required fields; returns the names of the missing ones. */
		missing(setName, data, isNew) {
			return sets[setName].fields.filter((f) => {
				const v = data[f.name];
				const required = f.required || (isNew && f.requiredOnCreate);
				return required && (Array.isArray(v) ? v.length === 0 : !v);
			}).map((f) => f.name);
		}
	};
});
