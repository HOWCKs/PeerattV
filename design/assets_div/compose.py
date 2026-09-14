# -*- coding: utf-8 -*-
"""Divulgativa PeerattV estilo VIA PLAY — story 1080x1920 + feed 1080x1350."""
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import math, os

A = "/home/user/PeerattV/design/assets_div"
F = "/tmp/fonts"
OUT = "/home/user/PeerattV/design"

_FONTS = {}
def font(name, size):
    key = (name, size)
    if key not in _FONTS:
        _FONTS[key] = ImageFont.truetype(os.path.join(F, name + ".ttf"), size)
    return _FONTS[key]

BI = lambda s: font("Montserrat-BlackItalic", s)
BK = lambda s: font("Montserrat-Black", s)
XB = lambda s: font("Montserrat-ExtraBold", s)
BD = lambda s: font("Montserrat-Bold", s)
SB = lambda s: font("Montserrat-SemiBold", s)
MD = lambda s: font("Montserrat-Medium", s)

# cores
PUR    = (168, 102, 255)
PUR_L  = (201, 166, 255)
PUR_B  = (196, 130, 255)
TEAL   = (53, 224, 208)
WHITE  = (255, 255, 255)
GOLD   = (245, 192, 68)
RED    = (255, 92, 92)
HEART  = (196, 84, 255)

# ---------------- helpers ----------------
def text_w(d, txt, f, tracking=0):
    w = d.textlength(txt, font=f)
    if tracking and len(txt) > 1:
        w += tracking * (len(txt) - 1)
    return w

def _draw(d, xy, txt, f, fill, tracking, anchor):
    x, y = xy
    if anchor == "mt":
        x -= text_w(d, txt, f, tracking) / 2
    bb = f.getbbox(txt)
    x0, y0 = x - bb[0], y - bb[1]
    if not tracking:
        d.text((x0, y0), txt, font=f, fill=fill)
    else:
        cx = x0
        for ch in txt:
            d.text((cx, y0), ch, font=f, fill=fill)
            cx += d.textlength(ch, font=f) + tracking
    return text_w(d, txt, f, tracking)

def draw_text(d, xy, txt, f, fill, tracking=0, anchor="lt"):
    return _draw(d, xy, txt, f, fill, tracking, anchor)

def glow_text(img, xy, txt, f, fill, glow_col, glow_r=8, glow_alpha=110, tracking=0, anchor="lt"):
    lay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    _draw(ImageDraw.Draw(lay), xy, txt, f, glow_col + (glow_alpha,), tracking, anchor)
    lay = lay.filter(ImageFilter.GaussianBlur(glow_r))
    img.alpha_composite(lay)
    img.alpha_composite(lay)
    _draw(ImageDraw.Draw(img), xy, txt, f, fill, tracking, anchor)

def grad_text(img, xy, txt, f, c1, c2, tracking=0, anchor="lt", vertical=False):
    tmp = Image.new("RGBA", img.size, (0, 0, 0, 0))
    w = _draw(ImageDraw.Draw(tmp), xy, txt, f, (255, 255, 255, 255), tracking, anchor)
    mask = Image.new("L", img.size, 0)
    _draw(ImageDraw.Draw(mask), xy, txt, f, 255, tracking, anchor)
    mb = mask.getbbox()
    if not mb:
        return w
    gw, gh = mb[2] - mb[0], mb[3] - mb[1]
    grad = Image.new("RGBA", (gw, gh))
    gd = ImageDraw.Draw(grad)
    n = gh if vertical else gw
    for i in range(n):
        t = i / max(1, n - 1)
        c = tuple(int(c1[k] + (c2[k] - c1[k]) * t) for k in range(3)) + (255,)
        if vertical:
            gd.line([(0, i), (gw, i)], fill=c)
        else:
            gd.line([(i, 0), (i, gh)], fill=c)
    img.paste(grad, (mb[0], mb[1]), mask.crop(mb))
    return w

def rounded_mask(size, r):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], r, fill=255)
    return m

def paste_feather(img, src, box, feather=30, r=40):
    w, h = box[2] - box[0], box[3] - box[1]
    s = src.convert("RGB").resize((w, h), Image.LANCZOS)
    m = rounded_mask((w, h), r).filter(ImageFilter.GaussianBlur(feather / 2))
    img.paste(s, (box[0], box[1]), m)

