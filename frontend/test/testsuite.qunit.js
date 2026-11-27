sap.ui.define(function () {
	"use strict";

	return {
		name: "QUnit test suite for uim.sme",
		defaults: {
			page: "ui5://test-resources/uim/sme/Test.qunit.html?testsuite={suite}&test={name}",
			qunit: { version: 2 },
			sinon: { version: 4 },
			ui5: { theme: "sap_fiori_3", compatVersion: "edge", async: true, resourceroots: { "uim.sme": "../" } },
			loader: { paths: { "uim/sme": "../" } }
		},
		tests: {
			"unit/unitTests": { title: "Unit tests (formatter, entity config, session/JWT)" },
			"integration/opaTests": { title: "OPA journey (login page)" }
		}
	};
});
