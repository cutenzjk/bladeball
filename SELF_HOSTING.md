# Self-hosting

This repository contains the loader, `scripts.json`, the individual Lua files, and the website assets.

## Before uploading

1. Replace the GitHub URLs in `loader.lua` and `scripts.json` with your own repository URL.
2. Update the website URLs in `index.html`, `legal.html`, and `script.js` if you will publish the website with GitHub Pages.
3. Some Lua files still load the external `eazyuilib` library. Keep those URLs, or vendor that library separately and update those files.
4. Review the original repository's `LICENSE` before redistributing. It is AGPL-3.0.

The main loader URL to replace is:

```lua
local URL = "https://raw.githubusercontent.com/YOUR_USER/YOUR_REPO/main/scripts.json"
```

After publishing, the loader can be invoked with:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/YOUR_USER/YOUR_REPO/main/loader.lua"))()
```

## GitHub upload

Create an empty GitHub repository, then run these commands from this folder:

```powershell
git init
git add .
git commit -m "Initial import"
git branch -M main
git remote add origin https://github.com/YOUR_USER/YOUR_REPO.git
git push -u origin main
```

GitHub Pages can serve the included `index.html` from the `main` branch after enabling Pages in the repository settings.
