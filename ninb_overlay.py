import ctypes
import json
import math
import os
import re
import signal
import subprocess
import sys
import threading
import time
import traceback
import urllib.request

from PIL import Image, ImageDraw, ImageFont

API = "http://127.0.0.1:52533/api/v1"
FONT = "JetBrainsMono Nerd Font"

WHITE = "FFFFFF"
GRAY = "8C8C8C"
NEGATIVE = "CC6E72"
ADJUST_POSITIVE = "75CC6C"
ADJUST_NEGATIVE = "CC6E72"
LOW = (247, 51, 51)
MID = (255, 189, 43)
HIGH = (0, 206, 41)
SEVERITY_COLORS = {"INFO": (55, 156, 237), "WARNING": (237, 184, 13), "ERROR": LOW}
SPAN = re.compile(r"<span[^>]*color:\s*#([0-9A-Fa-f]{6})[^>]*>(.*?)</span>")

BLIND_EVALUATIONS = {
    "EXCELLENT": ("excellent", 1.0),
    "HIGHROLL_GOOD": ("good for highroll", 0.9),
    "HIGHROLL_OKAY": ("okay for highroll", 0.7),
    "BAD_BUT_IN_RING": ("bad, but in ring", 0.5),
    "BAD": ("bad", 0.2),
    "NOT_IN_RING": ("not in any ring", 0.0),
}


def hex_color(rgb):
    return "%02X%02X%02X" % tuple(round(c) for c in rgb)


def gradient_color(value):
    if value < 0.5:
        a, b, t = LOW, MID, value * 2
    else:
        a, b, t = MID, HIGH, value * 2 - 1
    return hex_color(a[i] + (b[i] - a[i]) * t for i in range(3))


class Layout:
    def __init__(self, font):
        self.font = font
        self.rows = []
        self.icons = []

    def length(self, segments):
        return sum(self.font.getlength(text) for text, _ in segments)

    def width(self):
        return max((x + self.font.getlength(text) for row in self.rows for x, text, _ in row), default=0)

    # severity icon, then the text wrapped to max_width
    def message(self, severity, text, max_width):
        indent = self.font.size * 1.4
        parts = SPAN.split(text)
        words = [(word, WHITE) for word in parts[0].split()]
        for i in range(1, len(parts), 3):
            words += [(word, parts[i]) for word in parts[i + 1].split()]
            words += [(word, WHITE) for word in parts[i + 2].split()]
        lines = [[]]
        for word, color in words:
            segment = (f" {word}" if lines[-1] else word, color)
            if lines[-1] and indent + self.length(lines[-1] + [segment]) > max_width:
                lines.append([(word, color)])
            else:
                lines[-1].append(segment)
        self.icons.append((len(self.rows), severity))
        for line in lines:
            self.line(*line, x=indent)

    def line(self, *segments, x=0):
        items = []
        for text, color in segments:
            items.append((x, text, color))
            x += self.font.getlength(text)
        self.rows.append(items)

    # all columns but the last are centered
    def table(self, headers, rows):
        gap = self.font.size * 1.2
        widths = [
            max([self.length([(header, None)])] + [self.length(row[i]) for row in rows])
            for i, header in enumerate(headers)
        ]
        starts = [sum(widths[:i]) + gap * i for i in range(len(widths))]
        last = len(headers) - 1

        def place(i, segments):
            x = starts[i] + (0 if i == last else (widths[i] - self.length(segments)) / 2)
            items = []
            for text, color in segments:
                items.append((x, text, color))
                x += self.font.getlength(text)
            return items

        self.rows.append([item for i, header in enumerate(headers) for item in place(i, [(header, GRAY)])])
        for row in rows:
            self.rows.append([item for i, cell in enumerate(row) for item in place(i, cell)])

    def draw(self, opacity):
        pad_x, pad_y = round(self.font.size * 0.6), round(self.font.size * 0.25)
        line_h = round(self.font.size * 1.3)
        size = (math.ceil(self.width()) + 2 * pad_x, (len(self.rows) - 1) * line_h + round(self.font.size * 1.2) + 2 * pad_y)

        text = Image.new("RGBA", size, (0, 0, 0, 0))
        draw = ImageDraw.Draw(text)
        for r, row in enumerate(self.rows):
            for x, segment, color in row:
                draw.text((pad_x + x, pad_y + r * line_h), segment, font=self.font, fill="#" + color,
                          stroke_width=1, stroke_fill="#000000")
        icon = self.font.size
        for r, severity in self.icons:
            x, y = pad_x, pad_y + r * line_h + round(self.font.size * 0.1)
            color = SEVERITY_COLORS.get(severity, SEVERITY_COLORS["INFO"])
            if severity == "WARNING":
                draw.polygon([(x + icon / 2, y), (x + icon, y + icon), (x, y + icon)], fill=color)
                symbol, symbol_y = "!", y + icon * 0.62
            else:
                draw.ellipse([x, y, x + icon, y + icon], fill=color)
                symbol, symbol_y = "!" if severity == "ERROR" else "i", y + icon / 2
            draw.text((x + icon / 2, symbol_y), symbol, font=self.font.font_variant(size=round(icon * 0.7)),
                      fill="#000000", anchor="mm")
        return Image.alpha_composite(Image.new("RGBA", size, (0, 0, 0, round(opacity * 255))), text)


