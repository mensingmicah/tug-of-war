"""Downloads only Godot's single-threaded web template out of the 1.2 GB export templates archive.

Usage: fetch_web_template.py <templates .tpz URL> <destination zip>
The archive is a zip, so HTTP range requests can read its index and then the one entry (10 MB).
"""
import io
import os
import sys
import urllib.request
import zipfile

ENTRY = "templates/web_nothreads_release.zip"


class RangeFile(io.RawIOBase):
    """A read-only, seekable view of a URL."""

    def __init__(self, url):
        with urllib.request.urlopen(urllib.request.Request(url, method="HEAD")) as r:
            self.url = r.url  # after redirects
            self.size = int(r.headers["Content-Length"])
        self.pos = 0

    def seekable(self):
        return True

    def readable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, offset, whence=0):
        self.pos = offset + (0, self.pos, self.size)[whence]
        return self.pos

    def readinto(self, buf):
        end = min(self.pos + len(buf), self.size)
        if end <= self.pos:
            return 0
        req = urllib.request.Request(self.url, headers={"Range": f"bytes={self.pos}-{end - 1}"})
        with urllib.request.urlopen(req) as r:
            if r.status != 206:
                raise OSError("server ignored the range request")
            data = r.read()
        buf[: len(data)] = data
        self.pos += len(data)
        return len(data)


def main():
    url, dest = sys.argv[1:]
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    with zipfile.ZipFile(io.BufferedReader(RangeFile(url), 1 << 22)) as z:
        data = z.read(ENTRY)  # checks the CRC
    with open(dest + ".part", "wb") as f:
        f.write(data)
    os.replace(dest + ".part", dest)


main()