def vgrad(w, h, c1, c2):
    g = Image.new("RGB", (w, h))
    gd = ImageDraw.Draw(g)
    for i in range(h):
        t = i / max(1, h - 1)
        gd.line([(0, i), (w, i)], fill=tuple(int(c1[k] + (c2[k] - c1[k]) * t) for k in range(3)))
    return g

def star_pts(cx, cy, r_out, r_in, n=5, rot=-90):
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = math.radians(rot + i * 180 / n)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts

def heart_pts(cx, cy, s):
    pts = []
    for i in range(40):
        t = math.pi * 2 * i / 40
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((cx + x * s, cy - y * s))
    return pts

def check_badge(d, cx, cy, r=22):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=TEAL, width=5)
    d.line([(cx - 10, cy + 1), (cx - 3, cy + 9)], fill=WHITE, width=6)
    d.line([(cx - 3, cy + 9), (cx + 11, cy - 8)], fill=WHITE, width=6)

def glow_ellipse(img, cx, cy, rw, rh, color, alpha, blur):
    lay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(lay).ellipse([cx - rw, cy - rh, cx + rw, cy + rh], fill=color + (alpha,))
    img.alpha_composite(lay.filter(ImageFilter.GaussianBlur(blur)))

# ---------------- ícones ----------------
def ic_film(d, cx, cy):
    w, h = 42, 32
    d.rounded_rectangle([cx - w/2, cy - h/2, cx + w/2, cy + h/2], 5, outline=WHITE, width=3)
    for i in range(3):
        yy = cy - h/2 + 5 + i * 10
        d.rectangle([cx - w/2 + 4, yy, cx - w/2 + 9, yy + 5], fill=WHITE)
        d.rectangle([cx + w/2 - 9, yy, cx + w/2 - 4, yy + 5], fill=WHITE)
    d.rectangle([cx - 8, cy - 7, cx + 8, cy + 7], fill=WHITE)

def ic_play(d, cx, cy):
    d.rounded_rectangle([cx - 21, cy - 16, cx + 21, cy + 16], 6, outline=WHITE, width=3)
    d.polygon([(cx - 5, cy - 7), (cx - 5, cy + 7), (cx + 9, cy)], fill=WHITE)

def ic_ball(d, cx, cy):
    r = 16
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=WHITE, width=3)
    d.polygon(star_pts(cx, cy, 7, 7, 5), fill=WHITE)
    for a in range(5):
        ang = math.radians(-90 + a * 72)
        d.line([(cx + 8*math.cos(ang), cy + 8*math.sin(ang)),
                (cx + (r-2)*math.cos(ang), cy + (r-2)*math.sin(ang))], fill=WHITE, width=2)

def ic_star(d, cx, cy):
    d.polygon(star_pts(cx, cy, 17, 7.5), fill=WHITE)

def ic_heart(d, cx, cy):
    d.polygon(heart_pts(cx, cy + 1, 1.05), fill=WHITE)

def ic_tv(d, cx, cy):
    d.rounded_rectangle([cx - 19, cy - 13, cx + 19, cy + 13], 4, outline=WHITE, width=3)
    d.line([(cx - 9, cy - 19), (cx - 2, cy - 13)], fill=WHITE, width=3)
    d.line([(cx + 9, cy - 19), (cx + 2, cy - 13)], fill=WHITE, width=3)