def coords(x, z):
    return [(f"({x}, ", NEGATIVE if x < 0 else WHITE), (f"{z})", NEGATIVE if z < 0 else WHITE)]


def get(query):
    with urllib.request.urlopen(f"{API}/{query}", timeout=1) as resp:
        return json.load(resp)


def render(data, messages, font, max_predictions, show_throws):
    layout = Layout(font)
    result = data["resultType"]

    if result == "TRIANGULATION":
        player = data.get("playerPosition") or {}
        scale = 8 if player.get("isInNether") else 1
        rows = []
        for p in data["predictions"][:max_predictions]:
            x, z = p["chunkX"] * 16 + 4, p["chunkZ"] * 16 + 4
            angle_cell = []
            if "xInOverworld" in player:
                angle = -math.degrees(math.atan2(x - player["xInOverworld"], z - player["zInOverworld"]))
                turn = (angle - player["horizontalAngle"] + 180) % 360 - 180
                arrow = "->" if turn > 0 else "<-"
                angle_cell = [
                    (f"{angle:.2f} ", WHITE),
                    (f"({arrow} {abs(turn):.1f})", gradient_color(1 - abs(turn) / 180)),
                ]
            rows.append([
                coords(x, z),
                [(f"{p['certainty'] * 100:.1f}%", gradient_color(p["certainty"]))],
                [(str(math.floor(p["overworldDistance"] / scale)), WHITE)],
                coords(p["chunkX"] * 2, p["chunkZ"] * 2),
                angle_cell,
            ])

        # last throw angle and how many times it was adjusted
        if not show_throws and data["eyeThrows"]:
            last = data["eyeThrows"][-1]
            increments = last.get("correctionIncrements", 0)
            info = [(f"{last['angleWithoutCorrection']:.2f}", GRAY)]
            if increments:
                info.append((f"{increments:+d}", ADJUST_POSITIVE if increments > 0 else ADJUST_NEGATIVE))
            rows.append([[], [], [], [], info])

        layout.table(["Location", "%", "Dist.", "Nether", "Angle"], rows)

        if show_throws and data["eyeThrows"]:
            layout.rows.append([])
            layout.table(["x", "z", "Angle", "Error"], [
                [
                    [(f"{t['xInOverworld']:.2f}", WHITE)],
                    [(f"{t['zInOverworld']:.2f}", WHITE)],
                    [(f"{t['angle']:.2f}", WHITE)],
                    [(f"{t['error']:.4f}", WHITE)],
                ]
                for t in data["eyeThrows"]
            ])

    elif result == "FAILED":
        layout.line(("Could not determine the stronghold chunk.", hex_color(LOW)))

    elif result == "BLIND":
        blind = get("blind")["blindResult"]
        text, score = BLIND_EVALUATIONS.get(blind["evaluation"], ("unknown", 0.0))
        layout.line(("Blind coords ", GRAY), (f"{round(blind['xInNether'])}, {round(blind['zInNether'])}", WHITE))
        layout.line((text, gradient_color(score)))
        layout.line((
            f"{blind['highrollProbability'] * 100:.1f}% chance of <{round(blind['highrollThreshold'])} block blind",
            WHITE,
        ))

    elif result == "DIVINE":
        divine = get("divine")["divineResult"]
        layout.line(("Fossil ", GRAY), (str(divine["fossilXCoordinate"]), WHITE))
        layout.line(("Safe ", GRAY), (divine["formattedSafeCoords"], WHITE))
        layout.line(("Highroll ", GRAY), (divine["formattedHighrollCoords"], WHITE))

    width = layout.width() or font.size * 25
    for m in messages:
        layout.message(m["severity"], m["message"], width)

    return layout


