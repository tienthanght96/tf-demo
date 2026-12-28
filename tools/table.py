"""The motion table of a rig as a lossless WebP. Its pixels are numbers, not a picture, so every byte must survive,
also the colour under zero alpha; a browser canvas cannot promise that, Pillow with exact=True does.

usage: table.py pack <width> <height>   raw RGBA on stdin, WebP on stdout
       table.py unpack                  WebP on stdin, raw RGBA on stdout
"""
import io, sys

from PIL import Image

data = sys.stdin.buffer.read()
if sys.argv[1] == 'pack':
    size = int(sys.argv[2]), int(sys.argv[3])
    Image.frombytes('RGBA', size, data).save(sys.stdout.buffer, 'WEBP', lossless=True, exact=True, method=6, quality=100)
else:
    sys.stdout.buffer.write(Image.open(io.BytesIO(data)).convert('RGBA').tobytes())
