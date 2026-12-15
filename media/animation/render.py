"""Rend une animation HTML (ex. short.html) image par image en MP4.
Usage :
  python render.py short.html sortie.mp4 30 1080x1350   (pip install playwright ; playwright install chromium ; ffmpeg requis)
L'animation est deterministe : window.seekTo(t) dessine l'instant t exact.
"""
import os, shutil, subprocess, sys, tempfile
from playwright.sync_api import sync_playwright

src, out = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
fps = int(sys.argv[3]) if len(sys.argv) > 3 else 30
W, H = map(int, (sys.argv[4] if len(sys.argv) > 4 else "1920x1080").split("x"))
frames = tempfile.mkdtemp(prefix="anim-")
CSS = "header,footer,.ctl,.chaps{display:none!important}.band{padding:0!important;max-width:none!important}.player{border-radius:0!important;box-shadow:none!important}body{margin:0}"
try:
    with sync_playwright() as p:
        b = p.chromium.launch()
        pg = b.new_page(viewport={"width": W, "height": H})
        pg.goto("file://" + src + "#rec")
        pg.add_style_tag(content=CSS)
        pg.wait_for_function("window.TOTAL > 0 && document.fonts.status == 'loaded'")
        total = pg.evaluate("window.TOTAL")
        n = int(total * fps)
        stage = pg.locator("#stage")
        for i in range(n + 1):
            pg.evaluate(f"window.seekTo({i / fps})")
            stage.screenshot(path=f"{frames}/{i:05d}.png")
            if i % (fps * 5) == 0:
                print(f"{i / fps:5.1f} s / {total} s", flush=True)
        b.close()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(fps), "-i", f"{frames}/%05d.png",
                    "-vf", f"scale={W}:{H}:flags=lanczos", "-c:v", "libx264", "-preset", "slow", "-crf", "18",
                    "-pix_fmt", "yuv420p", "-movflags", "+faststart", out], check=True)
    print("OK", out)
finally:
    shutil.rmtree(frames, ignore_errors=True)
