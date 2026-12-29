"""Import openly licensed sanctuary artwork, without requiring purchases."""
import pathlib, urllib.request, struct, zipfile, io, re, html
root = pathlib.Path("assets/third_party/sanctuary")
root.mkdir(parents=True, exist_ok=True)
def fetch(url, data=None, headers=None):
    req = urllib.request.Request(url, data=data, headers={"User-Agent":"Mozilla/5.0", **(headers or {})})
    with urllib.request.urlopen(req, timeout=25) as r:
        return r.read()
def png(raw):
    return raw.startswith(bytes.fromhex("89504e470d0a1a0a"))
def put(path, raw):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(raw)
portal = root / "pixor" / "portal-selout-96.png"
try:
    if not portal.exists():
        raw = fetch("https://pixor.art/library/files/portal/portal-selout-96.png")
        assert png(raw)
        assert struct.unpack(">II",raw[16:24]) == (1152,768)
        put(portal,raw)
    print("Portal available:",portal)
except Exception as e:
    print("Portal unavailable:",e)
# Use the creators' public, free download flow; no login or payment.
packs = [
 ("blacksmith","https://chierit.itch.io/free-lively-npc-blacksmith"),
 ("lively-npcs","https://chierit.itch.io/lively-npcs"),
 ("wizard","https://luizmelo.itch.io/wizard-pack"),
 ("evil-wizard","https://luizmelo.itch.io/evil-wizard"),
 ("warrior","https://luizmelo.itch.io/medieval-warrior-pack"),
]
import http.cookiejar, json
opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
def itch(url):
    req=urllib.request.Request(url,headers={"User-Agent":"Mozilla/5.0"})
    with opener.open(req,timeout=20) as r:
        return r.read()
for name,url in packs:
    folder=root/name
    if (folder/"IMPORTED.txt").exists():
        continue
    try:
        # Public free downloads may expose a download page via the creator's purchase page.
        page=itch(url+"/purchase").decode("utf-8")
        links=re.findall(r'href=["\']([^"\']+)["\']',page)
        direct=[html.unescape(x) for x in links if "download" in x and x.startswith(url+"/") and "purchase" not in x]
        # Only accept a real ZIP from a public link, never a paid download.
        count=0
        for link in direct[:5]:
            raw=itch(link)
            if not zipfile.is_zipfile(io.BytesIO(raw)):
                continue
            with zipfile.ZipFile(io.BytesIO(raw)) as z:
                for entry in z.infolist():
                    p=pathlib.PurePosixPath(entry.filename)
                    if p.is_absolute() or ".." in p.parts or p.suffix.lower() not in (".png",".txt",".md") or entry.file_size>10000000:
                        continue
                    data=z.read(entry)
                    if p.suffix.lower()==".png" and not png(data):
                        continue
                    put(folder.joinpath(*p.parts),data)
                    count+=int(p.suffix.lower()==".png")
            if count:
                break
        if not count:
            raise RuntimeError("No direct public ZIP link found")
        put(folder/"IMPORTED.txt",url.encode())
        print(name, count, "PNG files imported")
    except Exception as e:
        print(name,"not imported:",e)
