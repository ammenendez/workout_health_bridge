# Bundled dependency notice

This repository includes selected source files of **health 13.3.2**, published by carp.dk:
https://pub.dev/packages/health/versions/13.3.2
Upstream: https://github.com/carp-dk/carp-health-flutter
Copyright 2020 Technical University of Denmark (DTU), MIT license.
The original license is preserved verbatim at health/LICENSE.

This is a modified local copy, not a claim of upstream approval. Changes remove logging
and host-device identifier lookups, separate Android session/metric reads, preserve origin,
surface read failures, preserve fractional iOS totals, and add running-speed/cadence/ascent
mappings. See health.patch for every change and UPSTREAM.json for provenance and hashes.

The upstream README/CHANGELOG describe upstream behavior and are retained for attribution
and context. Bridge documentation takes precedence for this modified read-only integration.
No changes were made to the global pub cache. The fork remains a local path dependency;
see ../docs/releasing.md for the publication limitation.