def device_icon(d, kind, cx, cy, s=1.0, col=(207, 222, 255)):
    lw = max(3, int(4 * s))
    if kind == "tv":
        d.rounded_rectangle([cx-46*s, cy-30*s, cx+46*s, cy+20*s], 6*s, outline=col, width=lw)
        d.line([(cx, cy+20*s), (cx, cy+36*s)], fill=col, width=lw)
        d.line([(cx-24*s, cy+38*s), (cx+24*s, cy+38*s)], fill=col, width=lw)
    elif kind == "phone":
        d.rounded_rectangle([cx-20*s, cy-38*s, cx+20*s, cy+38*s], 8*s, outline=col, width=lw)
        d.line([(cx-6*s, cy-30*s), (cx+6*s, cy-30*s)], fill=col, width=max(2, lw-1))
        d.ellipse([cx-4*s, cy+26*s, cx+4*s, cy+34*s], fill=col)
    elif kind == "box":
        d.rounded_rectangle([cx-42*s, cy-4*s, cx+42*s, cy+28*s], 6*s, outline=col, width=lw)
        d.line([(cx-42*s, cy-4*s), (cx-26*s, cy-28*s)], fill=col, width=lw)
        d.line([(cx+42*s, cy-4*s), (cx+26*s, cy-28*s)], fill=col, width=lw)
        d.line([(cx-26*s, cy-28*s), (cx+26*s, cy-28*s)], fill=col, width=lw)
        d.ellipse([cx+20*s, cy+4*s, cx+32*s, cy+16*s], outline=col, width=max(2, lw-1))
    elif kind == "laptop":
        d.rounded_rectangle([cx-40*s, cy-32*s, cx+40*s, cy+12*s], 4*s, outline=col, width=lw)
        d.line([(cx-56*s, cy+34*s), (cx+56*s, cy+34*s)], fill=col, width=lw)
        d.line([(cx-40*s, cy+12*s), (cx-56*s, cy+34*s)], fill=col, width=lw)
        d.line([(cx+40*s, cy+12*s), (cx+56*s, cy+34*s)], fill=col, width=lw)
    elif kind == "fire":
        d.rounded_rectangle([cx-11*s, cy-14*s, cx+11*s, cy+38*s], 10*s, outline=col, width=lw)
        d.polygon([(cx-4*s, cy+2*s), (cx-4*s, cy+14*s), (cx+6*s, cy+8*s)], fill=col)
        for rr in (24, 35):
            d.arc([cx-rr*s, cy-rr*s-4*s, cx+rr*s, cy+rr*s-4*s], 215, 325, fill=col, width=max(2, lw-1))
    elif kind == "tablet":
        d.rounded_rectangle([cx-28*s, cy-38*s, cx+28*s, cy+38*s], 7*s, outline=col, width=lw)
        d.ellipse([cx-4*s, cy+27*s, cx+4*s, cy+35*s], fill=col)

def whatsapp_icon(img, cx, cy, r):
    glow_ellipse(img, cx, cy, r*1.4, r*1.4, (37, 211, 102), 100, 16)
    d = ImageDraw.Draw(img)
    d.ellipse([cx-r, cy-r, cx+r, cy+r], fill=(37, 211, 102), outline=(18, 140, 70), width=3)
    # rabinho da bolha
    d.polygon([(cx-r*0.62, cy+r*0.55), (cx-r*0.95, cy+r*0.98), (cx-r*0.30, cy+r*0.82)], fill=(37, 211, 102))
    # fone branco: arco "banana" com pontas gordas, contido no disco
    S = int(r * 2.4)
    lay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    dl = ImageDraw.Draw(lay)
    cc = S / 2
    rm = r * 0.34          # raio medio do arco
    wdt = max(6, int(r * 0.22))
    box = [cc - rm - wdt/2, cc - rm - wdt/2, cc + rm + wdt/2, cc + rm + wdt/2]
    dl.arc(box, 320, 500, fill=WHITE, width=wdt)
    for ang in (320, 140):
        ar = math.radians(ang)
        px = cc + rm * math.cos(ar)
        py = cc + rm * math.sin(ar)
        pr = wdt * 0.56
        dl.ellipse([px-pr, py-pr, px+pr, py+pr], fill=WHITE)
    img.alpha_composite(lay, (int(cx - S/2), int(cy - S/2)))

# ---------------- rich text ----------------
def rich_wrap(d, runs, max_w, f_def):
    tokens = []
    for txt, c in runs:
        for wtok in txt.split(" "):
            if wtok:
                tokens.append((wtok, c))
    lines, cur, cur_w = [], [], 0
    space_w = d.textlength(" ", font=f_def)
    for tok, c in tokens:
        tw = d.textlength(tok, font=f_def)
        add = tw if not cur else tw + space_w
        if cur and cur_w + add > max_w:
            lines.append(cur); cur, cur_w = [(tok, c)], tw
        else:
            cur.append((tok, c)); cur_w += add
    if cur:
        lines.append(cur)
    return lines

def rich_draw(img, x, y, runs, max_w, f_def, line_h):
    d = ImageDraw.Draw(img)
    lines = rich_wrap(d, runs, max_w, f_def)
    space_w = d.textlength(" ", font=f_def)
    for line in lines:
        cx = x
        for tok, c in line:
            d.text((cx, y), tok, font=f_def, fill=c)
            cx += d.textlength(tok, font=f_def) + space_w
        y += line_h
    return y

