# Local catalog snapshots

`exercises.json`: 318 published exercises from the project's public
`https://gymaipro.ir/wp-json/gymai/v3/exercises` feed (4 complete pages).

`foods.json`: 151 published foods from
`https://gymaipro.ir/wp-json/wp/v2/foods` (2 complete pages). Nutrition metadata
is preserved, with the repository's food metadata as fallback.

Captured on 2026-11-03/04. Original integer IDs, names, media URLs, classifications,
instructions and nutrition values are preserved. No user records or credentials.
The bootstrap reads these files offline, validates identity collisions, and upserts
only catalog content plus the reserved system trainer. It never imports admins,
balances, subscriptions or fabricated review counts.

`backend/scripts/prepare-catalog-snapshot.cjs` reproduces normalization from complete
public response files in `backend/.local/`. It validates counts and duplicate IDs
before writing snapshots. It makes no network requests. The source domain had an
expired TLS certificate during capture; application TLS settings were not changed.
