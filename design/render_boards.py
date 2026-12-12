from functools import lru_cache
from math import cos, pi, sin
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps


OUT = Path(__file__).resolve().parents[1] / "artifacts" / "ui-review"
SCALE = 2
INK = "#302743"
MUTED = "#685E7B"
CREAM = "#FFF9EB"
WHITE = "#FFFFFF"
PURPLE = "#694BB0"
LAVENDER = "#EEE5FF"
CORAL = "#EC6269"
RED = "#C6334F"


def px(value):
    return round(value * SCALE)


@lru_cache
def font(size, bold):
    name = "msyhbd.ttc" if bold else "msyh.ttc"
    return ImageFont.truetype(str(Path("C:/Windows/Fonts") / name), px(size))


class Canvas:
    def __init__(self, w, h, background=None):
        self.image = Image.new("RGBA", (px(w), px(h)), background)
        self.draw = ImageDraw.Draw(self.image)

    def box(self, x, y, w, h, fill, r=0, outline=None, width=1):
        bounds = tuple(map(px, (x, y, x + w - .5, y + h - .5)))
        self.draw.rounded_rectangle(bounds, px(r), fill=fill, outline=outline, width=px(width))

    def oval(self, x, y, w, h, fill, outline=None, width=1):
        bounds = tuple(map(px, (x, y, x + w, y + h)))
        self.draw.ellipse(bounds, fill=fill, outline=outline, width=px(width))

    def line(self, points, fill, width=2):
        points = [(px(x), px(y)) for x, y in points]
        self.draw.line(points, fill=fill, width=px(width), joint="curve")
        for x, y in (points[0], points[-1]):
            r = px(width) / 2
            self.draw.ellipse((x-r, y-r, x+r, y+r), fill=fill)

    def poly(self, points, fill, outline=None, width=1):
        self.draw.polygon([(px(x), px(y)) for x, y in points], fill=fill)
        if outline:
            self.line([*points, points[0]], outline, width)

    def arc(self, x, y, w, h, start, end, color, width=2):
        self.draw.arc(tuple(map(px, (x, y, x+w, y+h))), start, end, fill=color, width=px(width))

    def text(self, x, y, value, size, color=INK, bold=False, align="lm"):
        self.draw.text((px(x), px(y)), value, font=font(size, bold), fill=color, anchor=align)

    def paste(self, image, x, y, w, h, radius=0):
        image = ImageOps.fit(image, (px(w), px(h)), method=Image.Resampling.LANCZOS)
        if radius:
            mask = Image.new("L", image.size)
            ImageDraw.Draw(mask).rounded_rectangle((0, 0, image.width-1, image.height-1), px(radius), fill=255)
            image.putalpha(mask)
        self.image.alpha_composite(image, (px(x), px(y)))

    def star(self, x, y, radius, color, count=4):
        vertices = []
        for point in range(count * 2):
            angle = point * pi / count - pi / 2
            distance = radius if point % 2 == 0 else radius * .38
            vertices.append((x + cos(angle)*distance, y + sin(angle)*distance))
        self.poly(vertices, color)


@lru_cache
def label_image(value, size=25, color=INK):
    font_spec = font(size, True)
    bounds = ImageDraw.Draw(Image.new("RGBA", (1, 1))).textbbox((0, 0), value, font=font_spec)
    width = max(1, bounds[2] - bounds[0] + px(12))
    height = max(1, bounds[3] - bounds[1] + px(10))
    c = Canvas(width / SCALE, height / SCALE)
    c.draw.text((px(6), px(5)), value, font=font_spec, fill=color, anchor="lt")
    return c.image


def smile(c, x, y, color=INK):
    c.oval(x-10, y-2, 4, 5, color)
    c.oval(x+6, y-2, 4, 5, color)
    c.arc(x-5, y, 10, 8, 15, 165, color, 1.5)


