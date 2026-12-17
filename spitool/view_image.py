import prog
import struct

def rgb565le_to_rgb888(pixel: int) -> tuple:
    """Convert an RGB565 pixel value to (R, G, B) bytes."""
    r = (pixel >> 11) & 0x1F
    g = (pixel >> 5)  & 0x3F
    b = (pixel >> 0)  & 0x1F
    r = (r << 3) | (r >> 2)
    g = (g << 2) | (g >> 4)
    b = (b << 3) | (b >> 2)
    return (r, g, b)


def rgb888_to_rgb565le(r: int, g: int, b: int) -> bytes:
    """Convert (R, G, B) to a little-endian RGB565 uint16, matching the C rgb565() macro."""
    pixel = ((r & 0xF8) << 8) | ((g & 0xFC) << 3) | (b >> 3)
    return struct.pack("<H", pixel)


def write_image(spi, filename: str, address: int, width: int, height: int):
    """Load an image file, scale to width×height, convert to RGB565 LE,
    and write it to device memory in column-major order (render_target[x][y])."""
    try:
        from PIL import Image
    except ImportError:
        raise RuntimeError("Pillow is required.\n  sudo dnf install python3-pillow")

    img = Image.open(filename).convert("RGB")
    img = img.resize((width, height), Image.LANCZOS)

    byte_count = width * height * 2
    print(f"Writing {filename} → 0x{address:08X} ({width}x{height} RGB565, {byte_count} bytes)")

    # Build raw buffer in column-major order: [x][y]
    buf = bytearray()
    for x in range(width):
        for y in range(height):
            r, g, b = img.getpixel((x, y))
            buf += rgb888_to_rgb565le(r, g, b)

    # Write in chunks
    CHUNK_SIZE = 256
    offset = 0
    while offset < len(buf):
        chunk = buf[offset:offset + CHUNK_SIZE]
        prog.write(spi, address + offset, chunk)
        offset += len(chunk)
        print(f"  Wrote {offset}/{byte_count} bytes", end="\r")

    print()

    # Flush cache and verify
    print("Flushing cache and verifying...")
    prog.cache_flush(spi)

    offset = 0
    while offset < len(buf):
        chunk_size = min(CHUNK_SIZE, len(buf) - offset)
        read_back = prog.read(spi, address + offset, chunk_size)
        if bytes(read_back) != bytes(buf[offset:offset + chunk_size]):
            raise RuntimeError(f"Verify failed at 0x{address + offset:08X}")
        offset += chunk_size
        print(f"  Verified {offset}/{byte_count} bytes", end="\r")

    print()
    print("Write complete and verified.")


