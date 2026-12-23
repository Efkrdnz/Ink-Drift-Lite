#!/usr/bin/env python3
"""Create a reproducible, installable ZIP from README.txt + shaders/."""
import argparse
import hashlib
from pathlib import Path
import zipfile

ROOT=Path(__file__).resolve().parents[1]

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,default=ROOT/"dist"/"Ink Drift Lite 1.0.zip")
    args=parser.parse_args()
    args.output.parent.mkdir(parents=True,exist_ok=True)
    sources=[ROOT/"README.txt",*sorted(p for p in (ROOT/"shaders").rglob("*") if p.is_file())]
    with zipfile.ZipFile(args.output,"w",compression=zipfile.ZIP_DEFLATED,compresslevel=9) as z:
        for path in sources:
            info=zipfile.ZipInfo(path.relative_to(ROOT).as_posix(),date_time=(2026,1,1,0,0,0))
            info.external_attr=(0o100644 << 16)
            info.compress_type=zipfile.ZIP_DEFLATED
            z.writestr(info,path.read_bytes(),compresslevel=9)
    with zipfile.ZipFile(args.output) as z:
        assert z.testzip() is None
        assert "shaders/shaders.properties" in z.namelist()
        assert "shaders/world0/final.fsh" in z.namelist()
    print(hashlib.sha256(args.output.read_bytes()).hexdigest(),args.output)

if __name__=="__main__":
    main()