def write(path, text):
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        f.write(text)
    os.replace(tmp, path)


# Ninjabrain Bot can't auto reset on linux, so press its reset hotkey on the Xwayland display it runs on
def press_key(name):
    x11 = ctypes.CDLL("libX11.so.6")
    xtst = ctypes.CDLL("libXtst.so.6")
    x11.XOpenDisplay.restype = ctypes.c_void_p
    x11.XStringToKeysym.restype = ctypes.c_ulong
    x11.XKeysymToKeycode.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
    x11.XCloseDisplay.argtypes = [ctypes.c_void_p]
    xtst.XTestFakeKeyEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]
    display = x11.XOpenDisplay(None)
    if not display:
        return
    code = x11.XKeysymToKeycode(display, x11.XStringToKeysym(name.encode()))
    xtst.XTestFakeKeyEvent(display, code, 1, 0)
    xtst.XTestFakeKeyEvent(display, code, 0, 0)
    x11.XCloseDisplay(display)


def load_font(size):
    path = subprocess.run(["fc-match", "-f", "%{file}", FONT], capture_output=True, text=True).stdout
    return ImageFont.truetype(path, size)


# a config reload starts a new instance, so stop the old one
def replace_previous(pid_path):
    try:
        with open(pid_path) as f:
            pid = int(f.read())
        with open(f"/proc/{pid}/cmdline", "rb") as f:
            if b"ninb_overlay.py" in f.read():
                os.kill(pid, signal.SIGTERM)
    except (OSError, ValueError):
        pass
    with open(pid_path, "w") as f:
        f.write(str(os.getpid()))


# calls on_data with every event of the query, and with None when Ninjabrain Bot is gone
def listen(query, on_data):
    while True:
        try:
            with urllib.request.urlopen(f"{API}/{query}/events") as resp:
                for raw in resp:
                    line = raw.decode().strip()
                    if line.startswith("data:"):
                        on_data(json.loads(line[5:]))
        except OSError:
            pass
        except Exception:
            traceback.print_exc()
        on_data(None)
        time.sleep(1)


# writes the overlay to png_path, then "<version> <width> <height>" (or nothing to hide it) to state_path
def main():
    if len(sys.argv) > 7:
        signal.signal(signal.SIGUSR1, lambda *_: press_key(sys.argv[7]))
    state_path, png_path = sys.argv[1], sys.argv[2]
    font = load_font(int(sys.argv[3]))
    opacity, max_predictions, show_throws = float(sys.argv[4]), int(sys.argv[5]), sys.argv[6] == "1"

    replace_previous(state_path + ".pid")
    write(state_path, "")

    lock = threading.Lock()
    data = {"stronghold": None, "information-messages": None}
    last, version = ([], []), 0

    def update(query, value):
        nonlocal last, version
        with lock:
            data[query] = value
            stronghold = data["stronghold"] or {"resultType": "NONE"}
            messages = (data["information-messages"] or {}).get("informationMessages", [])
            layout = render(stronghold, messages, font, max_predictions, show_throws)
            if (layout.rows, layout.icons) == last:
                return
            last = (layout.rows, layout.icons)
            if not layout.rows:
                write(state_path, "")
                return
            image = layout.draw(opacity)
            image.save(png_path + ".tmp.png")
            os.replace(png_path + ".tmp.png", png_path)
            version += 1
            write(state_path, f"{version} {image.width} {image.height}")

    # the stronghold listener stays on the main thread, where the reset signal is handled
    threading.Thread(target=listen, args=("information-messages", lambda v: update("information-messages", v)),
                     daemon=True).start()
    listen("stronghold", lambda v: update("stronghold", v))


if __name__ == "__main__":
    main()
