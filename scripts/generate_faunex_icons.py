"""Generate launcher icons from the approved Nexus Ribbon trace. Requires CairoSVG."""
import json
import sys
from pathlib import Path
import cairosvg

mobile = Path(sys.argv[1])
source = (mobile / "assets/brand/nexus-dark.svg").read_text()
inner = source[source.index(">") + 1:source.rindex("</svg>")]
icon = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">'
        '<rect width="512" height="512" fill="#18131D"/>'
        '<g transform="translate(51 121)">' + inner + '</g></svg>')

def render(path, size):
    path.parent.mkdir(parents=True, exist_ok=True)
    cairosvg.svg2png(bytestring=icon.encode(), write_to=str(path), output_width=size, output_height=size)

for density, size in {"mdpi":48,"hdpi":72,"xhdpi":96,"xxhdpi":144,"xxxhdpi":192}.items():
    render(mobile / f"android/app/src/main/res/mipmap-{density}/ic_launcher.png", size)

ios = mobile / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
if (ios / "Contents.json").is_file():
    for row in json.loads((ios / "Contents.json").read_text())["images"]:
        if row.get("filename"):
            size = round(float(row["size"].split("x")[0]) * float(row["scale"].rstrip("x")))
            render(ios / row["filename"], size)