@lru_cache
def icon(kind):
    if kind == "play":
        c = Canvas(28, 28)
        c.poly([(9, 4), (24, 14), (9, 24)], WHITE)
        return c.image
    if kind == "calculator":
        c = Canvas(100, 100)
        c.box(12, 17, 76, 67, "#FFFDF8", 15, "#4D3A67", 4)
        c.box(20, 25, 60, 22, "#E9DEFF", 7)
        for row in range(3):
            for col in range(3):
                c.box(22 + col * 19, 52 + row * 8, 13, 6, "#8C72D2", 2)
        c.star(87, 14, 8, "#F0AF54")
        return c.image

    c = Canvas(100, 100)
    edge = "#4D3A67"
    if kind == "photo":
        c.box(22, 16, 31, 24, "#FFC79E", 8, edge, 3)
        c.box(11, 33, 78, 52, WHITE, 15, WHITE, 5)
        c.box(11, 28, 78, 52, "#FFAA99", 15, edge, 3)
        c.box(19, 36, 18, 8, "#FFF2BD", 4)
        c.oval(33, 32, 41, 41, "#FDE2BC", edge, 3)
        c.oval(40, 39, 27, 27, "#8166C6", edge, 2)
        c.oval(45, 43, 8, 8, WHITE)
        c.oval(55, 55, 4, 4, "#C9ABEF")
        c.star(87, 19, 9, "#E47E4C")
        c.star(80, 9, 4, "#E47E4C")
    elif kind == "video":
        c.oval(12, 18, 25, 26, "#FFCF7B", edge, 3)
        c.oval(35, 10, 32, 32, "#FFDE94", edge, 3)
        c.oval(21, 26, 7, 7, "#9971BD")
        c.oval(46, 21, 10, 10, "#9971BD")
        c.poly([(65, 46), (87, 34), (91, 37), (91, 75), (87, 78), (65, 64)], "#B58DF0", edge, 3)
        c.box(11, 39, 60, 45, "#AD9AF7", 13, edge, 3)
        c.box(19, 47, 30, 27, "#D9EFFF", 8)
        smile(c, 34, 58)
        c.oval(53, 49, 8, 8, "#B52853")
        c.star(83, 19, 8, "#7B61C2")
    elif kind == "album":
        c.box(29, 17, 59, 62, "#FFDBA6", 11, edge, 3)
        c.box(11, 26, 69, 61, "#FFFEF9", 11, edge, 3)
        c.box(19, 34, 53, 39, "#BDEBFB", 5)
        c.oval(48, 39, 12, 12, "#FFCE66")
        c.poly([(20, 68), (35, 52), (48, 65), (57, 56), (71, 69), (71, 73), (20, 73)], "#7ACAA1")
        c.line([(29, 79), (48, 79)], "#D1BFE3", 2)
        c.star(87, 14, 9, "#9B65C5")
    elif kind == "home":
        c.box(24, 43, 51, 42, "#FFE18B", 9, edge, 4)
        c.poly([(13, 50), (50, 16), (87, 50), (79, 56), (50, 31), (21, 56)], "#F0A8CB", edge, 4)
        c.box(41, 59, 18, 26, "#BDA2F4", 5, edge, 3)
    elif kind == "flip":
        c.box(32, 37, 36, 29, "#AFA4F2", 8, edge, 4)
        c.oval(44, 45, 12, 12, WHITE, edge, 2)
        c.arc(17, 18, 66, 65, 191, 330, PURPLE, 7)
        c.arc(17, 18, 66, 65, 11, 150, PURPLE, 7)
        c.poly([(74, 24), (88, 39), (69, 42)], PURPLE)
        c.poly([(26, 77), (12, 62), (31, 59)], PURPLE)
    elif kind == "trash":
        c.box(29, 38, 42, 45, "#FFC9CF", 8, RED, 4)
        c.line([(23, 32), (77, 32)], RED, 6)
        c.line([(42, 24), (58, 24)], RED, 5)
        c.line([(43, 48), (43, 70)], RED, 3)
        c.line([(57, 48), (57, 70)], RED, 3)
    elif kind == "back":
        c.oval(12, 13, 76, 76, "#E9DEFF", "#9B7CD3", 3)
        c.line([(69, 50), (29, 50)], edge, 15)
        c.line([(46, 33), (29, 50), (46, 67)], edge, 15)
        c.line([(69, 50), (29, 50)], "#FFFDF8", 9)
        c.line([(46, 33), (29, 50), (46, 67)], "#FFFDF8", 9)
        c.star(75, 26, 9, "#F4B858")
    return c.image


