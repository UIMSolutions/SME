# SME backend

D / vibe.d 0.10.5 / uim-framework 26.11.2, hexagonal (Clean) Architecture under `source/uim/sme/`.
Overview, configuration and API: [../README.md](../README.md) · models: [../uml.md](../uml.md).

```bash
dub run                       # http://localhost:8080 (serves ../frontend too)
dub test                      # unit + integration tests
dub build -b release --compiler=ldc2
```

Adding an entity: annotated struct in `domain/entities/`, add it to `CatalogEntities` and to
`application/services/demodata.d: Catalog` - repository, use case, OData entity set and `$metadata`
are derived from it. Then describe it in `frontend/model/entities.js` and add i18n texts.
