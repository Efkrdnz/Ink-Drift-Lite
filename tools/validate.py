#!/usr/bin/env python3
"""Validate shader-pack layout, options, and actual headless GL programs.

Run: python tools/validate.py
Optional: --stable /path/to/0.8.zip runs pixel regression against that archive.
Requirements: Python 3.9+, Linux with Mesa EGL/OpenGL compatibility driver.
No Minecraft runtime, performance or platform compatibility is inferred.
"""

import argparse
import ctypes as C
import hashlib
import json
import math
import os
from pathlib import Path
import re
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
INCLUDE = re.compile(r'^\s*#include\s+"([^"]+)"\s*$', re.M)
OPTION = re.compile(r"^#define\s+(\w+)\s+(\d+)\s*//\s*\[([^\]]+)\]", re.M)
P = C.c_void_p
I = C.c_int
U = C.c_uint
F = C.c_float
S = C.c_char_p


def expand(shaders, path, stack=()):
    path = path.resolve()
    shaders = shaders.resolve()
    if not path.is_file() or not path.is_relative_to(shaders):
        raise ValueError(f"Invalid shader include: {path}")
    if path in stack or len(stack) > 10:
        raise ValueError(f"Cyclic or excessive include chain: {path}")
    def include(m):
        text = m.group(1)
        target = shaders / text.lstrip("/") if text.startswith("/") else path.parent / text
        return expand(shaders, target, (*stack, path))
    return INCLUDE.sub(include, path.read_text(encoding="utf-8"))


def options(source):
    return {k: (int(v), [int(x) for x in values.split()]) for k, v, values in OPTION.findall(source)}


def set_options(source, variant):
    for key, value in variant.items():
        source, n = re.subn(r"(^#define\s+" + re.escape(key) + r"\s+)\d+", lambda m: m[1] + str(value), source, flags=re.M)
        if n != 1:
            raise ValueError(f"Expected one define for {key}; got {n}")
    return source


def variants(source):
    opts = options(source)
    seen = {()}
    yield "defaults", {}
    for key, (default, values) in opts.items():
        assert default in values and len(values) == len(set(values))
        for value in values:
            if value != default:
                new = ((key, value),)
                seen.add(new)
                yield f"{key}={value}", dict(new)
    # Exercise disabling multiple independent branches and extremes together.
    combos = [
        {k: min(v[1]) for k, v in opts.items()},
        {k: max(v[1]) for k, v in opts.items()},
        {k: 0 for k, v in opts.items() if 0 in v[1]},
        {"CLOUD_ART": 0, "CELESTIAL_ART": 1, "INK_LEVEL": 0, "FOLIAGE_LIFT": 0, "TERRAIN_VIBRANCE": 100},
        {"CLOUD_ART": 1, "CELESTIAL_ART": 0, "INK_LEVEL": 0, "FOLIAGE_LIFT": 100, "TERRAIN_VIBRANCE": 0},
        {"END_SKY": 125, "RING_SPEED": 0},
    ]
    for c in combos:
        c = {k: v for k, v in c.items() if k in opts and v != opts[k][0]}
        row = tuple(sorted(c.items()))
        if row not in seen:
            seen.add(row)
            yield ",".join(f"{k}={v}" for k, v in row), c