def cloud(c, x, y, scale=1, fill="#FCFCF8"):
    c.box(x, y+13*scale, 73*scale, 17*scale, fill, 9*scale)
    c.oval(x+10*scale, y+7*scale, 28*scale, 20*scale, fill)
    c.oval(x+24*scale, y, 28*scale, 26*scale, fill)
    c.oval(x+44*scale, y+8*scale, 21*scale, 20*scale, fill)


@lru_cache
def rabbit():
    c = Canvas(170, 180)
    edge = "#705087"
    shell = "#FFF0F6"
    c.oval(26, 148, 118, 22, "#A495C4")
    c.box(48, 83, 77, 75, shell, 32, edge, 3)
    c.oval(54, 111, 67, 44, "#D9C1F9")
    c.oval(28, 125, 34, 25, shell, edge, 3)
    c.oval(108, 125, 34, 25, shell, edge, 3)
    c.oval(41, 10, 31, 76, shell, edge, 3)
    c.oval(89, 6, 30, 76, shell, edge, 3)
    c.oval(50, 19, 13, 49, "#F7A7C3")
    c.oval(97, 15, 13, 49, "#F7A7C3")
    c.oval(27, 55, 113, 81, shell, edge, 3)
    c.oval(43, 95, 16, 9, "#FAB6CC")
    c.oval(106, 95, 16, 9, "#FAB6CC")
    c.oval(57, 85, 7, 10, INK)
    c.oval(104, 85, 7, 10, INK)
    c.oval(80, 95, 8, 6, "#C976A0")
    c.arc(73, 98, 12, 10, 20, 150, edge, 1.5)
    c.arc(84, 98, 12, 10, 20, 150, edge, 1.5)
    c.oval(43, 141, 36, 21, shell, edge, 3)
    c.oval(92, 141, 36, 21, shell, edge, 3)
    c.star(123, 65, 12, "#FFC95D", 5)
    return c.image


def flower(c, x, y, size, petal="#FFF7E3"):
    c.line([(x, y), (x-2, y+size*1.65)], "#4A9069", 2)
    for angle in (0, 72, 144, 216, 288):
        radians = angle*pi/180
        c.oval(x+cos(radians)*size*.49-size*.33, y+sin(radians)*size*.49-size*.33, size*.66, size*.66, petal)
    c.oval(x-size*.34, y-size*.34, size*.68, size*.68, "#F9AE55")


