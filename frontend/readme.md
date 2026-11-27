# SME frontend

OpenUI5 1.136, theme `sap_fiori_3`, namespace `uim.sme`. Routes: `login`, `home` (tiles with counts),
`manage/{entity}` (generic table + edit dialog driven by `model/entities.js`). `model/session.js`
holds the JWT, renews it and adds it to every request.

```bash
npm install
npm start      # ui5 serve on :8081, /odata proxied to the backend on :8080
npm test       # QUnit + OPA5
```
