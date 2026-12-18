# DayAutopsy Landing Page

Single-page static marketing site for **DayAutopsy**, progressively enhanced with [`@shulya/liquid-glass`](https://github.com/shulya-tech/liquid-glass) (v1.1.6, MIT) over a zero-dependency CSS frosted-glass fallback.

## Local Preview

```bash
cd /Users/anupam/Documents/dayautopsy/landing
python3 -m http.server 4173
```

Open `http://localhost:4173`.

## Deploy

- **GitHub Pages:** Settings → Pages → Deploy from branch `main` / `/landing` (or copy `index.html` to `docs/` / `gh-pages`).
- **Vercel / Netlify:** Point the root directory to `landing/` — zero build step required.

Before going live, swap the placeholder `#pricing` CTA links with your Lemon Squeezy / Paddle / Razorpay checkout URLs and release `.dmg` link.
