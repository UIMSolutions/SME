/**
 * Generic list + edit dialog for every entity set described in model/entities.js.
 * Rows are loaded via OData (JSON); referenced ids are resolved to labels with lookups
 * of the target sets, which also feed the selection controls of the dialog.
 */
sap.ui.define([
	"uim/sme/controller/BaseController",
	"uim/sme/model/entities",
	"uim/sme/model/formatter",
	"sap/ui/model/json/JSONModel",
	"sap/m/Button",
	"sap/m/CheckBox",
	"sap/m/Column",
	"sap/m/ColumnListItem",
	"sap/m/ComboBox",
	"sap/m/DatePicker",
	"sap/m/Dialog",
	"sap/m/Input",
	"sap/m/Label",
	"sap/m/MessageBox",
	"sap/m/MessageToast",
	"sap/m/MultiComboBox",
	"sap/m/ObjectStatus",
	"sap/m/List",
	"sap/m/StandardListItem",
	"sap/m/Title",
	"sap/m/Popover",
	"sap/m/FormattedText",
	"sap/m/VBox",
	"sap/m/Select",
	"sap/m/Text",
	"sap/m/TextArea",
	"sap/ui/core/Item",
	"sap/ui/layout/form/SimpleForm"
], function (BaseController, entities, formatter, JSONModel, Button, CheckBox, Column, ColumnListItem, ComboBox,
	DatePicker, Dialog, Input, Label, MessageBox, MessageToast, MultiComboBox, ObjectStatus, List, StandardListItem,
	Title, Popover, FormattedText, VBox, Select, Text, TextArea, Item, SimpleForm) {
	"use strict";

	return BaseController.extend("uim.sme.controller.List", {
		onInit() {
			this.getView().setModel(new JSONModel({ set: "", title: "", rows: [], visible: [], query: "", busy: false, lookups: {} }), "list");
			this.getRouter().getRoute("list").attachPatternMatched(this._onMatched, this);
		},

		_model() { return this.getView().getModel("list"); },
		_cfg() { return entities.get(this._model().getProperty("/set")); },

		async _onMatched(e) {
			const args = e.getParameter("arguments");
			const set = args.entity;
			const query = args["?query"] || {};
			const cfg = entities.get(set);
			await this.getOwnerComponent().ready;
			const session = this.getSession().getModel();
			if (!cfg || (cfg.adminOnly && !session.getProperty("/isAdmin"))) {
				this.getRouter().navTo("home", {}, true);
				return;
			}
			const m = this._model();
			const title = this.text("set_" + set);
			const sameSet = m.getProperty("/set") === set && m.getProperty("/rows").length > 0;
			if (!sameSet) {
				m.setData({ set, title, rows: [], visible: [], query: query.q || "", busy: true, lookups: {} });
				this._buildTable(set, cfg);
			} else if (query.q !== undefined) {
				m.setProperty("/query", query.q);
			}
			this.getOwnerComponent().getModel("appView").setProperty("/title", title);
			if (!sameSet) await this._load();
			else this.onSearch();
			// deep link from search results / related lists: open the entry
			if (query.id) {
				const row = m.getProperty("/rows").find((r) => r._raw.ID === query.id);
				if (row) this._openDialog(JSON.parse(JSON.stringify(row._raw)), false);
				else MessageToast.show(this.text("entryNotFound"));
			}
		},

		onRefresh() { this._load(); },

		async _load() {
			const m = this._model();
			const set = m.getProperty("/set");
			m.setProperty("/busy", true);
			try {
				const lookups = {};
				await Promise.all(entities.lookupsFor(set).map(async (target) => {
					const r = await this.api("GET", target);
					const label = entities.get(target).label;
					const items = r.value.map((x) => ({ key: x.ID, text: label(x) }))
						.sort((a, b) => a.text.localeCompare(b.text));
					lookups[target] = { items, rows: r.value, map: Object.fromEntries(items.map((i) => [i.key, i.text])) };
				}));
				const r = await this.api("GET", set);
				m.setProperty("/lookups", lookups);
				m.setProperty("/rows", r.value.map((row) => this._display(row, lookups)));
				this.onSearch();
			} catch (e) {
				/* error already shown */
			} finally {
				m.setProperty("/busy", false);
			}
		},

		/** Adds display columns _c<i> (and _s<i> states) to a row. */
		_display(row, lookups) {
			const cfg = this._cfg();
			const out = { _raw: row };
			cfg.columns.forEach((name, i) => {
				if (name.startsWith("rel:")) { // entries of another set that reference this row
					const rel = cfg.related.find((r) => r.set === name.slice(4));
					const lk = lookups[rel.set] || { rows: [], map: {} };
					out["_c" + i] = formatter.refs(entities.referencing(lk.rows, rel.via, row.ID), lk.map);
					return;
				}
				const f = entities.field(this._model().getProperty("/set"), name) || { type: "text" };
				const v = row[name];
				let s;
				if (f.type === "ref" || f.type === "refs") s = formatter.refs(v, (lookups[f.target] || {}).map);
				else if (f.type === "enum") { s = v ? this.text("enum_" + v) : ""; out["_s" + i] = formatter.statusState(v); }
				else if (f.type === "date") s = formatter.date(v);
				else if (f.type === "bool") s = this.text(v ? "yes" : "no");
				else s = v == null ? "" : String(v);
				out["_c" + i] = s;
			});
			return out;
		},

		_buildTable(set, cfg) {
			const table = this.byId("table");
			table.destroyColumns();
			table.unbindItems();
			const cells = [];
			cfg.columns.forEach((name, i) => {
				const isRel = name.startsWith("rel:");
				const f = isRel ? { type: "refs" } : (entities.field(set, name) || { type: "text" });
				table.addColumn(new Column({
					header: new Text({ text: isRel ? this.text("set_" + name.slice(4)) : this.text("f_" + name) }),
					minScreenWidth: i < 2 ? "" : "Tablet",
					demandPopin: i >= 2
				}));
				cells.push(f.type === "enum"
					? new ObjectStatus({ text: "{list>_c" + i + "}", state: "{list>_s" + i + "}" })
					: new Text({ text: "{list>_c" + i + "}", wrapping: f.type !== "refs" ? false : true, maxLines: 2 }));
			});
			table.bindItems({
				path: "list>/visible",
				template: new ColumnListItem({ type: "Active", press: this.onEdit.bind(this), cells })
			});
		},

		onSearch() {
			const m = this._model();
			const q = (m.getProperty("/query") || "").toLowerCase().trim();
			const rows = m.getProperty("/rows");
			m.setProperty("/visible", !q ? rows : rows.filter((r) =>
				Object.keys(r).some((k) => k.startsWith("_c") && r[k].toLowerCase().includes(q))));
		},

		onCreate() {
			this._openDialog(entities.blank(this._model().getProperty("/set")), true);
		},

		onEdit(e) {
			const raw = e.getSource().getBindingContext("list").getProperty("_raw");
			this._openDialog(JSON.parse(JSON.stringify(raw)), false);
		},

		onDelete(e) {
			const item = e.getParameter("listItem");
			const raw = item.getBindingContext("list").getProperty("_raw");
			const set = this._model().getProperty("/set");
			const label = entities.get(set).label(raw);
			MessageBox.confirm(this.text("confirmDelete", [label]), {
				emphasizedAction: MessageBox.Action.OK,
				onClose: async (action) => {
					if (action !== MessageBox.Action.OK) return;
					try {
						await this.api("DELETE", `${set}('${encodeURIComponent(raw.ID)}')`);
						MessageToast.show(this.text("deleted", [label]));
						this._load();
					} catch (err) { /* shown */ }
				}
			});
		},

		// ---------------------------------------------------------------- edit dialog

		_openDialog(data, isNew) {
			const set = this._model().getProperty("/set");
			const cfg = entities.get(set);
			const readOnly = !this.getSession().getModel().getProperty("/canWrite");
			const edit = new JSONModel({ data, isNew, readOnly, message: "", related: {} });
			const controls = {};
			const form = new SimpleForm({ editable: !readOnly, layout: "ResponsiveGridLayout", labelSpanM: 4, labelSpanL: 4 });

			cfg.fields.forEach((f) => {
				if (f.writeOnly && readOnly) return;
				const required = f.required || (isNew && f.requiredOnCreate);
				form.addContent(new Label({ text: this.text("f_" + f.name), required: required && !readOnly }));
				const c = this._control(f, set, isNew, readOnly);
				controls[f.name] = c;
				form.addContent(c);
			});
			if (!isNew) {
				form.addContent(new Label({ text: this.text("f_ModifiedAt") }));
				form.addContent(new Text({ text: formatter.dateTime(data.ModifiedAt) + (data.ModifiedBy ? " · " + data.ModifiedBy : "") }));
			}

			const content = [form];
			if (!isNew) (cfg.related || []).forEach((rel) => content.push(this._relatedSection(rel, set, data, edit)));

			const dialog = new Dialog({
				title: isNew ? this.text("createTitle", [this.text("one_" + set)]) : cfg.label(data),
				contentWidth: "36rem",
				resizable: true,
				draggable: true,
				content,
				beginButton: readOnly ? undefined : new Button({
					text: this.text("save"), type: "Emphasized", press: () => this._save(dialog, edit, controls)
				}),
				endButton: new Button({ text: this.text(readOnly ? "close" : "cancel"), press: () => dialog.close() }),
				afterClose: () => dialog.destroy()
			});
			dialog.setModel(edit, "edit");
			dialog.setModel(this._model(), "list");
			this.getView().addDependent(dialog);
			dialog.open();
		},

		/**
		 * Read-only list of the entries of `rel.set` that reference this entry, e.g. the products of a
		 * product group. Loaded via the OData navigation <Set>('<id>')/<Related>.
		 */
		_relatedSection(rel, set, data, edit) {
			const path = "/related/" + rel.set;
			edit.setProperty(path, { busy: true, items: [] });
			const target = entities.get(rel.set);
			const list = new List({
				busy: "{edit>" + path + "/busy}",
				noDataText: this.text("noRelated"),
				items: {
					path: "edit>" + path + "/items",
					template: new StandardListItem({
						title: "{edit>label}", icon: target.icon, type: "Navigation",
						press: (e) => {
							const id = e.getSource().getBindingContext("edit").getProperty("ID");
							e.getSource().getParent().getParent().getParent().close();
							this.getRouter().navTo("list", { entity: rel.set, "?query": { id } });
						}
					}),
					templateShareable: false
				}
			}).addStyleClass("sapUiTinyMarginTop");
			const title = new Title({ text: this.text("set_" + rel.set) + " (…)", level: "H3" });
			this.api("GET", `${set}('${encodeURIComponent(data.ID)}')/${rel.set}`, null, true).then((r) => {
				const items = r.value.map((x) => ({ ID: x.ID, label: target.label(x) }))
					.sort((a, b) => a.label.localeCompare(b.label));
				edit.setProperty(path, { busy: false, items });
				title.setText(this.text("set_" + rel.set) + " (" + items.length + ")");
			}).catch(() => edit.setProperty(path + "/busy", false));
			return new VBox({ items: [title, list] }).addStyleClass("sapUiSmallMarginBeginEnd sapUiSmallMarginBottom");
		},

		/** Context help for the current entity set. */
		onHelp(e) {
			const set = this._model().getProperty("/set");
			if (!this._helpPopover) {
				this._helpPopover = new Popover({
					placement: "Bottom", contentWidth: "26rem",
					content: [new FormattedText({ htmlText: "{helpPop>/html}" }).addStyleClass("sapUiSmallMargin")],
					footer: undefined,
					endButton: new Button({ text: this.text("moreHelp"), type: "Transparent",
						press: () => { this._helpPopover.close(); this.getRouter().navTo("help", { "?query": { topic: this._model().getProperty("/set") } }); } })
				});
				this._helpPopover.setModel(new JSONModel({}), "helpPop");
				this.getView().addDependent(this._helpPopover);
			}
			this._helpPopover.setTitle(this.text("set_" + set));
			this._helpPopover.getModel("helpPop").setProperty("/html", entities.helpHtml(set, this.text.bind(this)));
			this._helpPopover.openBy(e.getSource());
		},

		_control(f, set, isNew, readOnly) {
			const path = "edit>/data/" + f.name;
			const editable = !readOnly && !(f.createOnly && !isNew);
			switch (f.type) {
				case "textarea":
					return new TextArea({ value: "{" + path + "}", rows: 3, growing: true, maxLength: f.max || 0, editable, width: "100%" });
				case "date":
					return new DatePicker({ value: "{" + path + "}", valueFormat: "yyyy-MM-dd", editable });
				case "bool":
					return new CheckBox({ selected: "{" + path + "}", editable });
				case "enum":
					return new Select({
						selectedKey: "{" + path + "}", editable, width: "100%",
						items: f.values.map((v) => new Item({ key: v, text: this.text("enum_" + v) }))
					});
				case "ref":
					return new ComboBox({
						selectedKey: "{" + path + "}", editable, width: "100%", showClearIcon: !f.required,
						items: { path: "list>/lookups/" + f.target + "/items", template: new Item({ key: "{list>key}", text: "{list>text}" }), templateShareable: false }
					});
				case "refs":
					return new MultiComboBox({
						selectedKeys: "{" + path + "}", editable, width: "100%", showSelectAll: true,
						items: { path: "list>/lookups/" + f.target + "/items", template: new Item({ key: "{list>key}", text: "{list>text}" }), templateShareable: false }
					});
				case "number":
					return new Input({ value: "{" + path + "}", type: "Number", editable, width: "8rem" });
				case "password":
					return new Input({ value: "{" + path + "}", type: "Password", editable,
						placeholder: isNew ? "" : this.text("passwordUnchanged") });
				default:
					return new Input({ value: "{" + path + "}", maxLength: f.max || 0, editable,
						type: f.type === "email" ? "Email" : "Text" });
			}
		},

		async _save(dialog, edit, controls) {
			const set = this._model().getProperty("/set");
			const { data, isNew } = edit.getData();
			Object.values(controls).forEach((c) => c.setValueState && c.setValueState("None"));
			const missing = entities.missing(set, data, isNew);
			if (missing.length) {
				missing.forEach((n) => controls[n].setValueState && controls[n].setValueState("Error"));
				MessageToast.show(this.text("fillRequired"));
				return;
			}
			dialog.setBusy(true);
			try {
				const body = entities.payload(set, data, isNew);
				if (isNew) await this.api("POST", set, body, true);
				else await this.api("PATCH", `${set}('${encodeURIComponent(data.ID)}')`, body, true);
				dialog.close();
				MessageToast.show(this.text("saved"));
				this._load();
			} catch (err) {
				const c = err.target && controls[err.target];
				if (c && c.setValueState) {
					c.setValueState("Error");
					c.setValueStateText && c.setValueStateText(err.message);
				}
				if (err.status !== 401) MessageBox.error(err.message || this.text("networkError"));
			} finally {
				dialog.setBusy(false);
			}
		}
	});
});
