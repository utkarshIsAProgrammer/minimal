# qa/ — Quality artifacts

- `bugs/<id>.md` — one bug report per failure (use `LOG_TEMPLATE.md`).
- `LOG_TEMPLATE.md` — template for bug reports.
- `status.json` — machine-readable counts.

Rules:
- One bug report per failure.
- A bug report is tied to one TEST_MATRIX row.
- Do not delete a bug report until the row is PASS.