@lru_cache
def scene(kind):
    sky, hill, grass = {
        "rabbit": ("#B9E5F9", "#78C9A5", "#B0DF86"),
        "kite": ("#CDCCFC", "#A9A3EA", "#A4DBAA"),
        "duck": ("#AFDFF5", "#8DCFB1", "#97D4E7"),
        "sun": ("#FFE1B5", "#F4B5AF", "#ECCC82"),
        "flower": ("#CBEAD9", "#9CCBAA", "#D9E8A0"),
        "house": ("#DDCFF6", "#AFA2D7", "#B7DFA5"),
    }[kind]
    c = Canvas(320, 442, sky)
    c.oval(220, 99, 57, 57, "#FFD47E")
    cloud(c, 11, 106, 1.05)
    cloud(c, 139, 80, .64)
    cloud(c, 223, 189, .93)
    c.oval(-122, 228, 362, 236, hill)
    c.oval(156, 242, 311, 230, "#89D2AE")
    c.oval(-100, 299, 511, 240, grass)
    if kind == "rabbit":
        c.paste(rabbit(), 64, 157, 194, 208)
        flower(c, 40, 346, 10)
        flower(c, 271, 334, 13, "#FFD0D7")
        flower(c, 259, 383, 8)
        c.star(53, 241, 11, "#FFF2AD")
        c.star(268, 224, 8, WHITE)
    elif kind == "kite":
        c.line([(159, 230), (147, 281), (184, 310), (167, 367)], "#6B5B94", 3)
        c.poly([(160, 120), (216, 173), (158, 239), (104, 171)], "#FFB4AE", "#6B5B94", 3)
        c.poly([(160, 124), (210, 174), (158, 183)], "#FFE395")
        c.poly([(105, 173), (158, 183), (158, 233)], "#86D7BF")
        c.poly([(135, 288), (155, 298), (137, 308)], "#FFADBD")
        c.poly([(176, 335), (195, 325), (195, 348)], "#FFE097")
        c.star(85, 139, 12, WHITE)
    elif kind == "duck":
        c.oval(51, 329, 214, 36, "#54BAD7")
        c.oval(79, 241, 142, 92, "#FFD478", "#B7714E", 3)
        c.oval(141, 183, 80, 82, "#FFE285", "#B7714E", 3)
        c.oval(202, 221, 32, 15, "#EC8659")
        c.oval(190, 209, 7, 9, INK)
        c.oval(109, 265, 68, 40, "#FFC36B")
        c.arc(37, 271, 44, 14, 10, 170, WHITE, 2)
    elif kind == "sun":
        for angle in range(0, 360, 30):
            t = angle*pi/180
            c.line([(160+cos(t)*68, 227+sin(t)*68), (160+cos(t)*83, 227+sin(t)*83)], "#E39350", 4)
        c.oval(109, 176, 102, 102, "#FFD06D", "#D9894F", 3)
        smile(c, 160, 227)
    elif kind == "flower":
        flower(c, 160, 240, 58, "#FFC2DB")
        flower(c, 75, 296, 26, WHITE)
        flower(c, 242, 296, 30, "#DCBBFF")
    else:
        c.paste(icon("home"), 75, 142, 170, 170)
        flower(c, 55, 308, 16)
        flower(c, 244, 319, 18, "#FAB9D6")
    return c.image


def play(c, x, y, radius, bg="#4A396B", fg=WHITE):
    c.oval(x-radius, y-radius, radius*2, radius*2, bg)
    c.poly([(x-radius*.24, y-radius*.43), (x+radius*.45, y), (x-radius*.24, y+radius*.43)], fg)


def home_screen():
    c = Canvas(320, 568, CREAM)
    c.oval(-64, 6, 445, 250, "#E9DDFA")
    c.oval(-70, 521, 252, 97, "#F9EAC2")
    c.oval(198, 525, 190, 95, "#E1EFD1")
    cloud(c, 20, 85, .64, "#F8F0FF")
    cloud(c, 242, 120, .63, "#F7F0FF")
    for x, y, r, color in [(45, 46, 10, "#EEA5B9"), (257, 66, 13, "#F7BB57"),
                            (70, 144, 7, "#9D7DD0"), (274, 166, 6, "#B091D9")]:
        c.star(x, y, r, color)
    c.paste(rabbit(), 118, 36, 84, 92)
    c.text(160, 151, "小小手机", 32, INK, True, "mm")
    for y, kind, value, fill, edge, tint in [
        (219, "photo", "相机", "#FFE1D7", "#EEACAA", "#AB4258"),
        (325, "album", "相册", "#DFF2E4", "#ADCDB8", "#356C59"),
        (431, "calculator", "计算器", "#E5DEFF", "#C8B4EF", "#6743A5"),
    ]:
        c.box(20, y+5, 280, 91, edge, 24)
        c.box(20, y, 280, 91, fill, 24, WHITE, 2)
        c.paste(icon(kind), 36, y+3, 82, 82)
        c.text(132, y+45, value, 27, INK, True)
        c.oval(243, y+27, 37, 37, "#FFFDFC")
        c.line([(257, y+38), (265, y+46), (257, y+54)], tint, 2.5)
    return c.image


