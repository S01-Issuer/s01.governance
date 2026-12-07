# s01.governance

S01 governance pins and the policy over them. Nothing product-specific, no
deploy or migration machinery.

- Generic Safe checks belong to rain-deploy's `LibSafe`; this repo supplies
  S01's values only.
- Tests are local-EVM only. Never add tests that fork a live chain: live state
  is checked by the dashboard, not CI.
- Pragma `^0.8.25` in `src/`, `=0.8.25` in `test/`.
