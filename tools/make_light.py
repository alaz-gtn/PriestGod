"""Dibuja las texturas de los procs del sacerdote.

- light_glow.tga y light_core.tga: 16 fotogramas (4x4 de 64x256) de una columna de luz con motas y
  rayos finos que suben, para una animación FlipBook que se repite sin corte: en una vuelta cada
  mota sube una o dos alturas enteras y su parpadeo da vueltas enteras. Spirit Tap y Dark
  Inspiration. El brillo y el núcleo van aparte para teñir el brillo con tu color y dejar el
  núcleo casi blanco.
- halo_glow.tga y halo_core.tga: 16 fotogramas (4x4 de 256x128) de una aureola vista en
  perspectiva: un aro fino y seis cuentas de luz que giran un sexto de vuelta, así la vuelta
  empalma. Foco interno (sobre la cabeza) y Focused Casting (en el suelo).
- proc_aura.tga: un brillo alargado detrás de cada columna.
- proc_spot.tga: un brillo redondo, para los destellos de la aureola y el resplandor de Infusión de
  poder.

Todo en blanco: el color lo pone el juego (SetVertexColor) y la transparencia es la intensidad.
Uso: python -I make_light.py <carpeta media del addon>
Necesita: pip install pillow
"""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SS = 4  # se dibuja grande y se reduce para suavizar bordes
COLS, ROWS = 4, 4
FRAMES = COLS * ROWS
FW, FH = 64, 256  # un fotograma: estrecho y alto, como la columna


def stretch(img, gain):
    """Sube la intensidad sin pasar de 255"""
    return img.point(lambda v: min(255, int(v * gain)))


def white(alpha):
    img = Image.new("RGBA", alpha.size, (255, 255, 255, 0))
    img.putalpha(alpha)
    return img


def motes(seed):
    """Las motas de una columna: dónde, lo grandes, lo rápidas y cómo parpadean"""
    rng = random.Random(seed)
    out = []
    for i in range(14):
        out.append(dict(
            x=rng.gauss(0, 7.5),
            size=rng.uniform(1.3, 3.2),
            trail=rng.uniform(5, 22),  # la estela que dejan al subir
            laps=1 if i % 3 else 2,  # alturas enteras por vuelta: la animación empalma
            phase=rng.uniform(0, 1),
            twinkle=rng.choice((1, 2, 3)),  # parpadeos por vuelta, enteros
            wobble=rng.uniform(0, math.tau),
            power=rng.uniform(0.55, 1.0),
        ))
    return out


def rays(seed):
    """Rayos finos y largos que suben despacio por el centro de la columna"""
    rng = random.Random(seed)
    return [dict(x=rng.uniform(-6, 6), length=rng.uniform(70, 130), width=rng.uniform(1.0, 1.8),
                 phase=rng.uniform(0, 1), power=rng.uniform(0.35, 0.6)) for _ in range(4)]


def layer(ms, rs, t, scale, power=1.0):
    """La columna en el momento t (0 a 1 de la vuelta), con el grosor por scale"""
    w, h = FW * SS, FH * SS
    img = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(img)
    # El haz: una línea suave en el centro que respira dos veces por vuelta
    beam = 0.45 + 0.15 * math.sin(math.tau * 2 * t)
    bw = 1.6 * scale * SS
    d.rectangle((w / 2 - bw / 2, 0, w / 2 + bw / 2, h), fill=int(255 * beam * power * 0.55))
    # Los rayos: suben una altura por vuelta
    for r in rs:
        head = ((r["phase"] - t) % 1.0) * h
        length = r["length"] * SS
        x = w / 2 + r["x"] * SS
        for shift in (-h, 0, h):
            top = head + shift
            if top > h or top + length < 0:
                continue
            steps = 20
            for k in range(steps):
                s0, s1 = k / steps, (k + 1) / steps
                fade = math.sin(math.pi * (s0 + s1) / 2)
                rw = max(1, round(r["width"] * scale * SS * (0.6 + 0.4 * fade)))
                d.line((x, top + s0 * length, x, top + s1 * length), fill=int(255 * r["power"] * power * fade),
                       width=rw)
    # Las motas: suben, con su estela debajo, y parpadean
    for m in ms:
        y = ((m["phase"] - m["laps"] * t) % 1.0) * h
        glint = 0.55 + 0.45 * math.sin(math.tau * (m["twinkle"] * t + m["phase"]))
        p = m["power"] * glint * power
        for shift in (-h, 0, h):
            cy = y + shift
            if cy < -40 * SS or cy > h + 40 * SS:
                continue
            cx = w / 2 + m["x"] * SS + 2.2 * SS * math.sin(math.tau * 2 * cy / h + m["wobble"])
            r = m["size"] * scale * SS / 2
            d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=int(255 * p))
            trail = m["trail"] * SS
            steps = 10
            for k in range(steps):
                s = (k + 1) / steps
                tw = max(1, round(2 * r * (1 - s) * 0.8))
                d.line((cx, cy + (s - 1 / steps) * trail, cx, cy + s * trail), fill=int(255 * p * (1 - s) * 0.7),
                       width=tw)
    return img


def fade_ends(img, edge=0.2):
    """Se apaga suave arriba y abajo, para que la luz aparezca y se vaya sin corte"""
    mask = Image.new("L", (1, img.size[1]))
    for y in range(img.size[1]):
        t = y / (img.size[1] - 1)
        e = min(t, 1 - t) / edge
        mask.putpixel((0, y), int(255 * min(1.0, e) ** 1.6))
    return ImageChops.multiply(img, mask.resize(img.size))