def capture_screen(mode, scene_kind=None, show_timer=True):
    is_photo = mode == "photo"
    recording = mode == "recording"
    c = Canvas(320, 568, LAVENDER)
    c.paste(scene(scene_kind or ("rabbit" if is_photo else "kite")), 0, 0, 320, 568)
    if recording:
        c.box(121, 12, 78, 38, "#A82349", 19)
        if show_timer:
            c.text(160, 31, "00:08", 16, WHITE, True, "mm")
    button_color = "#DED7E7" if recording else "#FFF8F1"
    c.box(226, 9, 80, 44, button_color, 15)
    c.paste(icon("video" if is_photo else "photo"), 234, 19, 24, 24)
    c.text(280, 31, "去摄像" if is_photo else "去拍照", 11, INK, True, "mm")
    for x, y, sx, sy in [(112, 171, 1, 1), (208, 171, -1, 1), (112, 269, 1, -1), (208, 269, -1, -1)]:
        c.line([(x, y+sy*10), (x, y), (x+sx*10, y)], WHITE, 2)
    c.box(22, 458, 54, 54, WHITE, 14)
    c.paste(scene("rabbit"), 25, 461, 48, 48, 11)
    c.paste(icon("flip"), 235, 444, 64, 64)
    c.oval(120, 442, 80, 80, "#D9C6F3")
    c.oval(121, 438, 78, 78, "#4D3A6E")
    c.oval(126, 443, 68, 68, WHITE)
    if is_photo:
        c.oval(131, 448, 58, 58, WHITE, "#DED3F1", 2)
    elif recording:
        c.box(143, 460, 34, 34, RED, 7)
    else:
        c.oval(132, 449, 56, 56, RED)
    caption = "拍照" if is_photo else ("停止录像" if recording else "开始录像")
    for x, y, label in ((49, 528, "相册"), (271, 528, "翻转"), (160, 541, caption)):
        c.text(x, y + 1, label, 14, INK, True, "mm")
        c.text(x, y, label, 14, WHITE, True, "mm")
    return c.image


def gallery_screen(empty=False, capture_mode=None):
    c = Canvas(320, 568, "#FAF4FE")
    c.text(160, 31, "相册", 22, INK, True, "mm")
    c.line([(16, 62), (304, 62)], "#E7DAF2", 1)
    if capture_mode:
        is_photo = capture_mode == "photo"
        c.box(226, 9, 80, 44, "#FBECE6" if is_photo else "#F1EAFB", 15)
        c.paste(icon(capture_mode), 234, 19, 24, 24)
        c.text(280, 31, "回拍照" if is_photo else "回录像", 11, INK, True, "mm")
    if empty:
        c.oval(72, 150, 176, 176, "#EEE0FC")
        c.paste(icon("album"), 94, 171, 132, 132)
        c.star(72, 197, 11, "#EAA2BE")
        c.star(241, 169, 10, "#F3BE65")
        c.text(160, 348, "还没有照片或视频", 19, INK, True, "mm")
        if not capture_mode:
            c.box(82, 395, 156, 56, "#E0F1DB", 18, "#B9D4B3", 1)
            c.paste(icon("photo"), 97, 402, 40, 40)
            c.text(147, 423, "去拍照", 17, INK, True)
        return c.image
    for y, label, items in [(75, "今天", ("rabbit", "kite", "duck")), (220, "昨天", ("sun", "flower", "house"))]:
        c.text(17, y, label, 17, INK, True)
        for index, kind in enumerate(items):
            x = 16 + 99*index
            c.box(x, y+22, 91, 94, WHITE, 14)
            c.paste(scene(kind), x+3, y+25, 85, 88, 11)
            if kind in ("kite", "house"):
                play(c, x+16, y+97, 9)
    return c.image