class GL:
    def __init__(self, width=96, height=64, major=3, minor=2):
        self.w, self.h = width, height
        self.egl = C.CDLL("libEGL.so.1")
        self.gl = C.CDLL("libGL.so.1")
        def link(lib, name, restype, *types):
            f = getattr(lib, name)
            f.restype, f.argtypes = restype, list(types)
            return f
        self.link = link
        e = self.egl
        display = link(e, "eglGetPlatformDisplay", P, U, P, P)(0x31DD, None, None)
        assert display, "No Mesa surfaceless EGL display"
        ma, mi = I(), I()
        assert link(e, "eglInitialize", U, P, P, P)(display, C.byref(ma), C.byref(mi)), "EGL init"
        assert link(e, "eglBindAPI", U, U)(0x30A2), "EGL desktop OpenGL API"
        attr = (I * 15)(0x3033, 1, 0x3040, 8, 0x3024, 8, 0x3023, 8, 0x3022, 8, 0x3021, 8, 0x3038, 0, 0)
        cfg, count = P(), I()
        assert link(e, "eglChooseConfig", U, P, P, P, I, P)(display, attr, C.byref(cfg), 1, C.byref(count)) and count.value, "EGL config"
        pbuffer_attrs = (I * 5)(0x3057, width, 0x3056, height, 0x3038)
        surface = link(e, "eglCreatePbufferSurface", P, P, P, P)(display, cfg, pbuffer_attrs)
        ctx_attrs = ((I * 7)(0x3098, major, 0x30FB, minor, 0x30FD, 2, 0x3038)
                     if (major, minor) >= (3, 2) else (I * 5)(0x3098, major, 0x30FB, minor, 0x3038))
        context = link(e, "eglCreateContext", P, P, P, P, P)(display, cfg, None, ctx_attrs)
        assert surface and context, "EGL compatibility context"
        assert link(e, "eglMakeCurrent", U, P, P, P, P)(display, surface, surface, context), "EGL make current"
        self.display, self.surface, self.context = display, surface, context
        get = self.fn("glGetString", S, U)
        self.version = get(0x1F02).decode()
        self.renderer = get(0x1F01).decode()
        self.glsl = get(0x8B8C).decode()

    def fn(self, name, restype=None, *types):
        return self.link(self.gl, name, restype, *types)

    def program(self, vs, fs):
        prog = self.fn("glCreateProgram", U)()
        shaders = []
        for kind, source in ((0x8B31, vs), (0x8B30, fs)):
            shader = self.fn("glCreateShader", U, U)(kind)
            raw = source.encode("utf-8")
            ptr = S(raw)
            self.fn("glShaderSource", None, U, I, P, P)(shader, 1, C.byref(ptr), None)
            self.fn("glCompileShader", None, U)(shader)
            result = I()
            self.fn("glGetShaderiv", None, U, U, P)(shader, 0x8B81, C.byref(result))
            if not result.value:
                msg = C.create_string_buffer(65536)
                self.fn("glGetShaderInfoLog", None, U, I, P, P)(shader, len(msg), None, msg)
                raise RuntimeError(msg.value.decode())
            self.fn("glAttachShader", None, U, U)(prog, shader)
            shaders.append(shader)
        self.fn("glLinkProgram", None, U)(prog)
        result = I()
        self.fn("glGetProgramiv", None, U, U, P)(prog, 0x8B82, C.byref(result))
        if not result.value:
            msg = C.create_string_buffer(65536)
            self.fn("glGetProgramInfoLog", None, U, I, P, P)(prog, len(msg), None, msg)
            raise RuntimeError(msg.value.decode())
        for shader in shaders:
            self.fn("glDeleteShader", None, U)(shader)
        return prog

    def delete(self, program):
        self.fn("glDeleteProgram", None, U)(program)

    def pixels(self, program, fixture):
        w, h = self.w, self.h
        self.fn("glUseProgram", None, U)(program)
        self.fn("glViewport", None, I, I, I, I)(0, 0, w, h)
        for state in (0x0B71, 0x0BE2, 0x0BD0, 0x8DB9):
            self.fn("glDisable", None, U)(state)
        get_loc = self.fn("glGetUniformLocation", I, U, S)
        values = {
            "isEyeInWater": fixture.get("submerged", 0),
            "moonPhase": fixture.get("phase", 0),
            "frameTimeCounter": fixture.get("time", 19.0),
            "viewHeight": float(h),
            "rainStrength": fixture.get("rain", 0.0),
            "cameraPosition": (231.0, fixture.get("height", 74.0), -433.0),
            "fogColor": fixture.get("fog", (0.60, 0.75, 0.90)),
            "skyColor": fixture.get("sky", (0.29, 0.56, 0.93)),
            "sunPosition": fixture.get("sun", (0.34, 0.8, -0.35)),
        }
        for k, v in values.items():
            loc = get_loc(program, k.encode())
            if loc < 0:
                continue
            if isinstance(v, tuple):
                self.fn("glUniform3f", None, I, F, F, F)(loc, *v)
            elif isinstance(v, int):
                self.fn("glUniform1i", None, I, I)(loc, v)
            else:
                self.fn("glUniform1f", None, I, F)(loc, v)
        n, far = 0.05, 512.0
        fy = 1.0/math.tan(math.radians(70.0)/2)
        fx = fy*h/w
        a = (far+n)/(n-far)
        b = 2*far*n/(n-far)
        proj = (fx,0,0,0, 0,fy,0,0, 0,0,a,-1, 0,0,b,0)
        inv = (1/fx,0,0,0, 0,1/fy,0,0, 0,0,0,1/b, 0,0,-1,a/b)
        angle = math.radians(25 if fixture.get("end") else 0)
        cs, sn = math.cos(angle), math.sin(angle)
        model = (-1,0,0,0, 0,cs,-sn,0, 0,-sn,-cs,0, 0,0,0,1) if fixture.get("end") else (1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1)
        for k, v in (("gbufferProjection", proj), ("gbufferProjectionInverse", inv), ("gbufferModelViewInverse", model)):
            loc = get_loc(program,k.encode())
            if loc >= 0:
                self.fn("glUniformMatrix4fv", None, I,I,C.c_ubyte,P)(loc,1,False,(F*16)(*v))
        # Vanilla color and depth fixtures. Some pixels are sky, others opaque
        # terrain with steps in depth, translucent foreground or a held item.
        color, front, opaque = [], [], []
        for y in range(h):
            for x in range(w):
                sky = y >= h*.43
                if sky:
                    rgb = fixture.get("sky",(0.29,0.56,0.93))
                    d = 1.0
                else:
                    rgb = ((.16,.39,.18) if x < w*.45 else (.46,.40,.29)) if y%6 < 3 else (.39,.47,.25)
                    z = 4.0 + 4.0*(x//14) + y*.2
                    d = .5*((-a)+b/z+1)
                f = d - .13 if w*.7 < x < w*.79 and not sky else d
                color.extend((*rgb,1.0));front.append(f);opaque.append(d)
        textures = (U*3)()
        self.fn("glGenTextures", None, I, P)(3,textures)
        for unit, (uniform, data, internal, fmt) in enumerate((("colortex0",color,0x8814,0x1908),("depthtex0",front,0x822E,0x1903),("depthtex2",opaque,0x822E,0x1903))):
            loc = get_loc(program, uniform.encode())
            if loc < 0:
                continue
            self.fn("glActiveTexture",None,U)(0x84C0+unit)
            self.fn("glBindTexture",None,U,U)(0x0DE1,textures[unit])
            self.fn("glTexParameteri",None,U,U,I)(0x0DE1,0x2801,0x2600)
            self.fn("glTexParameteri",None,U,U,I)(0x0DE1,0x2800,0x2600)
            self.fn("glTexImage2D",None,U,I,I,I,I,I,U,U,P)(0x0DE1,0,internal,w,h,0,fmt,0x1406,(F*len(data))(*data))
            self.fn("glUniform1i",None,I,I)(loc,unit)
        self.fn("glActiveTexture",None,U)(0x84C0)
        for matrix in (0x1700,0x1701,0x1702):
            self.fn("glMatrixMode",None,U)(matrix)
            self.fn("glLoadIdentity")()
        self.fn("glBegin",None,U)(0x0007)
        for x, y in ((-1,-1),(1,-1),(1,1),(-1,1)):
            self.fn("glTexCoord2f",None,F,F)((x+1)/2,(y+1)/2)
            self.fn("glVertex2f",None,F,F)(x,y)
        self.fn("glEnd")()
        self.fn("glFinish")()
        data=(C.c_ubyte*(w*h*4))()
        self.fn("glReadPixels",None,I,I,I,I,U,U,P)(0,0,w,h,0x1908,0x1401,data)
        error = self.fn("glGetError",U)()
        assert not error,f"GL error: 0x{error:04x}"
        self.fn("glUseProgram",None,U)(0)
        self.fn("glDeleteTextures",None,I,P)(3,textures)
        return bytes(data)


def layout(root):
    shaders = root / "shaders"
    routes = {".": None, "world0": "minecraft:overworld", "world1": "minecraft:the_end", "world-1": "minecraft:the_nether"}
    dimension = (shaders/"dimension.properties").read_text()
    props = (shaders/"shaders.properties").read_text()
    optset = set()
    for d, key in routes.items():
        if key:
            assert f"dimension.{d} = {key}" in dimension
        for ext in ("vsh", "fsh"):
            path = shaders/d/f"final.{ext}"
            expanded = expand(shaders,path)
            assert expanded.startswith("#version")
            optset.update(options(expanded))
    labels = {}
    for line in props.splitlines():
        if line.startswith(("screen=","sliders=")):
            name, values = line.split("=",1)
            labels[name] = set(values.split())
    assert labels["screen"] == optset
    assert labels["sliders"] <= optset
    for lang in ("en_us", "tr_tr"):
        src=(shaders/"lang"/f"{lang}.lang").read_text()
        for key in optset:
            assert re.search(r"^option\."+key+"=",src,re.M), (lang,key)
    return routes


def regression(gl, shaders, stable):
    results=[]
    fixtures = {
        "world0": [
            ("day", {}),
            ("midnight", {"sun":(-.2,-.9,.4),"sky":(.018,.034,.09),"fog":(.12,.08,.19),"phase":0}),
            ("sunset", {"sun":(.0,.06,-.9),"sky":(.34,.50,.72),"fog":(.61,.35,.25)}),
            ("rain", {"rain":.75}),
            ("submerged", {"submerged":1}),
            ("high_clouds", {"height":365.0}),
            ("disabled", {"overrides":{"TERRAIN_VIBRANCE":0,"FOLIAGE_LIFT":0,"CELESTIAL_ART":0,"CLOUD_ART":0,"INK_LEVEL":0,"COLOR_BANDS":0}}),
        ],
        "world1":[("ring",{"end":1}),("ring_later",{"end":1,"time":95.0}),("ring_frozen",{"end":1,"overrides":{"RING_SPEED":0}}),("end_disabled",{"end":1,"overrides":{"END_SKY":0}})]
    }
    with tempfile.TemporaryDirectory() as td:
        with zipfile.ZipFile(stable) as z:
            # Use expected names only and reject zip path traversal.
            for item in z.infolist():
                target=Path(td)/item.filename
                assert target.resolve().is_relative_to(Path(td).resolve())
            z.extractall(td)
        old=Path(td)/"shaders"
        for newfolder, cases in fixtures.items():
            oldfolder="painted" if newfolder=="world0" else "voidsky"
            vs0,fs0 = [expand(old, old/oldfolder/f"final.{ext}") for ext in ("vsh","fsh")]
            vs1,fs1 = [expand(shaders, shaders/newfolder/f"final.{ext}") for ext in ("vsh","fsh")]
            # Require the fixture to have meaningful, nonblack output.
            for name, fixture in cases:
                override=fixture.get("overrides",{})
                p0=gl.program(vs0,set_options(fs0,override))
                p1=gl.program(vs1,set_options(fs1,override))
                pix0,pix1=gl.pixels(p0,fixture),gl.pixels(p1,fixture)
                gl.delete(p0);gl.delete(p1)
                assert len(set(pix0[0::4]))>1, f"Blank reference fixture: {name}"
                error=max(abs(a-b) for a,b in zip(pix0,pix1))
                results.append({"fixture":name,"max_channel_difference":error,"pixel_sha256":hashlib.sha256(pix1).hexdigest()})
                assert error <= 1, f"Pixel regression: {name} {error}"
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--stable",type=Path)
    parser.add_argument("--gl", default="3.2", choices=("3.0","3.2","3.3","4.5"), help="Request this desktop OpenGL version")
    parser.add_argument("--json",type=Path)
    args = parser.parse_args()
    routes=layout(ROOT)
    major,minor=map(int,args.gl.split("."))
    gl=GL(major=major,minor=minor)
    shaders=ROOT/"shaders"
    links=[]
    for folder in routes:
        vs,fs=[expand(shaders, shaders/folder/f"final.{ext}") for ext in ("vsh","fsh")]
        for label, variant in variants(fs):
            try:
                program=gl.program(vs,set_options(fs,variant))
            except Exception as e:
                raise RuntimeError(f"{folder} {label}: {e}") from e
            gl.delete(program)
            links.append(f"{folder}: {label}")
    comparisons=regression(gl,shaders,args.stable) if args.stable else []
    result={"opengl":gl.version,"glsl":gl.glsl,"renderer":gl.renderer,"layout":"passed","linked_programs":len(links),"programs":links,"pixel_regression":comparisons}
    print(json.dumps(result,indent=2))
    if args.json:
        args.json.write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")

if __name__=="__main__":
    main()