def view_image(spi, address: int, width: int, height: int):
    """Read an RGB565 image from device memory and display it in a window."""
    try:
        from PIL import Image
    except ImportError:
        raise RuntimeError("Pillow is required.\n  sudo dnf install python3-pillow")

    try:
        from PIL import ImageTk
        import tkinter as tk
        _use_tk = True
    except ImportError:
        _use_tk = False

    num_pixels = width * height
    byte_count = num_pixels * 2

    print(f"Reading {byte_count} bytes from 0x{address:08X} ({width}x{height} RGB565)")

    CHUNK_PIXELS = 128
    CHUNK_BYTES  = CHUNK_PIXELS * 2

    raw_pixels = []
    offset = 0

    while offset < byte_count:
        chunk_size = min(CHUNK_BYTES, byte_count - offset)
        chunk_addr = address + offset

        data = prog.read(spi, chunk_addr, chunk_size)

        for i in range(0, len(data), 2):
            if i + 1 >= len(data):
                break
            pixel = data[i] | (data[i + 1] << 8)
            raw_pixels.append(rgb565le_to_rgb888(pixel))

        offset += chunk_size
        print(f"  Read {min(offset, byte_count)}/{byte_count} bytes", end="\r")

    print()

    if len(raw_pixels) < num_pixels:
        raise RuntimeError(f"Only got {len(raw_pixels)} pixels, expected {num_pixels}")

    # Device stores render_target[x][y] — column-major.
    img = Image.new("RGB", (width, height))
    for x in range(width):
        for y in range(height):
            img.putpixel((x, y), raw_pixels[x * height + y])

    if _use_tk:
        import tkinter as tk

        WIN_W, WIN_H = 800, 800

        root = tk.Tk()
        root.title(f"0x{address:08X}  {width}x{height}  RGB565")
        root.geometry(f"{WIN_W}x{WIN_H+40}")

        zoom_levels = [1, 2, 3, 4, 6, 8, 12, 16]
        zoom_var = tk.IntVar(value=4)

        frame = tk.Frame(root)
        frame.pack(fill=tk.BOTH, expand=True)

        canvas = tk.Canvas(frame, bg="#1a1a1a", cursor="fleur")
        vbar = tk.Scrollbar(frame, orient=tk.VERTICAL,   command=canvas.yview)
        hbar = tk.Scrollbar(root,  orient=tk.HORIZONTAL, command=canvas.xview)

        canvas.configure(yscrollcommand=vbar.set, xscrollcommand=hbar.set)

        hbar.pack(side=tk.BOTTOM, fill=tk.X)
        vbar.pack(side=tk.RIGHT,  fill=tk.Y)
        canvas.pack(side=tk.LEFT, fill=tk.BOTH, expand=True)

        toolbar = tk.Frame(root, bd=1, relief=tk.RAISED)
        toolbar.pack(side=tk.BOTTOM, fill=tk.X)

        tk.Label(toolbar, text="Zoom:").pack(side=tk.LEFT, padx=4)

        _tk_img_ref = [None]

        def redraw(*_):
            z = zoom_var.get()
            zoomed = img.resize((width * z, height * z), Image.NEAREST)
            photo = ImageTk.PhotoImage(zoomed)
            _tk_img_ref[0] = photo
            canvas.delete("all")
            canvas.create_image(0, 0, anchor=tk.NW, image=photo)
            canvas.configure(scrollregion=(0, 0, width * z, height * z))

        for z in zoom_levels:
            tk.Radiobutton(
                toolbar, text=f"{z}×", variable=zoom_var,
                value=z, command=redraw, indicatoron=False,
                padx=4, pady=2
            ).pack(side=tk.LEFT)

        def save():
            path = f"image_0x{address:08X}.png"
            img.save(path)
            print(f"Saved to {path}")

        tk.Button(toolbar, text="Save PNG", command=save).pack(side=tk.RIGHT, padx=6)

        def on_button_press(e):
            canvas.scan_mark(e.x, e.y)

        def on_drag(e):
            canvas.scan_dragto(e.x, e.y, gain=1)

        canvas.bind("<ButtonPress-1>", on_button_press)
        canvas.bind("<B1-Motion>",     on_drag)

        def on_wheel(e):
            delta = -1 if (e.delta > 0 or e.num == 4) else 1
            cur = zoom_var.get()
            idx = zoom_levels.index(cur) if cur in zoom_levels else 0
            new_idx = max(0, min(len(zoom_levels) - 1, idx + delta))
            if zoom_levels[new_idx] != cur:
                zoom_var.set(zoom_levels[new_idx])
                redraw()

        canvas.bind("<MouseWheel>", on_wheel)
        canvas.bind("<Button-4>",   on_wheel)
        canvas.bind("<Button-5>",   on_wheel)

        def on_key(e):
            if e.char in ('+', '='):
                on_wheel(type('E', (), {'delta': 1, 'num': 0})())
            elif e.char == '-':
                on_wheel(type('E', (), {'delta': -1, 'num': 0})())

        root.bind("<Key>", on_key)

        redraw()
        print("Displaying image. Drag to pan, scroll/+/- to zoom, close window to continue.")
        root.mainloop()

    else:
        import tempfile, subprocess
        with tempfile.NamedTemporaryFile(suffix=f"_0x{address:08X}.png", delete=False) as f:
            tmp_path = f.name
        img.save(tmp_path)
        print(f"ImageTk not available (install python3-pillow-tk for inline window).")
        print(f"Opening with system viewer: {tmp_path}")
        subprocess.Popen(["xdg-open", tmp_path])