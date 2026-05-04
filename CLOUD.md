# Cloud Execution Guide

This repository includes cloud-friendly startup scripts for deterministic bootstrapping.

## Files

- `setup.sh`: dependency bootstrap with retries and lockfile-change detection.
- `.cloud/start.sh`: default cloud entrypoint that runs setup then launches Expo web.

## Recommended startup command

```bash
./.cloud/start.sh
```

## Behavior

1. Validates `node`/`npm` exist.
2. Uses `npm ci` when `package-lock.json` exists.
3. Retries install up to 3 times for transient network failures.
4. Caches lockfile hash under `.cache/bootstrap/` and skips reinstall when unchanged and `node_modules` already exists.

## Notes

- If you intentionally change dependencies, update `package-lock.json`; the next startup will reinstall automatically.
- To force a clean reinstall:

```bash
rm -rf node_modules .cache/bootstrap
./setup.sh
```
