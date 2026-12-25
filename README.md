# Rabbit Ears for Roku
The Roku app for [Rabbit Ears](https://github.com/rabbitears-media/server),
a self-hosted open-source media server. It is for anyone who runs a Rabbit
Ears server or is invited to one.

------------------------------------------------------------------------
## How It Works
- A BrightScript and SceneGraph app. `make build` validates it with `bsc`
  and zips the sources as written into `build/rabbit-ears.zip`, with the
  commit count stamped as the manifest's `build_version`.
- The splash screens, brand art and focus shapes are drawn by
  `scripts/images.mjs` at build time; no image is stored. Icons are Lucide,
  rasterized the same way from `scripts/lucide-icons.json`, which pins the
  `lucide-static` version; add a name there to use `lucide-<name>.png`.
  `name:filled` draws its closed shapes solid as `lucide-<name>-filled.png`,
  `:mirrored` flips it left to right, `:wedge-N` lays over its circle the
  filled wedge a watch step of N leaves, and `name@64` draws it 64 pixels
  square instead of 52 (an icon at several sizes carries each in its file
  name). `make lint` fails on a `lucide-*.png` the list lacks, and on a
  listed icon nothing uses.
- Credits lists the open-source software the package ships, generated at
  build from `third-party.json` and each component's license text into
  `open-source.json`, which `make build` zips beside `manifest`. A test
  fails when the package ships a dependency, a vendored file or a file
  naming its own license that the list lacks.
- The app talks only to a Rabbit Ears server, through that server's REST
  API. `openapi.yaml` is the server's spec at the release the app is built
  against, and a test fails when the app calls an operation the spec lacks.
  `make spec VERSION=<server version>` replaces it with another release's,
  along with `tests/possessive.json`, the server's cases for the possessive
  of a name, which `possessive()` and every other client follow; a release
  older than those cases keeps the copy there is.
- `make run` sideloads the package to a Roku in developer mode.
- `make screenshots` refreshes the store screenshots in `screenshots/tv/`
  on that Roku, signed in to a demo server through a build that keeps its
  own registry section, so a store install's sign-in stays untouched. The run
  fails on a screen it does not expect, so it doubles as an end-to-end check;
  `docs/manual-checks.md` lists what a person still judges. The store takes
  six 1920x1080 shots; the set skips `02` (movie details, which Watch
  Together's shot already shows) and keeps the numbering the other clients'
  sets share.
- The version is `M.m.N`: `major_version` and `minor_version` from
  `manifest`, which only the owner raises, and the commit count on `main`.
- `make deploy` tags `origin/main` `v<version>` once CI is green there.
  The tag's release job signs the package on the developer-mode Roku that
  holds the signing key and attaches it to the tag's GitHub release as
  `rabbit-ears-roku-v<version>.pkg`.

Limitations: the signed package is uploaded to the Roku Developer Dashboard
by hand, and the release job needs a runner on that Roku's network.

------------------------------------------------------------------------
## Requirements
- Node LTS, `make` and `zip`.
- `make run`: a Roku in developer mode, as `ROKU_HOST` and `ROKU_PASSWORD`.
  In `.env.roku.local`, `IP` is `ROKU_HOST` and `PW` is the developer
  password for `ROKU_PASSWORD`; `PASSWORD` is not the developer password.
- `make screenshots`: that Roku, `ffmpeg`, `jq` and `xmllint`, and
  `.envrc.local` from `.envrc.local.sample`, loaded by direnv.
- `make deps` installs the rest.

------------------------------------------------------------------------
*End of README*
