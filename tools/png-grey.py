#!/usr/bin/env python3
"""Converte PNGs para tons de cinza, mantendo a transparência: RGBA/RGB
(8 bits, sem entrelaçamento) pixel a pixel, e PNGs com paleta (qualquer
profundidade) trocando só as cores da paleta. Só a biblioteca padrão (sem PIL).

Uso: png-grey.py ESCALA ENTRADA SAIDA [ENTRADA SAIDA ...]
  ESCALA  multiplica a luminância (ex.: 0.68 escurece a pasta bege do
          elementary até o cinza das janelas b1n)

Arquivos em outro formato são copiados sem mudança (código de saída 0);
o nome de cada um vai para a saída de erro.
"""
import shutil
import struct
import sys
import zlib

SIG = b"\x89PNG\r\n\x1a\n"


def chunks(data):
    pos = 8
    while pos < len(data):
        n, = struct.unpack(">I", data[pos:pos + 4])
        kind = data[pos + 4:pos + 8]
        yield kind, data[pos + 8:pos + 8 + n]
        pos += 12 + n


def chunk(kind, body):
    return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body) & 0xFFFFFFFF)


def paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    return b if pb <= pc else c


def unfilter(raw, w, h, bpp):
    stride = w * bpp
    out = bytearray(h * stride)
    prev = bytearray(stride)
    pos = 0
    for y in range(h):
        ft = raw[pos]
        line = bytearray(raw[pos + 1:pos + 1 + stride])
        pos += 1 + stride
        if ft == 1:
            for i in range(bpp, stride):
                line[i] = (line[i] + line[i - bpp]) & 255
        elif ft == 2:
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 255
        elif ft == 3:
            for i in range(stride):
                left = line[i - bpp] if i >= bpp else 0
                line[i] = (line[i] + ((left + prev[i]) >> 1)) & 255
        elif ft == 4:
            for i in range(stride):
                left = line[i - bpp] if i >= bpp else 0
                up_left = prev[i - bpp] if i >= bpp else 0
                line[i] = (line[i] + paeth(left, prev[i], up_left)) & 255
        out[y * stride:(y + 1) * stride] = line
        prev = line
    return out


def tone(r, g, b, scale):
    lum = (r * 299 + g * 587 + b * 114) // 1000
    return min(255, int(lum * scale + 0.5))


def grey_palette(data, dst, scale):
    out = SIG
    for kind, body in chunks(data):
        if kind == b"PLTE":
            pal = bytearray(body)
            for i in range(0, len(pal) - 2, 3):
                pal[i] = pal[i + 1] = pal[i + 2] = tone(pal[i], pal[i + 1], pal[i + 2], scale)
            body = bytes(pal)
        elif kind in (b"iCCP", b"sRGB", b"gAMA", b"cHRM", b"bKGD"):
            continue
        out += chunk(kind, body)
    with open(dst, "wb") as f:
        f.write(out)
    return True


def grey(src, dst, scale):
    data = open(src, "rb").read()
    if data[:8] != SIG:
        return False
    if data[25] == 3:  # cor indexada (paleta)
        return grey_palette(data, dst, scale)
    ihdr, idat, rest = None, b"", []
    for kind, body in chunks(data):
        if kind == b"IHDR":
            ihdr = body
        elif kind == b"IDAT":
            idat += body
        elif kind not in (b"IEND", b"iCCP", b"sRGB", b"gAMA", b"cHRM"):
            rest.append((kind, body))
    w, h, depth, ctype, _comp, _filt, interlace = struct.unpack(">IIBBBBB", ihdr)
    if depth != 8 or interlace != 0 or ctype not in (2, 6):
        return False
    bpp = 4 if ctype == 6 else 3
    px = unfilter(zlib.decompress(idat), w, h, bpp)
    for i in range(0, len(px), bpp):
        v = tone(px[i], px[i + 1], px[i + 2], scale)
        px[i] = px[i + 1] = px[i + 2] = v
    stride = w * bpp
    raw = b"".join(b"\x00" + bytes(px[y * stride:(y + 1) * stride]) for y in range(h))
    out = SIG + chunk(b"IHDR", ihdr)
    for kind, body in rest:
        out += chunk(kind, body)
    out += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    with open(dst, "wb") as f:
        f.write(out)
    return True


def main(argv):
    if len(argv) < 4 or len(argv) % 2:
        sys.exit(__doc__)
    scale = float(argv[1])
    for src, dst in zip(argv[2::2], argv[3::2]):
        if not grey(src, dst, scale):
            shutil.copyfile(src, dst)
            print(f"sem conversão: {src}", file=sys.stderr)


if __name__ == "__main__":
    main(sys.argv)
