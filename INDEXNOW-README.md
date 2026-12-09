# IndexNow Setup for the Hugo Academic Website

This site notifies IndexNow-participating search engines (Bing, Yandex, Seznam,
etc.) of the pages that change whenever it is published, using the
[IndexNow](https://www.indexnow.org/) protocol. Submission is **server-side, at
deploy time** — it does not run in visitors' browsers.

## How it works

1. **Key verification file** — `static/ba7d2697a8f44966bd90543d188a8aac.txt`
   is deployed to the site root so search engines can verify ownership.
2. **Submission** — `.github/workflows/indexnow-ping.yml` runs after every
   successful "Deploy to GitHub Pages" run. It clones the recent history of
   the published repository (pablobernabeu/pablobernabeu.github.io), finds the
   commit that deploy made ('Deploy from <source commit>'), and with
   `.github/scripts/indexnow_urls.py` lists the HTML pages that the commit
   added or changed and that `sitemap.xml` lists. A page whose only change is
   the fingerprinted name of a stylesheet or script does not count. The list
   is POSTed to `https://api.indexnow.org/indexnow`; when it is empty, nothing
   is sent. IndexNow asks for changed URLs only, not the whole site on every
   publish ([FAQ](https://www.indexnow.org/faq)).

## Configuration

The host and the key are set at the top of the workflow's submission step. The
key must match the name and the content of the verification file. The pages
themselves carry nothing for IndexNow.

## Manual submission

Run the workflow on demand from the GitHub **Actions** tab → **IndexNow
submission** → **Run workflow**. By default it submits the pages that the
latest deploy changed; tick **Submit every URL in the sitemap** to send the
whole sitemap, for example when Bing Webmaster Tools shows pages missing from
its index. No local Node.js setup or npm scripts are required.

## Monitoring

- **GitHub Actions logs** — the `indexnow-ping` run prints how many pages the
  deploy changed, the URLs it submits and the IndexNow HTTP response
  (200 = accepted, 202 = received/validating).
- **Bing Webmaster Tools** — monitor indexing/IndexNow status there.

## Response codes

| Code | Meaning |
|------|---------|
| 200  | Success — URLs accepted |
| 202  | Received — URLs validating |
| 400  | Bad request — check key/URL format |
| 403  | Forbidden — key not valid / not found at key location |
| 422  | Unprocessable — URLs don't match the host or key location |
| 429  | Too many requests — rate limited |

## Security notes

- The IndexNow **API key is public by design** (it must be readable at the key
  location URL). No secrets are involved.
- Submissions contain only public URLs.

## References

- [IndexNow documentation](https://www.indexnow.org/)
- [Bing IndexNow getting started](https://www.bing.com/indexnow/getstarted)