# ---------------- cards ----------------
def cat_card(img, x, y, w, h, c1, c2, label, icon_fn):
    d = ImageDraw.Draw(img)
    card = vgrad(w, h, c1, c2).convert("RGBA")
    cd = ImageDraw.Draw(card)
    cd.rounded_rectangle([0, 0, w-1, h-1], 16, outline=(255, 255, 255, 60), width=2)
    gloss = Image.new("RGBA", (w, h//2), (0, 0, 0, 0))
    ImageDraw.Draw(gloss).rounded_rectangle([0, -h, w-1, h//2-6], 16, fill=(255, 255, 255, 34))
    card.alpha_composite(gloss)
    img.paste(card, (x, y), rounded_mask((w, h), 16))
    icon_fn(d, x + w/2, y + h*0.34)
    draw_text(d, (x + w/2, y + h*0.60), label, BK(max(16, int(h*0.21))), WHITE, anchor="mt")

# ---------------- composição ----------------
def build(W, H, L, path):
    bg = Image.open(os.path.join(A, "bg_story.png")).convert("RGB").resize((W, H), Image.LANCZOS)
    img = bg.convert("RGBA")

    # ===== 1) IMAGENS (nunca por cima de texto) =====
    clap = Image.open(os.path.join(A, "clapper.png"))
    cw = L["clap_w"]; ch = int(cw * clap.height / clap.width)
    clap = clap.resize((cw, ch), Image.LANCZOS)
    alpha = clap.convert("L").point(lambda v: min(255, max(0, (v - 14) * 5)))
    clap.putalpha(alpha)
    img.alpha_composite(clap, L["clap_xy"])

    icon = Image.open(os.path.join(OUT, "app_icon_v2.png")).convert("RGBA")
    iw = L["icon_w"]; ih = int(iw * icon.height / icon.width)
    icon = icon.resize((iw, ih), Image.LANCZOS)
    ix, iy = L["icon_xy"]
    glow_ellipse(img, ix + iw//2, iy + ih//2, iw*0.8, ih*0.8, PUR, 110, 40)
    img.paste(icon, (ix, iy), rounded_mask((iw, ih), int(iw*0.22)))

    tvsrc = Image.open(os.path.join(A, "tv_mockup.png"))
    tw = L["tv_w"]; th = int(tw * tvsrc.height / tvsrc.width)
    paste_feather(img, tvsrc, (L["tv_x"], L["tv_y"], L["tv_x"]+tw, L["tv_y"]+th), 34, 46)

    po = Image.open(os.path.join(A, "posters.png"))
    crop = po.crop((30, 222, 1382, 552))
    pw = L["post_w"]; ph = int(pw * crop.height / crop.width)
    paste_feather(img, crop, (L["post_x"], L["post_y"], L["post_x"]+pw, L["post_y"]+ph), 26, 24)

    # ===== 2) marca =====
    d = ImageDraw.Draw(img)
    glow_text(img, (L["icon_xy"][0] + iw//2, L["brand_y"]), "PEERATTV", BK(L["brand_s"]),
              WHITE, PUR_L, 10, 160, tracking=3, anchor="mt")

    # ===== 3) headline =====
    hx, y, s1 = L["head_x"], L["head_y"], L["head_s"]
    grad_text(img, (hx, y), L["head_lines"][0], BI(s1), (206, 156, 255), (148, 68, 242), vertical=True)
    y += int(s1 * 1.06)
    for ln in L["head_lines"][1:]:
        glow_text(img, (hx, y), ln, BI(s1), WHITE, (190, 170, 255), 10, 60)
        y += int(s1 * 1.06)
    if L.get("sub"):
        glow_text(img, (hx, y + 4), L["sub"], BI(L["sub_s"]), TEAL, TEAL, 8, 70)

    # ===== 4) checklist =====
    f_b = SB(L["item_s"])
    iy = L["items_y"]
    for runs in L["items"]:
        lines = rich_wrap(d, runs, L["items_w"], f_b)
        check_badge(d, L["items_x"] + 18, iy + int(L["item_lh"] * 0.42), L.get("badge_r", 20))
        rich_draw(img, L["items_x"] + 56, iy, runs, L["items_w"], f_b, L["item_lh"])
        iy += L["item_lh"] * len(lines) + L["item_gap"]

    # ===== 5) parágrafo + badge FULL HD (opcional) =====
    py = None
    if L.get("para"):
        py = rich_draw(img, L["para_x"], iy + 4, L["para"], L["para_w"], SB(L["para_s"]), int(L["para_s"] * 1.32))
    badge_y = L.get("badge_y") or (py + 14 if py else None)
    if badge_y and L.get("badge", True):
        bx, by, bw, bh = L["badge_x"], badge_y, L["badge_w"], L["badge_h"]
        notch = int(bh * 0.40)
        pts = [(bx, by), (bx+bw-notch, by), (bx+bw, by+bh/2),
               (bx+bw-notch, by+bh), (bx, by+bh), (bx+notch*0.45, by+bh/2)]
        badge = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(badge).polygon(pts, fill=(22, 16, 48, 235), outline=PUR + (255,), width=5)
        img.alpha_composite(badge.filter(ImageFilter.GaussianBlur(6)))
        img.alpha_composite(badge)
        dd = ImageDraw.Draw(img)
        bcx = bx + bw/2 + notch*0.12
        draw_text(dd, (bcx, by + bh*0.13), "QUALIDADE", MD(int(bh*0.19)), PUR_L, tracking=5, anchor="mt")
        glow_text(img, (bcx, by + bh*0.35), "FULL HD", BI(int(bh*0.36)), WHITE, PUR, 8, 120, tracking=2, anchor="mt")

    # ===== 6) grade de categorias =====
    gx, gy = L["grid_xy"]
    cw_, ch_, gap = L["card_w"], L["card_h"], L["grid_gap"]
    cards = [
        ("FILMES",   (229, 57, 53),  (142, 16, 16),  ic_film),
        ("SÉRIES",   (63, 81, 181),  (26, 35, 126),  ic_play),
        ("ESPORTES", (46, 125, 50),  (15, 61, 20),   ic_ball),
        ("INFANTIL", (251, 140, 0),  (230, 81, 0),   ic_star),
        ("DORAMAS",  (236, 64, 122), (173, 20, 87),  ic_heart),
        ("NOVELAS",  (142, 36, 170), (74, 20, 140),  ic_tv),
    ]
    for i, (lbl, c1, c2, ifn) in enumerate(cards):
        r_, c_ = divmod(i, 3)
        cat_card(img, gx + c_*(cw_+gap), gy + r_*(ch_+gap), cw_, ch_, c1, c2, lbl, ifn)

    # ===== 7) faixa de dispositivos =====
    dx0, dy0, dx1, dy1 = L["dev"]
    band = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(band).rounded_rectangle([dx0, dy0, dx1, dy1], 26, fill=(11, 13, 38, 215), outline=(123, 92, 255, 255), width=3)
    img.alpha_composite(band.filter(ImageFilter.GaussianBlur(5)))
    img.alpha_composite(band)
    dd = ImageDraw.Draw(img)
    f_dt = BD(L["dev_ts"])
    title = "DISPONÍVEL PARA TODOS OS DISPOSITIVOS:"
    tw_ = text_w(dd, title, f_dt, 1)
    tcx = (dx0 + dx1) / 2
    draw_text(dd, (tcx, dy0 + L["dev_pad"]), title, f_dt, (208, 188, 255), tracking=1, anchor="mt")
    ly = dy0 + L["dev_pad"] + L["dev_ts"] + 4
    dd.line([(dx0+22, ly+8), (tcx-tw_/2-12, ly+8)], fill=(123, 92, 255), width=2)
    dd.line([(tcx+tw_/2+12, ly+8), (dx1-22, ly+8)], fill=(123, 92, 255), width=2)
    devs = [("tv", "SMART TV"), ("phone", "CELULAR"), ("box", "TV BOX"),
            ("laptop", "NOTEBOOK"), ("fire", "FIRE TV"), ("tablet", "TABLET")]
    step = ((dx1 - dx0) - 56) / len(devs)
    icy = dy0 + L["dev_pad"] + L["dev_ts"] + L["dev_ic_h"]//2 + 10
    for i, (kind, lbl) in enumerate(devs):
        ccx = dx0 + 28 + step*i + step/2
        device_icon(dd, kind, ccx, icy, L["dev_ic_s"])
        draw_text(dd, (ccx, icy + L["dev_ic_s"]*44), lbl, MD(L["dev_ls"]), (232, 237, 255), anchor="mt")

    # ===== 8) pílula WhatsApp =====
    wx0, wy0, wx1, wy1 = L["wa"]
    rad = (wy1 - wy0) // 2
    halo = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(halo).rounded_rectangle([wx0, wy0, wx1, wy1], rad, outline=(190, 110, 255, 150), width=16)
    img.alpha_composite(halo.filter(ImageFilter.GaussianBlur(12)))
    ring = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(ring).rounded_rectangle([wx0, wy0, wx1, wy1], rad, outline=(255, 255, 255, 255), width=9)
    grad_ring = vgrad(W, wy1 - wy0 + 40, (178, 112, 255), (236, 64, 170)).convert("RGBA")
    grad_full = Image.new("RGBA", img.size, (0, 0, 0, 0))
    grad_full.paste(grad_ring, (0, wy0 - 20))
    grad_full.putalpha(ring.split()[3])
    img.alpha_composite(grad_full)
    pill = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(pill).rounded_rectangle([wx0, wy0, wx1, wy1], rad, fill=(9, 10, 30, 242))
    img.alpha_composite(pill)
    dd = ImageDraw.Draw(img)

    wcy = (wy0 + wy1) / 2
    wcx = wx0 + L["wa_r"] + 30
    whatsapp_icon(img, wcx, wcy - L["wa_band_h"]//2 - L["wa_band_h"]*0.08 if L.get("wa_band") else wcy, L["wa_r"])
    tx0 = wcx + L["wa_r"] + 34
    tcx2 = (tx0 + wx1 - 26) / 2
    if L.get("wa_band"):
        draw_text(dd, (tcx2, wcy - rad - 6), "ME CHAMA NO PRIVADO E PEÇA SEU", BI(L["wa_s1"]), WHITE, anchor="mt")
        w2t = "TESTE GRÁTIS!"
        f_w2 = BI(L["wa_s2"])
        w2w = text_w(dd, w2t, f_w2, 1)
        x2 = tcx2 - (w2w + 84)/2 + 6
        grad_text(img, (x2, wcy - L["wa_s2"]*0.52 + 2), w2t, f_w2, (196, 130, 255), (240, 90, 200), tracking=1)
        dd = ImageDraw.Draw(img)
        dd.polygon(star_pts(x2 + w2w + 20, wcy + 2, 16, 7), fill=GOLD)
        dd.polygon(heart_pts(x2 + w2w + 56, wcy, 1.1), fill=HEART)
        bh2, bw2 = L["wa_band_h"], L["wa_band_w"]
        bx2 = (wx0 + wx1)/2 - bw2/2
        by2 = wy1 - bh2 - 14
        dd.rounded_rectangle([bx2, by2, bx2+bw2, by2+bh2], bh2//2, fill=WHITE)
        f_num = BI(L["wa_ns"])
        numt = "WHATSAPP (64) 98116-6478"
        while text_w(dd, numt, f_num) > bw2 - 46:
            f_num = BI(f_num.size - 2)
        glow_text(img, ((wx0+wx1)/2, by2 + (bh2 - f_num.size)//2 - 2), numt, f_num, (24, 26, 60), PUR_L, 6, 70, anchor="mt")
    else:
        # uma linha só: TESTE GRÁTIS! + chip branco com número
        t1 = "PEÇA SEU TESTE GRÁTIS!"
        f_t1 = BI(L["wa_s1"])
        w1w = text_w(dd, t1, f_t1)
        chip_w = L["wa_chip_w"]
        total = w1w + 26 + chip_w
        sx = tcx2 - total/2
        grad_text(img, (sx, wcy - f_t1.size*0.55), t1, f_t1, (196, 130, 255), (240, 90, 200))
        dd = ImageDraw.Draw(img)
        chx = sx + w1w + 26
        dd.rounded_rectangle([chx, wcy - L["wa_chip_h"]/2, chx + chip_w, wcy + L["wa_chip_h"]/2],
                             L["wa_chip_h"]/2, fill=WHITE)
        f_num = BI(L["wa_ns"])
        numt = "(64) 98116-6478"
        while text_w(dd, numt, f_num) > chip_w - 36:
            f_num = BI(f_num.size - 2)
        draw_text(dd, (chx + chip_w/2, wcy - f_num.size*0.56), numt, f_num, (24, 26, 60), anchor="mt")

    img.convert("RGB").save(path, quality=95)
    print("ok:", path, img.size)

# ============================================================
#  LAYOUTS
# ============================================================
ITEMS = [
    [("Todos os canais ", WHITE), ("ABERTOS e FECHADOS", PUR_B)],
    [("Esportes ", WHITE), ("ao vivo", TEAL), (" — nacionais e internacionais", WHITE)],
    [("Filmes e séries ", RED), ("(VOD) quando quiser", WHITE)],
    [("EPG", TEAL), (" — guia de programação", WHITE)],
    [("Suas listas M3U ", PUR_B), ("organizadas, com favoritos e busca", WHITE)],
    [("Onde Assistir: ", WHITE), ("Netflix • Prime • Max", TEAL)],
]
PARA = [
    ("Qualidade ", WHITE), ("FULL HD,", TEAL),
    ("sistema organizado e suporte garantido para você assistir ", WHITE),
    ("sem complicação.", TEAL),
]

# ---------- STORY 1080x1920 ----------
story = dict(
    clap_xy=(10, 14), clap_w=225,
    icon_xy=(716, 34), icon_w=242, brand_y=288, brand_s=47,
    head_x=52, head_y=150, head_s=88,
    head_lines=["TUDO QUE", "VOCÊ GOSTA", "DE ASSISTIR"],
    sub="EM UM ÚNICO APP!", sub_s=44,
    items=ITEMS,
    items_x=56, items_y=560, items_w=420, item_s=31, item_lh=40, item_gap=18, badge_r=20,
    para=PARA, para_x=56, para_w=440, para_s=28,
    badge_x=56, badge_y=None, badge_w=380, badge_h=104,  # badge_y calculado abaixo
    tv_x=480, tv_y=530, tv_w=580,
    post_x=480, post_y=856, post_w=580,
    grid_xy=(478, 1030), card_w=180, card_h=112, grid_gap=12,
    dev=(44, 1360, 1036, 1560), dev_ts=29, dev_pad=20, dev_ic_h=84, dev_ic_s=0.88, dev_ls=22,
    wa=(44, 1590, 1036, 1878), wa_r=54, wa_s1=40, wa_s2=64, wa_ns=48,
    wa_band=True, wa_band_h=82, wa_band_w=620, badge=False,
)

# posição do parágrafo/badge story: após checklist (~1130) — parametrizado via items_y? não:
# o parágrafo usa iy (fim do checklist). badge_y=None => desenha logo abaixo do parágrafo.
# Ajuste: badge_y relativo -> tratamos no build? Simples: se badge_y None e para existe,
# badge logo abaixo do parágrafo. Vamos implementar isso já no build (feito acima via iy+para).
# Para story: badge_x/badge_w definidos, badge_y será ignorado e usado fluxo.

# ---------- FEED 1080x1350 ----------
feed = dict(
    clap_xy=(8, 10), clap_w=168,
    icon_xy=(846, 24), icon_w=176, brand_y=206, brand_s=40,
    head_x=46, head_y=104, head_s=66,
    head_lines=["TUDO QUE", "VOCÊ GOSTA", "DE ASSISTIR"],
    sub="EM UM ÚNICO APP!", sub_s=34,
    items=ITEMS,
    items_x=48, items_y=388, items_w=440, item_s=27, item_lh=34, item_gap=12, badge_r=17,
    para=PARA, para_x=48, para_w=460, para_s=23,
    badge_x=48, badge_y=None, badge_w=330, badge_h=84,
    tv_x=500, tv_y=392, tv_w=556,
    post_x=500, post_y=668, post_w=556,
    grid_xy=(498, 822), card_w=172, card_h=102, grid_gap=10,
    dev=(40, 1058, 1040, 1206), dev_ts=25, dev_pad=16, dev_ic_h=68, dev_ic_s=0.74, dev_ls=19,
    wa=(40, 1222, 1040, 1332), wa_r=38, wa_s1=33, wa_s2=40, wa_ns=34,
    wa_band=False, wa_chip_w=420, wa_chip_h=64, badge=False,
)

build(1080, 1920, story, os.path.join(OUT, "div_story.png"))
build(1080, 1350, feed, os.path.join(OUT, "div_feed.png"))
