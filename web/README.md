# bookrot website

A small Next.js (App Router) site that hosts bookrot's public legal pages. It is
**not** part of the iOS app binary — it's deployed separately (e.g. Vercel or
Railway) and the app links to it.

## Routes

| Route      | Purpose                                          |
| ---------- | ------------------------------------------------ |
| `/`        | Landing page                                     |
| `/privacy` | Privacy Policy (App Store Connect Privacy URL)   |
| `/terms`   | Terms of Use / EULA (paywall + Settings link)    |
| `/pedometer/support` | Pedometer# help and support contact |
| `/pedometer/privacy` | Pedometer# privacy policy |

The app links to these (see `BookrotKit/Sources/BookrotKit/AppConfig.swift`),
currently served from the Vercel deployment:

- `https://bookrot-six.vercel.app/privacy`
- `https://bookrot-six.vercel.app/terms`
- `https://bookrot-six.vercel.app/pedometer/support`
- `https://bookrot-six.vercel.app/pedometer/privacy`

If you later attach a custom domain (e.g. `bookrot.app`), update the URLs in
`AppConfig.swift` to match.

## Content

Legal copy lives in `content/privacy.md` and `content/terms.md` and is rendered
with `react-markdown`. The canonical source is the repo's top-level `legal/`
folder; the copies here are kept in sync (the reviewer-only notes are stripped
and the `[Legal Entity]` / `[Jurisdiction]` placeholders are filled with
`bookrot` / `the United States` — update these to your registered entity).

## Develop

Pedometer# copy lives separately in `content/pedometer/`, rendered with the site's
existing legal-page styles. Its support and privacy contact is `bookrot6@gmail.com`.
The Pedometer# pages describe the optional account/group build; update them if
the released data practices change. Bookrot's existing legal pages remain separate.

```bash
npm install
npm run dev      # http://localhost:3000
npm run build    # production build
npm start        # serve the production build
```

## Deploy

Set the deploying platform's **root directory** to `web/`. No environment
variables are required. Point the `bookrot.app` domain at the deployment.
