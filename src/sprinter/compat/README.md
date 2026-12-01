# Sprinter compatibility layer

The upstream 1.4 merge updates the shared Spectrum and desktop sources to
`5059e58177df307af3988eab2a4bb8768ca0d243`. The Sprinter port still uses the
banked ABI it had before the merge. The files in this directory are the
subset of that implementation whose sources or headers differ from 1.4.
They include the existing Sprinter recovery and name-exchange changes.

The Sprinter compile recipes include this directory before `src`. They
reference local copies for changed translation units and use the shared
tree for identical dependencies. The Spectrum, Next and Qt build recipes
use the upstream tree. Sprinter's control, renderer, packaging and
emulator tools keep their usual entry points.

To retire a compatibility file, switch its Sprinter consumers to the
upstream API and run `make sprinter-check` and the relevant MAME scenarios.
