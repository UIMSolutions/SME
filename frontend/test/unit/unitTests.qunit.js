sap.ui.define([
	"uim/sme/model/formatter",
	"uim/sme/model/entities",
	"uim/sme/model/session",
	"uim/sme/model/download"
], function (formatter, entities, Session, download) {
	"use strict";

	QUnit.module("formatter");

	QUnit.test("refs resolves ids to labels", function (assert) {
		const map = { a: "Cloud", b: "AI" };
		assert.strictEqual(formatter.refs(["a", "b"], map), "Cloud, AI");
		assert.strictEqual(formatter.refs("a", map), "Cloud");
		assert.strictEqual(formatter.refs(null, map), "");
		assert.strictEqual(formatter.refs(["x"], map), "x", "unknown ids are shown as is");
	});

	QUnit.test("initials and states", function (assert) {
		assert.strictEqual(formatter.initials("Ada Lovelace"), "AL");
		assert.strictEqual(formatter.initials(""), "?");
		assert.strictEqual(formatter.statusState("done"), "Success");
		assert.strictEqual(formatter.statusState("unknown"), "None");
	});

	QUnit.module("entity configuration");

	QUnit.test("cardinalities are declared as required", function (assert) {
		assert.ok(entities.field("Experts", "ThemeIDs").required, "an expert cares about one or more themes");
		assert.ok(entities.field("Usecases", "ProductIDs").required, "a use case requires one or more products");
		assert.ok(entities.field("Products", "ProductGroupID").required, "a product is part of a product group");
		assert.ok(entities.field("Products", "PlatformIDs").required, "a product runs on one or more platforms");
	});

	QUnit.test("lookups, blank entity and payload", function (assert) {
		assert.deepEqual(entities.lookupsFor("Products").sort(), ["Platforms", "ProductGroups"]);
		const p = entities.blank("Products");
		assert.deepEqual(p.PlatformIDs, []);
		assert.strictEqual(p.ProductGroupID, null);
		assert.deepEqual(entities.missing("Products", p, true).sort(), ["Name", "PlatformIDs", "ProductGroupID"]);
		const body = entities.payload("Projects", { Name: "X", StartDate: "", ID: "ignored", Status: "active" }, false);
		assert.strictEqual(body.StartDate, null, "empty dates are sent as null");
		assert.notOk("ID" in body, "system fields are not sent");
	});

	QUnit.test("users: password only on create, username not changeable", function (assert) {
		assert.deepEqual(entities.missing("Users", { Username: "a", Password: "" }, true), ["Password"]);
		assert.deepEqual(entities.missing("Users", { Username: "a", Password: "" }, false), []);
		const patch = entities.payload("Users", { Username: "a", Password: "", Role: "editor", Active: true }, false);
		assert.notOk("Username" in patch);
		assert.notOk("Password" in patch);
	});

	QUnit.test("project hierarchy and responsibles", function (assert) {
		assert.ok(entities.field("Projects", "MassnahmeIDs").required && entities.field("Projects", "MassnahmeIDs").exclusive);
		assert.ok(entities.field("Massnahmen", "ArbeitspaketIDs").required && entities.field("Massnahmen", "ArbeitspaketIDs").exclusive);
		assert.ok(entities.field("Massnahmen", "UsecaseIDs").required, "a measure covers one or more use cases");
		["Projects", "Massnahmen", "Arbeitspakete"].forEach((s) =>
			assert.ok(entities.field(s, "ResponsibleID").required, s + " has a responsible"));
		assert.ok(entities.field("Loesungen", "BausteinIDs").required, "a solution has building blocks");
		const body = entities.payload("Arbeitspakete", { Title: "x", EffortDays: "12", ResponsibleID: "e" }, true);
		assert.strictEqual(body.EffortDays, 12, "numbers are sent as integers");
		assert.strictEqual(entities.payload("Arbeitspakete", { Title: "x", EffortDays: "" }, true).EffortDays, 0);
	});

	QUnit.test("related entries (inverse relations)", function (assert) {
		assert.ok(entities.lookupsFor("ProductGroups").includes("Products"), "a product group loads its products");
		const products = [
			{ ID: "p1", ProductGroupID: "g1", PlatformIDs: ["l"] },
			{ ID: "p2", ProductGroupID: "g2", PlatformIDs: ["l", "w"] },
			{ ID: "p3", ProductGroupID: "g1", PlatformIDs: ["w"] }
		];
		assert.deepEqual(entities.referencing(products, "ProductGroupID", "g1"), ["p1", "p3"]);
		assert.deepEqual(entities.referencing(products, "PlatformIDs", "w"), ["p2", "p3"]);
		assert.ok(entities.get("ProductGroups").columns.includes("rel:Products"));
	});

	QUnit.test("help text is generated from the configuration", function (assert) {
		const text = (k, a) => k + (a ? "(" + a.join(",") + ")" : "");
		const html = entities.helpHtml("Products", text);
		assert.ok(html.includes("help_Products"));
		assert.ok(html.includes("f_PlatformIDs (oneOrMore)"), "cardinality 1..n is explained");
		assert.ok(html.includes("helpReferencing(set_Usecases)"), "inverse relation is listed");
		assert.notOk(entities.helpHtml("Themes", () => "<b>").includes("<b>"), "texts are escaped");
	});

	QUnit.test("CSV download escapes cells", function (assert) {
		const csv = download.toCsv(["A", "B"], [["x;y", 'say "hi"'], ["=SUM(1)", 3]]);
		assert.ok(csv.startsWith("\uFEFFA;B\r\n"));
		assert.ok(csv.includes('"x;y";"say ""hi"""'));
		assert.ok(csv.includes("'=SUM(1);3"), "formulas are neutralised");
	});

	// ---- session ----
	function b64url(obj) {
		return btoa(unescape(encodeURIComponent(JSON.stringify(obj))))
			.replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
	}
	function jwt(claims) {
		return b64url({ alg: "HS256", typ: "JWT" }) + "." + b64url(claims) + ".sig";
	}
	function response(status, body) {
		return Promise.resolve(new Response(body === undefined ? null : JSON.stringify(body),
			{ status, headers: { "Content-Type": "application/json" } }));
	}
	function memoryStorage() {
		const m = {};
		return { getItem: (k) => (k in m ? m[k] : null), setItem: (k, v) => { m[k] = v; }, removeItem: (k) => { delete m[k]; } };
	}
	const now = () => Math.floor(Date.now() / 1000);
	const user = { ID: "u1", Username: "alice", DisplayName: "Älice", Role: "editor" };

	QUnit.module("session");

	QUnit.test("decodeJwt reads UTF-8 claims and rejects garbage", function (assert) {
		assert.strictEqual(Session.decodeJwt(jwt({ name: "Älice" })).name, "Älice");
		assert.strictEqual(Session.decodeJwt("nonsense"), null);
	});

	QUnit.test("login stores the token, sends it as bearer and sets role flags", async function (assert) {
		const token = jwt({ sub: "u1", iat: now(), exp: now() + 3600 });
		const calls = [];
		const storage = memoryStorage();
		const session = new Session({
			storage,
			fetch: (url, init) => {
				calls.push({ url, init });
				if (url.endsWith("auth/login")) return response(200, { access_token: token, user, authMethod: "local" });
				return response(200, { value: [] });
			}
		});
		await session.login("alice", "secret-secret");
		assert.ok(session.isAuthenticated());
		assert.strictEqual(storage.getItem("sme.token"), token);
		assert.ok(session.getModel().getProperty("/canWrite"));
		assert.notOk(session.getModel().getProperty("/isAdmin"));
		await session.api("GET", "Experts");
		assert.strictEqual(calls[1].url, "odata/v4/sme/Experts");
		assert.strictEqual(calls[1].init.headers.Authorization, "Bearer " + token);
		session.destroy();
	});

	QUnit.test("a 401 response ends the session", async function (assert) {
		const token = jwt({ sub: "u1", iat: now(), exp: now() + 3600 });
		let expired = "";
		const session = new Session({
			storage: memoryStorage(),
			onExpired: (reason) => { expired = reason; },
			fetch: (url) => url.endsWith("auth/login")
				? response(200, { access_token: token, user }) : response(401, { error: { message: "expired" } })
		});
		await session.login("alice", "pw");
		await session.api("GET", "Experts");
		assert.notOk(session.isAuthenticated());
		assert.strictEqual(expired, "sessionExpired");
		session.destroy();
	});

	QUnit.test("failed login rejects with the HTTP status", async function (assert) {
		const session = new Session({
			storage: memoryStorage(),
			fetch: () => response(401, { error: { message: "Invalid username or password" } })
		});
		await session.login("alice", "wrong").then(() => assert.ok(false), (e) => assert.strictEqual(e.status, 401));
		session.destroy();
	});
});
