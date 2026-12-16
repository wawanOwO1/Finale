# OpenGame SDK (vendored)

`opengame-global.js` and its notice, unchanged, from the npm package `@opengamehq/sdk` **0.5.1** (Apache-2.0, https://github.com/opengamehq/opengame).
OpenGame adds no SDK to a build without threads, so the Web build has to ship this copy (docs.opengame.io/engines/services).
`tools/export_web.ps1` puts both files next to `index.html`; the Web preset's `html/head_include` loads the script.
To update: replace both files with the ones in the new package's `dist/`.
