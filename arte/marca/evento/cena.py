import sys
sys.path.insert(0, "/home/claude/projetoferrovia/arte/marca/thumbs")
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
from frase import frase
W, H = 1920, 1080
def grad(cores, w=W, h=H):
    ys = np.linspace(0, 1, h); pos = np.linspace(0, 1, len(cores))
    g = np.stack([np.interp(ys, pos, [c[i] for c in cores]) for i in range(3)], -1)
    return Image.fromarray(np.repeat(g[:, None, :], w, 1).astype(np.uint8)).convert("RGBA")
img = grad([(255, 214, 150), (250, 180, 120), (220, 140, 110), (150, 110, 130)])
# sol
sol = Image.new("L", (W, H)); ImageDraw.Draw(sol).ellipse((1240, 260, 1560, 580), fill=255)
s = Image.new("RGBA", (W, H), (255, 240, 200, 0)); s.putalpha(sol.filter(ImageFilter.GaussianBlur(40)).point(lambda v: int(v * 0.85))); img.alpha_composite(s)
# morros ao fundo
def morro(pts, cor, blur=0):
    m = Image.new("L", (W, H)); ImageDraw.Draw(m).polygon(pts, fill=255)
    if blur: m = m.filter(ImageFilter.GaussianBlur(blur))
    c = Image.new("RGBA", (W, H), cor + (255,)); c.putalpha(m); img.alpha_composite(c)
xs = np.linspace(0, W, 60)
morro([(0, H)] + [(x, 600 - 60 * np.sin(x / 260) - 30 * np.sin(x / 90)) for x in xs] + [(W, H)], (190, 140, 140), 2)
morro([(0, H)] + [(x, 680 - 50 * np.sin(x / 330 + 1) - 20 * np.sin(x / 120)) for x in xs] + [(W, H)], (150, 160, 110), 1)
morro([(0, H)] + [(x, 760 - 25 * np.sin(x / 400 + 2)) for x in xs] + [(W, H)], (110, 150, 80))
def colar(arq, x, y, larg, sombra=True):
    im = Image.open(arq).convert("RGBA")
    im = im.resize((larg, int(im.height * larg / im.width)), Image.LANCZOS)
    img.alpha_composite(im, (int(x), int(y)))
    return im
# monumentos
colar("hd_mon_eu_torre.png", 110, 290, 500)
colar("hd_mon_eua_ponte.png", 470, 330, 480)
colar("hd_mon_br_estacao.png", 1160, 170, 720)
# trilho em primeiro plano
chao = Image.new("L", (W, H)); ImageDraw.Draw(chao).rectangle((0, 860, W, H), fill=255)
c = grad([(120, 160, 85), (80, 120, 60)], W, H); c.putalpha(chao); img.alpha_composite(c)
d = ImageDraw.Draw(img)
for x in range(0, W, 34): d.rectangle((x, 902, x + 18, 922), fill=(95, 65, 40))
d.rectangle((0, 900, W, 906), fill=(80, 80, 88)); d.rectangle((0, 914, W, 918), fill=(60, 60, 66))
# trem a vapor com vagões, cor da linha vermelha
def tingir(base, faixa, cor):
    b = Image.open(base).convert("RGBA"); f = np.array(Image.open(faixa).convert("RGBA")).astype(float)
    f[..., :3] *= np.array(cor) / 255; b.alpha_composite(Image.fromarray(f.astype(np.uint8))); return b
COR = (200, 60, 50)
loco = tingir("hd_lado_vapor.png", "hd_lado_vapor_faixa.png", COR)
vag = tingir("hd_vagao_vapor.png", "hd_vagao_vapor_faixa.png", COR)
h = 190
loco = loco.resize((int(loco.width * h / loco.height), h), Image.LANCZOS)
vag = vag.resize((int(vag.width * h / vag.height), h), Image.LANCZOS)
y = 906 - h + 8
x = 300
for i in range(3):
    img.alpha_composite(vag, (x, y)); x += vag.width - 8
img.alpha_composite(loco, (x, y))
# ícones de carga em cima dos vagões
cargas = ["/home/claude/cargas/carga_cafe.png", "/home/claude/cargas/carga_minerio.png", "/home/claude/cargas/carga_madeira.png"]
xv = 300
for arq in cargas:
    ic = Image.open(arq).convert("RGBA").resize((110, 110), Image.LANCZOS)
    img.alpha_composite(ic, (xv + vag.width // 2 - 55, y - 62)); xv += vag.width - 8
# fumaça da chaminé (174/256, 12/112 da locomotiva)
cx, cy = x + loco.width * 174 / 256, y + h * 12 / 112
fum = Image.new("RGBA", (W, H), (0, 0, 0, 0)); df = ImageDraw.Draw(fum)
for i, (dx, dy, r) in enumerate([(0, -12, 20), (-22, -58, 28), (-56, -106, 36), (-100, -150, 44)]):
    a = int(225 - i * 45)
    df.ellipse((cx + dx - r, cy + dy - r, cx + dx + r, cy + dy + r), fill=(245, 242, 236, a), outline=(120, 110, 100, int(a * 0.5)), width=3)
img.alpha_composite(fum)
# vinheta
v = Image.new("L", (W, H), 0); ImageDraw.Draw(v).rectangle((0, 0, W, H), fill=0)
yy, xx = np.mgrid[0:H, 0:W]; dist = np.sqrt(((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2)
va = Image.fromarray((np.clip((dist - 0.75) / 0.6, 0, 1) * 150).astype(np.uint8))
s = Image.new("RGBA", (W, H), (20, 10, 5, 0)); s.putalpha(va); img.alpha_composite(s)
img.convert("RGB").save("evento_base.png")
# logo e frase
logo = Image.open("/home/claude/projetoferrovia/arte/marca/thumbs/logo_railway_tycoon.png").convert("RGBA")
logo = logo.resize((520, int(logo.height * 520 / logo.width)), Image.LANCZOS)
img.alpha_composite(logo, (40, 30))
g = Image.new("L", (1, H))
for yy2 in range(H): g.putpixel((0, yy2), int(170 * max(0, (yy2 - 860) / 220) ** 1.2))
s = Image.new("RGBA", (W, H), (6, 4, 3, 0)); s.putalpha(g.resize((W, H))); img.alpha_composite(s)
fr = frase("MONUMENTS & FREIGHT TRAINS", 76)
img.alpha_composite(fr, ((W - fr.width) // 2, 1050 - fr.height))
img.convert("RGB").save("evento_0_1_2.png")
