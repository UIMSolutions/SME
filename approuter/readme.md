# SME approuter

Single entry point on SAP BTP / Cloud Foundry: XSUAA login, CSRF protection, the static OpenUI5 app
(`resources/`, filled by the MTA build from `../frontend`) and forwarding of `/odata/*` to the
`sme-backend` destination with the user's JWT (`forwardAuthToken`).

```bash
npm install
# fill default-env.json with the xsuaa service key (never commit it - it is in .gitignore)
npm start        # http://localhost:5000, backend on :8080 started with SME_AUTH_MODE=hybrid
```

Locally the backend needs the same XSUAA verification key, e.g.
`SME_XSUAA_XSAPPNAME=... SME_XSUAA_VERIFICATION_KEY="$(cat key.pem)" SME_AUTH_MODE=hybrid dub run`.

Role collections `SME_Viewer`, `SME_Editor`, `SME_Admin` map to the SME roles viewer, editor, admin.
XSUAA users need no local account.
