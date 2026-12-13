import ctypes
import math
import os
import random
import sys
import threading
import tkinter as tk
from tkinter import ttk, messagebox
import winreg

try:
    import pystray
    from PIL import Image, ImageDraw
except Exception:
    pystray = None
    Image = ImageDraw = None

APP_NAME = "SNOWATMOSFER"
CONFIG_KEY = r"Software\SNOWATMOSFER"
TRANSPARENT = "#ff00ff"

def resource_path(name):
    base = getattr(sys, "_MEIPASS", os.path.dirname(os.path.abspath(__file__)))
    return os.path.join(base, name)

class SnowOverlay:
    def __init__(self, app):
        self.app = app
        self.root = tk.Toplevel(app.root)
        self.root.withdraw()
        self.root.overrideredirect(True)
        self.root.configure(bg=TRANSPARENT)
        self.root.attributes("-transparentcolor", TRANSPARENT)
        self.canvas = tk.Canvas(self.root, bg=TRANSPARENT, highlightthickness=0, bd=0)
        self.canvas.pack(fill="both", expand=True)
        self.width = self.root.winfo_screenwidth()
        self.height = self.root.winfo_screenheight()
        self.root.geometry(f"{self.width}x{self.height}+0+0")
        self.flakes = []
        self.after_id = None
        self.visible = True
        self.click_through()
        self.reset_flakes()
        self.root.deiconify()
        self.root.lower()
        self.animate()

    def click_through(self):
        try:
            hwnd = self.root.winfo_id()
            user32 = ctypes.windll.user32
            GWL_EXSTYLE = -20
            WS_EX_LAYERED = 0x00080000
            WS_EX_TRANSPARENT = 0x00000020
            WS_EX_TOOLWINDOW = 0x00000080
            style = user32.GetWindowLongW(hwnd, GWL_EXSTYLE)
            user32.SetWindowLongW(hwnd, GWL_EXSTYLE, style | WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOOLWINDOW)
        except Exception:
            pass

    def reset_flakes(self):
        self.canvas.delete("all")
        self.flakes.clear()
        count = self.app.amount.get()
        for _ in range(count):
            x = random.uniform(0, self.width)
            y = random.uniform(-self.height, self.height)
            radius = random.uniform(1.2, 4.2)
            self.flakes.append({
                "x": x, "y": y, "r": radius,
                "speed": random.uniform(.45, 1.5),
                "drift": random.uniform(-.45, .45),
                "phase": random.uniform(0, math.tau),
                "kind": random.choice(("❄", "•", "✦"))
            })

    def set_visible(self, visible):
        self.visible = visible
        if visible:
            self.root.deiconify()
            self.root.lower()
            self.animate()
        else:
            if self.after_id:
                self.root.after_cancel(self.after_id)
                self.after_id = None
            self.root.withdraw()

    def animate(self):
        if not self.visible:
            return
        self.canvas.delete("flake")
        speed = self.app.speed.get()
        for f in self.flakes:
            f["phase"] += .025
            f["y"] += f["speed"] * speed
            f["x"] += f["drift"] + math.sin(f["phase"]) * .35
            if f["y"] > self.height + 12:
                f["y"] = -12
                f["x"] = random.uniform(0, self.width)
            if f["x"] < -10:
                f["x"] = self.width + 10
            elif f["x"] > self.width + 10:
                f["x"] = -10
            r = f["r"]
            color = random.choice(("#eaf8ff", "#c9eaff", "#ffffff"))
            self.canvas.create_oval(f["x"]-r, f["y"]-r, f["x"]+r, f["y"]+r,
                                    fill=color, outline="", tags="flake")
        self.after_id = self.root.after(30, self.animate)

    def close(self):
        if self.after_id:
            self.root.after_cancel(self.after_id)
        self.root.destroy()