def frame(ms, rs, t):
    glow = ImageChops.add(stretch(layer(ms, rs, t, 4.0).filter(ImageFilter.GaussianBlur(4 * SS)), 2.6),
                          stretch(layer(ms, rs, t, 2.2).filter(ImageFilter.GaussianBlur(1.6 * SS)), 1.5))
    core = ImageChops.add(layer(ms, rs, t, 1.0).filter(ImageFilter.GaussianBlur(0.3 * SS)),
                          layer(ms, rs, t, 1.8, 0.45).filter(ImageFilter.GaussianBlur(0.8 * SS)))
    return [fade_ends(img).resize((FW, FH), Image.LANCZOS) for img in (glow, core)]


def sheets():
    ms, rs = motes(1717), rays(2525)
    glow_sheet = Image.new("L", (FW * COLS, FH * ROWS), 0)
    core_sheet = Image.new("L", (FW * COLS, FH * ROWS), 0)
    for n in range(FRAMES):
        glow, core = frame(ms, rs, n / FRAMES)
        x, y = (n % COLS) * FW, (n // COLS) * FH
        glow_sheet.paste(glow, (x, y))
        core_sheet.paste(core, (x, y))
    return white(glow_sheet), white(core_sheet)


# ---------------------------------------------------------------- Aureola

HW, HH = 256, 128  # un fotograma de la aureola
SQUASH = 0.36  # un círculo visto de lado: más ancho que alto
RX = 104  # radio en píxeles finales, a lo ancho
BEADS = 6  # cuentas de luz iguales: un sexto de vuelta por vuelta de la animación empalma


def ring_point(angle, radius=1.0):
    """Un punto del aro, visto desde la cámara (y hacia abajo)"""
    return (HW / 2 + RX * radius * math.cos(angle)) * SS, (HH / 2 + RX * SQUASH * radius * math.sin(angle)) * SS


def depth(angle):
    """Lo de delante (abajo) un poco más grueso y fuerte que lo de detrás"""
    return 0.7 + 0.3 * (1 + math.sin(angle)) / 2 * 2


def arc(d, a0, a1, width, power, steps=24):
    """Un trozo del aro, más grueso y fuerte delante, con las puntas redondas"""
    pts = [ring_point(a0 + (a1 - a0) * k / steps) for k in range(steps + 1)]
    for k, ((ax, ay), (bx, by)) in enumerate(zip(pts, pts[1:])):
        a = a0 + (a1 - a0) * (k + 0.5) / steps
        w = width * SS * depth(a)
        fill = int(255 * min(1.0, power * depth(a) / 1.3))
        d.line((ax, ay, bx, by), fill=fill, width=max(1, round(w)))
        r = w / 2
        d.ellipse((bx - r, by - r, bx + r, by + r), fill=fill)


def halo_layer(turn, scale, power=1.0):
    """El aro fino entero y las cuentas, giradas turn (0 a 1 de un sexto de vuelta)"""
    img = Image.new("L", (HW * SS, HH * SS), 0)
    d = ImageDraw.Draw(img)
    arc(d, 0, math.tau, 0.9 * scale, power * 0.45, 120)
    step = math.tau / BEADS
    for i in range(BEADS):
        a0 = i * step + turn * step
        arc(d, a0, a0 + step * 0.28, 2.4 * scale, power)
        # Una estela fina detrás de cada cuenta
        arc(d, a0 - step * 0.22, a0, 1.3 * scale, power * 0.55, 10)
    return img


def halo_frame(turn):
    glow = ImageChops.add(stretch(halo_layer(turn, 3.2).filter(ImageFilter.GaussianBlur(4 * SS)), 2.2),
                          stretch(halo_layer(turn, 1.8).filter(ImageFilter.GaussianBlur(1.4 * SS)), 1.3))
    core = ImageChops.add(halo_layer(turn, 1.0).filter(ImageFilter.GaussianBlur(0.3 * SS)),
                          halo_layer(turn, 1.7, 0.4).filter(ImageFilter.GaussianBlur(0.8 * SS)))
    return [img.resize((HW, HH), Image.LANCZOS) for img in (glow, core)]


def halo_sheets():
    glow_sheet = Image.new("L", (HW * COLS, HH * ROWS), 0)
    core_sheet = Image.new("L", (HW * COLS, HH * ROWS), 0)
    for n in range(FRAMES):
        glow, core = halo_frame(n / FRAMES)
        x, y = (n % COLS) * HW, (n // COLS) * HH
        glow_sheet.paste(glow, (x, y))
        core_sheet.paste(core, (x, y))
    return white(glow_sheet), white(core_sheet)


def soft(w, h, sx, sy):
    """Una campana suave que llega a cero en los bordes"""
    alpha = Image.new("L", (w, h))
    for y in range(h):
        for x in range(w):
            dx, dy = (x + 0.5) / w * 2 - 1, (y + 0.5) / h * 2 - 1
            bell = math.exp(-(dx * dx) / sx - (dy * dy) / sy)
            edge = max(0.0, 1 - dx * dx) * max(0.0, 1 - dy * dy)
            alpha.putpixel((x, y), int(255 * bell * edge))
    return white(alpha)


if __name__ == "__main__":
    media = Path(sys.argv[1])
    glow, core = sheets()
    glow.save(media / "light_glow.tga")
    core.save(media / "light_core.tga")
    glow, core = halo_sheets()
    glow.save(media / "halo_glow.tga")
    core.save(media / "halo_core.tga")
    soft(64, 256, 0.16, 0.3).save(media / "proc_aura.tga")
    soft(128, 128, 0.22, 0.22).save(media / "proc_spot.tga")
    print("light_glow, light_core, halo_glow, halo_core, proc_aura, proc_spot")
