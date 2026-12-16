"""Opens every page of the web app in headless Chrome with a stand-in for the community's db/user/assets
(tools/mock.js), saves a screenshot of each in tools/shots/ and prints console errors.
Usage: pip install playwright && playwright install chromium
       python3 tools/test_pages.py aeb            (or en, ar, fr ...)
       python3 tools/test_pages.py en home,money  (only some pages)
"""
import asyncio, os, sys, subprocess, time
from playwright.async_api import async_playwright
PAGES = sys.argv[2].split(',') if len(sys.argv) > 2 else ['home','money','health','symptoms','progress','badges','triggers','photos','journal','move','games','community','explore','create','activity','inbox','user','me','prefs','reasons','doctors','mod']
LANG = sys.argv[1] if len(sys.argv) > 1 else 'aeb'
async def main():
    os.makedirs(os.path.join(os.path.dirname(__file__), 'shots'), exist_ok=True)
    srv = subprocess.Popen(['python3', '-m', 'http.server', '8765'], cwd=os.path.join(os.path.dirname(__file__), '..', 'app/src/main/assets/www'), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(0.8)
    try:
        async with async_playwright() as p:
            b = await p.chromium.launch(**({'executable_path': os.environ['CHROME']} if os.environ.get('CHROME') else {}), args=['--no-sandbox'])
            ctx = await b.new_context(viewport={'width': 390, 'height': 844}, device_scale_factor=1)
            await ctx.add_init_script(f"window.__lang = '{LANG}';\n" + open(os.path.join(os.path.dirname(__file__), 'mock.js')).read())
            pg = await ctx.new_page()
            errs = []
            pg.on('console', lambda m: errs.append(f'[{m.type}] {m.text}') if m.type in ('error', 'warning') else None)
            pg.on('pageerror', lambda e: errs.append(f'[pageerror] {e}'))
            await pg.goto('http://localhost:8765/index.html#home')
            await pg.wait_for_timeout(1500)
            await pg.evaluate("(() => { const b = document.querySelector('#partyGo'); if (b && !document.querySelector('#party').hidden) b.click(); state.profile.seen = C.unlocked(stats()); })()")
            for v in PAGES:
                await pg.evaluate(f"location.hash = '{v}'")
                await pg.wait_for_timeout(450)
                cur = await pg.evaluate("document.body.dataset.page")
                await pg.screenshot(path=f'{os.path.dirname(__file__)}/shots/{LANG}-{v}.png', full_page=False)
                print(v, '->', cur)
            print('\n'.join(errs[:30]) or 'no errors')
            await b.close()
    finally:
        srv.terminate()
asyncio.run(main())