class SnowApp:
    def __init__(self):
        self.root = tk.Tk()
        self.root.title("SNOWATMOSFER")
        self.root.geometry("390x520")
        self.root.resizable(False, False)
        self.root.configure(bg="#09182a")
        self.root.protocol("WM_DELETE_WINDOW", self.hide_to_tray)
        self.speed = tk.DoubleVar(value=1.0)
        self.amount = tk.IntVar(value=95)
        self.enabled = tk.BooleanVar(value=True)
        self.topmost = tk.BooleanVar(value=False)
        self.autostart = tk.BooleanVar(value=self.is_autostart())
        self.overlay = SnowOverlay(self)
        self.tray_icon = None
        self.build_ui()
        self.apply_topmost()

    def build_ui(self):
        style = ttk.Style()
        style.theme_use("clam")
        style.configure("TScale", background="#10243b", troughcolor="#1c3b59")
        style.configure("TCheckbutton", background="#10243b", foreground="#eaf6ff")
        outer = tk.Frame(self.root, bg="#09182a", padx=24, pady=22)
        outer.pack(fill="both", expand=True)
        tk.Label(outer, text="❄  SNOWATMOSFER", bg="#09182a", fg="#eaf7ff",
                 font=("Segoe UI", 19, "bold")).pack(anchor="w")
        tk.Label(outer, text="Зимняя атмосфера прямо на рабочем столе",
                 bg="#09182a", fg="#9bbbd5", font=("Segoe UI", 9)).pack(anchor="w", pady=(4, 20))
        self.status = tk.Label(outer, text="● СНЕГ ВКЛЮЧЁН", bg="#10243b", fg="#8ce5c1",
                               font=("Segoe UI", 9, "bold"), padx=12, pady=9)
        self.status.pack(fill="x", pady=(0, 20))
        self.slider(outer, "Количество снежинок", self.amount, 20, 220, self.update_amount)
        self.slider(outer, "Скорость падения", self.speed, .3, 3.0, None)
        ttk.Checkbutton(outer, text="Показывать снег поверх всех окон",
                        variable=self.topmost, command=self.apply_topmost).pack(anchor="w", pady=(16, 8))
        ttk.Checkbutton(outer, text="Запускать вместе с Windows",
                        variable=self.autostart, command=self.toggle_autostart).pack(anchor="w", pady=8)
        row = tk.Frame(outer, bg="#09182a")
        row.pack(fill="x", pady=(22, 0))
        self.action_button(row, "Пауза снега", self.toggle_snow, "#d9f4ff", "#102d46").pack(side="left", expand=True, fill="x", padx=(0, 6))
        self.action_button(row, "Свернуть", self.hide_to_tray, "#183d5b", "#eaf7ff").pack(side="left", expand=True, fill="x", padx=(6, 0))
        tk.Label(outer, text="Закрой окно кнопкой × — приложение останется в трее.",
                 bg="#09182a", fg="#7899b5", font=("Segoe UI", 8)).pack(anchor="w", pady=(20, 0))
        tk.Label(outer, text="SNOWATMOSFER  •  Windows 10 / 11",
                 bg="#09182a", fg="#5e7f9b", font=("Segoe UI", 8)).pack(side="bottom", anchor="w", pady=(15, 0))

    def slider(self, parent, label, variable, low, high, callback):
        block = tk.Frame(parent, bg="#09182a")
        block.pack(fill="x", pady=8)
        tk.Label(block, text=label, bg="#09182a", fg="#dceeff",
                 font=("Segoe UI", 10, "bold")).pack(anchor="w")
        scale = tk.Scale(block, from_=low, to=high, resolution=1 if isinstance(variable, tk.IntVar) else .1,
                         orient="horizontal", variable=variable, showvalue=True,
                         bg="#09182a", fg="#dceeff", troughcolor="#244765",
                         highlightthickness=0, bd=0, activebackground="#8bd8ff",
                         command=(lambda _v: callback()) if callback else None)
        scale.pack(fill="x")

    def action_button(self, parent, text, command, bg, fg):
        return tk.Button(parent, text=text, command=command, bg=bg, fg=fg,
                         activebackground="#9edfff", activeforeground="#08213a",
                         relief="flat", bd=0, padx=12, pady=12,
                         font=("Segoe UI", 9, "bold"), cursor="hand2")

    def update_amount(self):
        self.overlay.reset_flakes()

    def toggle_snow(self):
        value = not self.enabled.get()
        self.enabled.set(value)
        self.overlay.set_visible(value)
        self.status.config(text="● СНЕГ ВКЛЮЧЁН" if value else "Ⅱ СНЕГ НА ПАУЗЕ",
                           fg="#8ce5c1" if value else "#ffd58c")

    def apply_topmost(self):
        try:
            self.overlay.root.attributes("-topmost", self.topmost.get())
            if not self.topmost.get():
                self.overlay.root.lower()
        except Exception:
            pass

    def is_autostart(self):
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, CONFIG_KEY) as key:
                return bool(winreg.QueryValueEx(key, "AutoStart")[0])
        except OSError:
            return False

    def toggle_autostart(self):
        enabled = self.autostart.get()
        try:
            with winreg.CreateKey(winreg.HKEY_CURRENT_USER, CONFIG_KEY) as key:
                if enabled:
                    command = f'"{sys.executable}"' if getattr(sys, "frozen", False) else f'"{sys.executable}" "{os.path.abspath(__file__)}"'
                    winreg.SetValueEx(key, "AutoStart", 0, winreg.REG_SZ, command)
                else:
                    try:
                        winreg.DeleteValue(key, "AutoStart")
                    except FileNotFoundError:
                        pass
        except OSError as exc:
            self.autostart.set(not enabled)
            messagebox.showerror("SNOWATMOSFER", f"Не удалось изменить автозапуск:\n{exc}")

    def make_tray_image(self):
        image = Image.new("RGBA", (64, 64), (8, 25, 44, 255))
        draw = ImageDraw.Draw(image)
        draw.ellipse((5, 5, 59, 59), fill=(37, 112, 160, 255), outline=(190, 235, 255, 255), width=2)
        draw.line((32, 13, 32, 51), fill=(245, 252, 255, 255), width=4)
        draw.line((16, 23, 48, 41), fill=(245, 252, 255, 255), width=4)
        draw.line((48, 23, 16, 41), fill=(245, 252, 255, 255), width=4)
        return image

    def start_tray(self):
        if not pystray or self.tray_icon:
            return
        menu = pystray.Menu(
            pystray.MenuItem("Открыть настройки", lambda icon, item: self.root.after(0, self.show)),
            pystray.MenuItem("Пауза / продолжить снег", lambda icon, item: self.root.after(0, self.toggle_snow)),
            pystray.MenuItem("Выход", lambda icon, item: self.root.after(0, self.exit))
        )
        self.tray_icon = pystray.Icon("snowatmosfer", self.make_tray_image(), APP_NAME, menu)
        threading.Thread(target=self.tray_icon.run, daemon=True).start()

    def hide_to_tray(self):
        self.root.withdraw()
        self.start_tray()

    def show(self):
        self.root.deiconify()
        self.root.lift()
        self.root.focus_force()

    def exit(self):
        if self.tray_icon:
            self.tray_icon.stop()
        self.overlay.close()
        self.root.destroy()

    def run(self):
        self.start_tray()
        self.root.mainloop()

if __name__ == "__main__":
    if sys.platform != "win32":
        print("SNOWATMOSFER is a Windows application.")
        raise SystemExit(1)
    SnowApp().run()
