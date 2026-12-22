# Bundled tools

These files were copied from the `Master` directory of `purpleSLIVER.app` so the package no longer needs the app to be installed.

| Path | Purpose |
|---|---|
| `newipwndfu/` | The A5-capable `ipwndfu` fork (`./ipwndfu -l` loads an unpacked iBSS) plus its Python modules and `libusbfinder` libusb bottles. |
| `irecovery2` | Recovery-shell tool; our script uses `-f` for iBEC and `/send` to send the diag. |

`newipwndfu` requires Python 2.7 at `/usr/local/bin/python`. On the machine where `purpleSLIVER.app` already booted the iPad mini 1, that Python and the libusb environment are already installed.

The `newipwndfu` directory still contains a few raw iBSS files and downgrade bundles from the original app. They are not used by `run_n78_purple.sh`; the script explicitly passes `iBSS.n78ap.patched` from the package root.

These tools are third-party components and are not covered by the repository's MIT license; they remain under their own licenses. See `../NOTICE.md`.
