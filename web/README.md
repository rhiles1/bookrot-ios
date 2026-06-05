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

The app expects these to be served at:

- `https://bookrot.app/privacy`
- `https://bookrot.app/terms`

(see `BookrotKit/Sources/BookrotKit/AppConfig.swift`).

## Content

Legal copy lives in `content/privacy.md` and `content/terms.md` and is rendered
with `react-markdown`. The canonical source is the repo's top-level `legal/`
folder; the copies here are kept in sync (the reviewer-only notes are stripped
and the `[Legal Entity]` / `[Jurisdiction]` placeholders are filled with
`bookrot` / `the United States` — update these to your registered entity).

## Develop

```bash
npm install
npm run dev      # http://localhost:3000
npm run build    # production build
npm start        # serve the production build
```

## Deploy

Set the deploying platform's **root directory** to `web/`. No environment
variables are required. Point the `bookrot.app` domain at the deployment.
