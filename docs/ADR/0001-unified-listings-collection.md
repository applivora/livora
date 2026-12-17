# ADR 0001: Migration to Unified Listings Collection

- **Status**: Accepted
- **Date**: 2026-07-15
- **Deciders**: Core Engineering Team

---

## Context & Problem Statement
Previously, the Livora data model stored property listings, hostels, student services, and roommate searches in separate Firestore collections (`/properties`, `/hostels`, `/services`, `/flatmates`).
This fragmented architecture created several challenges:
1. Cross-category search required 4 parallel database queries on every homepage load.
2. Composite index maintenance became prohibitive and costly.
3. Pre-aggregated bundle generation was slow and inefficient.

---

## Options Considered
1. **Option 1**: Maintain separate collections and perform client-side aggregation.
2. **Option 2**: Maintain separate collections and use Algolia / ElasticSearch external indexer.
3. **Option 3**: Consolidate all 4 listing categories into a single, unified `/listings` collection with a `type` discriminator field and flexible `typeData` payload.

---

## Decision Outcome
Chosen Option: **Option 3 (Unified `/listings` Collection)**.

### Rationale
- **Query Efficiency**: Single collection allows simple filtered queries (`where('type', '==', category)`) and global pagination.
- **Cost Reduction**: Replaces 4 distinct Firestore reads per page view with 1 query.
- **Bundle Friendly**: Enables `generateHomepageBundle` scheduled function to aggregate top listings across all categories in a single database pass.

---

## Consequences
- **Positive**: Simplified security rules in `firestore.rules`, faster search latency, 60%+ lower Firestore read costs.
- **Tradeoffs**: Requires rigid type checking inside `ListingModel.fromMap()` to parse category-specific fields inside `typeData`.