def detail_screen(video=False, confirm=False):
    c = Canvas(320, 568, "#000000")
    c.paste(scene("kite" if video else "rabbit"), 0, 0, 320, 568)
    for x, kind, label, fill in ((12, "back", "返回", WHITE), (258, "trash", "删除", "#FFE4E6")):
        c.box(x, 9, 49, 49, fill, 15)
        c.paste(icon(kind), x + 9.5, 12, 30, 30)
        c.text(x + 24.5, 48, label, 11, INK, True, "mm")
    if video:
        c.oval(132, 256, 56, 56, "#4A396B")
        c.paste(icon("play"), 146, 270, 28, 28)
        overlay = Canvas(320, 568)
        overlay.box(12, 510, 296, 44, "#000000AD", 15)
        c.image.alpha_composite(overlay.image)
        c.text(22, 532, "00:00", 12, WHITE)
        c.text(298, 532, "00:08", 12, WHITE, align="rm")
        c.line([(65, 532), (255, 532)], "#D6C6EA", 4)
        c.oval(61, 527, 10, 10, WHITE)
    return c.image


def board(name, title, deck, screens):
    c = Canvas(1120, 780, "#F6F2FC")
    c.oval(942, -102, 277, 256, "#EAE0F8")
    c.star(1007, 61, 20, "#BC9CDF")
    c.star(1044, 88, 11, "#E7AEC7")
    c.text(38, 32, "KIDSIOS   /   产品设计稿", 13, PURPLE, True)
    c.text(38, 69, title, 32, INK, True)
    c.text(38, 108, deck, 15, MUTED)
    for index, (label, note, screen) in enumerate(screens):
        x = 38 + index*354
        shadow = Canvas(1120, 780)
        shadow.box(x+1, 145, 336, 584, "#38235C36", 31)
        c.image.alpha_composite(shadow.image.filter(ImageFilter.GaussianBlur(px(10))))
        c.box(x, 139, 336, 584, "#3C2B55", 29)
        status = Canvas(320, 568)
        status.image.alpha_composite(screen)
        if label == "首页":
            status.text(48, 18, "09:41", 14, "#514362", True, "mm")
            status.box(261, 11, 39, 15, None, 4, "#514362", 1)
            status.box(301, 16, 2, 5, "#514362", 1)
            for i in range(5):
                status.box(264 + i * 7, 14, 5, 9, "#5DAA72" if i < 4 else "#E4D8EF", 1.5)
        c.paste(status.image, x+8, 147, 320, 568, 22)
        c.text(x+167, 744, label, 16, INK, True, "mm")
        c.text(x+167, 766, note, 12, MUTED, False, "mm")
    c.image.convert("RGB").save(OUT / name, optimize=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    board("01-home-photo.png", "从首页开始拍照", "iPhone 5 全屏稿 · 320 × 568 pt · 大触区配图标和短词", [
        ("首页", "相机、相册和计算器三个入口", home_screen()),
        ("拍照", "白色圆形快门 · 左下最近一张 · 右下翻转", capture_screen("photo")),
        ("相册网格", "按时间倒序 · 点右上角回拍照", gallery_screen(capture_mode="photo")),
    ])
    board("02-video.png", "录像与回放", "按 Home 键回首页。开始录制后出现计时，快门变成红色方块。", [
        ("等待录像", "红色圆形按钮 · 开始录像", capture_screen("ready")),
        ("正在录像", "红色圆角方形按钮 · 停止录像", capture_screen("recording")),
        ("视频预览", "点中间播放 · 进度条浮在画面上", detail_screen(video=True)),
    ])
    board("03-album.png", "查看和删除照片", "空相册提供拍照入口。预览页使用垃圾桶图标删除。", [
        ("空相册", "点「去拍照」直接打开相机", gallery_screen(empty=True)),
        ("照片预览", "左右滑动切换 · 左上返回", detail_screen()),
    ])
    board("04-album-return.png", "从相册一键回到拍摄", "从拍摄页打开相册，右上角显示原来的拍摄模式。按 Home 键回首页。", [
        ("从拍照页进入", "点相机图标，回到拍照取景", gallery_screen(capture_mode="photo")),
        ("从录像页进入", "点摄像机图标，回到待录像", gallery_screen(capture_mode="video")),
        ("从首页进入", "按 Home 键回首页", gallery_screen()),
    ])
