"""Build the YEMTRIP report PDF.

Usage:  python build_report.py OUTPUT.pdf
Env (optional): DEMO_EMAIL, DEMO_PASSWORD, APP_FONT, CHROME_PATH (default: installed Microsoft Edge)
The demo credentials are inserted only into a temporary copy in the git-ignored _tmp/ folder next to this script (deleted after),
so they are never written into a tracked file.
"""
import os, sys, tempfile, pathlib
from playwright.sync_api import sync_playwright

here = pathlib.Path(__file__).resolve().parent
out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "report.pdf").resolve()
html = (here / "report.html").read_text(encoding="utf-8")
for key, default in [("DEMO_EMAIL", "يُرسل للمشرفة عند الطلب"), ("DEMO_PASSWORD", "يُرسل للمشرفة عند الطلب"), ("APP_FONT", "خط عربي واضح")]:
    html = html.replace("{{" + key + "}}", os.environ.get(key) or default)
html = html.replace("<head>", '<head><base href="' + here.as_uri() + '/">', 1)

(here / "_tmp").mkdir(exist_ok=True)
fd, tmp = tempfile.mkstemp(suffix=".html", dir=here / "_tmp")
os.close(fd)
try:
    pathlib.Path(tmp).write_text(html, encoding="utf-8")
    with sync_playwright() as p:
        kw = {"executable_path": os.environ["CHROME_PATH"]} if os.environ.get("CHROME_PATH") else {"channel": "msedge"}
        b = p.chromium.launch(**kw)
        pg = b.new_page()
        pg.goto(pathlib.Path(tmp).as_uri())
        try:
            pg.wait_for_load_state("networkidle", timeout=10000)
        except Exception:
            pass  # some Edge/Playwright versions never report networkidle for file:// pages; wait for fonts + images below
        pg.wait_for_function("document.fonts.status === 'loaded' && [...document.images].every(i => i.complete)", timeout=60000)
        pg.wait_for_timeout(800)
        pg.pdf(path=str(out), format="A4", print_background=True, prefer_css_page_size=True)
        b.close()
finally:
    os.remove(tmp)
print("PDF written:", out)
