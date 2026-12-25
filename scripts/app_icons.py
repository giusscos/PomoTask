#!/usr/bin/env python3
"""Appearance variants for the Icon Composer documents, two extra icons, and the picker's preview images.
Run again after changing a value here. The .icon files stay editable in Icon Composer."""
import json, math, shutil, subprocess, sys, tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "TomaTask"
ASSETS = ROOT / "Assets.xcassets"
dev = subprocess.run(["xcode-select", "-p"], capture_output=True, text=True).stdout.strip()
ICTOOL = f"{dev}/../Applications/Icon Composer.app/Contents/Executables/ictool"

def p3(r, g, b, a=1): return f"display-p3:{r:.5f},{g:.5f},{b:.5f},{a:.5f}"
def grad(top, bottom): return {"linear-gradient": [top, bottom], "orientation": {"start": {"x": .5, "y": 0}, "stop": {"x": .5, "y": 1}}}
def solid(c): return {"solid": c}
def gray(v): return f"extended-gray:{v:.5f},1.00000"
def by_look(light, dark, tinted=None):
    out = [{"value": light}, {"appearance": "dark", "value": dark}]
    return out + ([{"appearance": "tinted", "value": tinted}] if tinted else [])

STEM = by_look(grad(p3(.20, .78, .36), p3(.02, .50, .22)), grad(p3(.24, .80, .40), p3(.03, .48, .22)), solid(gray(1)))
PLATFORMS = {"circles": ["watchOS"], "squares": "shared"}
SHEEN = '<svg width="1024" height="1024" viewBox="0 0 1024 1024" xmlns="http://www.w3.org/2000/svg"><defs><radialGradient id="g" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#fff" stop-opacity="0.17"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs><ellipse cx="300" cy="400" rx="420" ry="400" fill="url(#g)"/></svg>'

def group(layers, scale=1, **kw):
    g = {"layers": layers, "position": {"scale": scale, "translation-in-points": [0, 0]},
         "lighting": "individual", "specular": True, "shadow": {"kind": "neutral", "opacity": .4},
         "translucency": {"enabled": False, "value": .5}}
    g.update(kw); return g

def layer(image, fills=None, glass=True, at=(0, 0), scale=1):
    l = {"image-name": image, "name": Path(image).stem, "glass": glass, "position": {"scale": scale, "translation-in-points": list(at)}}
    if fills: l["fill-specializations"] = fills
    return l

def write(name, fills, groups, extra={}):
    d = ROOT / f"{name}.icon"; (d / "Assets").mkdir(parents=True, exist_ok=True)
    for f, svg in extra.items(): (d / "Assets" / f).write_text(svg)
    (d / "icon.json").write_text(json.dumps({"fill-specializations": fills, "groups": groups, "supported-platforms": PLATFORMS}, indent=2) + "\n")

def sheen_group():
    return group([layer("sheen.svg", glass=False)], specular=False, shadow={"kind": "none", "opacity": 0})

# The fruit fills the icon. Dark keeps the fruit's own color, only deeper, so it never turns into a stem on black.
RED = by_look(grad(p3(.98, .24, .22), p3(.80, .05, .11)), grad(p3(.52, .05, .08), p3(.24, .01, .04)))
FIELDS = {
    "TomatoAppIcon": (RED, "tomato-stem.svg", 3, (0, -298.625), 1),
    "CarrotAppIcon": (by_look(grad(p3(1, .60, .16), p3(.94, .38, .02)), grad(p3(.74, .33, .03), p3(.44, .16, .01))), "carrot-stem.svg", 1, (-98.449, -124.848), 2.5),
    "EggPlantAppIcon": (by_look(grad(p3(.42, .16, .78), p3(.18, .02, .46)), grad(p3(.24, .07, .48), p3(.09, .01, .23))), "egg-plant-stem.svg", 1, (23.606, -138.9875), 2.5),
    "LemonAppIcon": (by_look(grad(p3(1, .87, .28), p3(.96, .70, .02)), grad(p3(.80, .60, .05), p3(.52, .35, .01))), "lemon-stem.svg", 1, (-8.172, -143.027), 2.2),
}
for name, (fills, stem, scale, at, gscale) in FIELDS.items():
    write(name, fills, [group([layer(stem, STEM, at=at, scale=scale)], gscale), sheen_group()], {"sheen.svg": SHEEN})

# The whole fruit on a light, or near black, tile.
TILE = by_look(grad(gray(1), p3(.95, .92, .90)), grad(gray(.17), gray(.06)))
def fruit(top, bottom, dtop, dbottom): return by_look(grad(p3(*top), p3(*bottom)), grad(p3(*dtop), p3(*dbottom)), solid(gray(.62)))
CLASSICS = {
    "TomatoMinimalClassic": (2, "Ellipse 7.svg", (0, -121.18), "Vector.svg", (0.17, 25.18), fruit((.98, .27, .24), (.80, .06, .11), (1, .30, .26), (.78, .06, .10))),
    "CarrotClassic": (1.7, "green.svg", (-125.95, -164.03), "carrot.svg", (-11.45, -13.53), fruit((1, .60, .16), (.92, .36, .02), (1, .60, .18), (.86, .33, .02))),
    "EggPlantClassic": (1.9, "epp-plant-stem.svg", (99.48, -127.39), "egg-plant.svg", (-16.93, 59.77), fruit((.50, .22, .84), (.24, .04, .52), (.62, .34, .96), (.34, .10, .66))),
    "LemonClassic": (1.8, "lemon-stem.svg", (10.43, -164.87), "lemon.svg", (0.35, -5.87), fruit((1, .89, .30), (.95, .72, .03), (1, .89, .32), (.90, .68, .03))),
}
for name, (scale, stem, sat, body, bat, fills) in CLASSICS.items():
    write(name, TILE, [group([layer(stem, STEM, at=sat)], scale), group([layer(body, fills, at=bat)], scale)])

