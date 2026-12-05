# Reviewed overrides

Each JSON file holds vendor decisions the sources can't make on their own: `vendorItems`
entries say whether a reagent's vendor price may be used (`vendorSold`, and `factions` when
it's `true`), each with a `reason` and the `evidence` it rests on. `tools/build.py` applies
them after the source rules.
