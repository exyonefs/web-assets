# web-assets

Browser assets for [Exyone's Blog](https://github.com/exyonefs/exyonefs.github.io),
published through the [jsDelivr GitHub CDN](https://www.jsdelivr.com/github).
This is an independent repository: the blog consumes the built files over HTTPS
and carries no front-end toolchain.

## Layout

```text
src/
└── jekyll-enhance/   # the one front-end project; new projects get a sibling dir
    ├── main.ts       # bundle entry
    ├── styles.css    # standalone stylesheet
    └── ...           # modules
dist/
├── js/               # committed build output, served by jsDelivr
└── css/              # ditto
scripts/              # local release helper
.github/workflows/    # GitHub Actions release pipeline
```

The host page links the stylesheet and loads the bundle:

```html
<link rel="stylesheet" href="https://cdn.jsdelivr.net/gh/exyonefs/web-assets@v1.0.0/dist/css/jekyll-enhance.min.css">
<script defer src="https://cdn.jsdelivr.net/gh/exyonefs/web-assets@v1.0.0/dist/js/jekyll-enhance.min.js"></script>
```

## Develop

```bash
npm install
npm run typecheck
npm run build     # writes dist/js/ and dist/css/
npm run watch     # rebuilds the JS bundle on change
```

## Publish

Preferred path: run the **Release** workflow manually in GitHub Actions. It
type-checks, builds, commits `dist/`, pushes a `v<version>` tag and creates a
GitHub Release, then prints both jsDelivr URLs in the run summary.

Local equivalent:

```bash
bash scripts/distribute.sh            # build, commit, tag and push
bash scripts/distribute.sh --dry-run  # build and validate only
```

The version comes from `package.json` unless `--tag` (local) or the workflow's
`version` input overrides it. jsDelivr caches by tag, so bump the version for
each release and update the blog's `web_assets` URLs to pick it up.

## License

BSD 2-Clause, same as the blog repository.