# New: the Progressive timer itself, stem above and ruler below.
def bar(x, w, y, h): return f'<rect x="{x - w / 2}" y="{y}" width="{w}" height="{h}" rx="{w / 2}"/>'
ruler = "".join(bar(512 + i * 90, 36 if i == 0 else 26, 640, 210 if i == 0 else 120) for i in range(-4, 5))
WHITE = by_look(solid(gray(1)), solid(gray(1)), solid(gray(1)))
stem_svg = (ROOT / "TomatoAppIcon.icon/Assets/tomato-stem.svg").read_text()
write("TomatoDialAppIcon", RED, [
    group([layer("tomato-stem.svg", STEM, at=(0, -298.625), scale=3)]),
    group([layer("ruler.svg", WHITE)]), sheen_group()],
    {"sheen.svg": SHEEN, "tomato-stem.svg": stem_svg,
     "ruler.svg": f'<svg width="1024" height="1024" viewBox="0 0 1024 1024" xmlns="http://www.w3.org/2000/svg"><g fill="#fff">{ruler}</g></svg>'})

# New: a tomato slice read as a clock face, six chambers for the hours, seeds inside.
def svg(body): return f'<svg width="1024" height="1024" viewBox="0 0 1024 1024" xmlns="http://www.w3.org/2000/svg">{body}</svg>'
def polar(r, deg): a = math.radians(deg - 90); return 512 + r * math.cos(a), 512 + r * math.sin(a)
def chamber(mid):
    a, b = mid - 21, mid + 21
    (x1, y1), (x2, y2), (x3, y3), (x4, y4) = polar(150, mid - 13), polar(292, a), polar(292, b), polar(150, mid + 13)
    return f'<path d="M{x1:.1f} {y1:.1f}L{x2:.1f} {y2:.1f}A292 292 0 0 1 {x3:.1f} {y3:.1f}L{x4:.1f} {y4:.1f}A150 150 0 0 0 {x1:.1f} {y1:.1f}Z" stroke-width="44" stroke-linejoin="round"/>'
def seed(r, deg):
    x, y = polar(r, deg); return f'<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="15" ry="25" transform="rotate({deg} {x:.1f} {y:.1f})"/>'
mids = range(0, 360, 60)
write("TomatoSliceAppIcon", TILE, [
    group([layer("seeds.svg", by_look(solid(p3(1, .88, .55)), solid(p3(1, .86, .52)), solid(gray(1))))], shadow={"kind": "none", "opacity": 0}),
    group([layer("chambers.svg", by_look(grad(p3(.88, .12, .14), p3(.74, .04, .10)), grad(p3(.80, .10, .12), p3(.62, .03, .08)), solid(gray(.35))))], shadow={"kind": "none", "opacity": 0}),
    group([layer("flesh.svg", by_look(grad(p3(1, .50, .42), p3(.98, .36, .32)), grad(p3(1, .48, .40), p3(.92, .30, .27)), solid(gray(.7)))),
           layer("skin.svg", fruit((.96, .22, .20), (.76, .04, .10), (.96, .24, .21), (.72, .04, .09)))])],
    {"skin.svg": svg('<circle cx="512" cy="512" r="412" fill="#d22"/>'),
     "flesh.svg": svg('<circle cx="512" cy="512" r="362" fill="#f65"/>'),
     "chambers.svg": svg(f'<g fill="#b11" stroke="#b11">{"".join(chamber(m) for m in mids)}</g>'),
     "seeds.svg": svg(f'<g fill="#fd8">{"".join(seed(265, m - 13) + seed(265, m + 13) + seed(196, m) for m in mids)}</g>')})

PREVIEWS = {"TomatoAppIcon": "TomatoPreview", "TomatoMinimalClassic": "TomatoClassicMinimalPreview", "LemonClassic": "LemonClassicPreview",
            "EggPlantClassic": "EggPlantClassicPreview", "CarrotClassic": "CarrotClassicPreview", "CarrotAppIcon": "CarrotPreview",
            "EggPlantAppIcon": "EggPlantPreview", "LemonAppIcon": "LemonPreview", "TomatoDialAppIcon": "TomatoDialPreview", "TomatoSliceAppIcon": "TomatoSlicePreview"}
def export(name, look, out, size=512):
    r = subprocess.run([ICTOOL, str(ROOT / f"{name}.icon"), "--export-image", "--output-file", str(out), "--platform", "iOS",
                        "--rendition", look, "--width", str(size), "--height", str(size), "--scale", "1"], capture_output=True, text=True)
    if not Path(out).exists(): sys.exit(f"{name} {look}: {r.stdout}{r.stderr}")
if "--previews" in sys.argv:
    for name, preview in PREVIEWS.items():
        d = ASSETS / f"{preview}.imageset"; d.mkdir(exist_ok=True)
        for old in d.glob("*.*"): old.unlink()
        images = []
        for look, suffix in (("Default", ""), ("Dark", "-dark")):
            export(name, look, d / f"{preview}{suffix}.png")
            images.append({"filename": f"{preview}{suffix}.png", "idiom": "universal"} | ({"appearances": [{"appearance": "luminosity", "value": "dark"}]} if suffix else {}))
        (d / "Contents.json").write_text(json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")
print(f"{len(PREVIEWS)} icons")
