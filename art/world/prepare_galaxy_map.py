"""Normalize a local OpenStreetMap extract around Taman Galaxy for Roleplay."""
import argparse
import json
from math import hypot
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
LATITUDE, LONGITUDE = -6.2541698, 106.9684482
SITE_X, SITE_Z = 28.0, -28.5
BOUNDS = (-392.0, -430.0, 405.0, 389.0)
ROAD_KIND = {
    "motorway": "arterial", "motorway_link": "avenue", "trunk": "arterial",
    "primary": "avenue", "secondary": "avenue", "secondary_link": "local",
    "tertiary": "collector", "unclassified": "collector",
    "residential": "local", "living_street": "alley", "service": "alley",
}
GAME_ROADS = [
    ("Distrik Pusat", "collector", [(-86,0),(-4,0),(12,0),(27,0),(45.3,0),(62,0),(79,0),(104,0)]),
    ("Jalan Taman Galaksi Raya", "avenue", [(45.3,-90.5),(45.3,-53),(45.3,-29),(45.3,-7),(45.3,0)]),
    ("Jalan Melati", "collector", [(19.5,0),(19.5,11.2),(19.5,38),(44,38),(44,11.2),(44,0)]),
    ("Jalan Melati", "local", [(19.5,11.2),(44,11.2)]),
    ("Akses Coffee Shop", "alley", [(45.3,-21.2),(39,-21.2),(36.5,-20),(28,-21.1)]),
]


def to_world(latitude, longitude):
    return (SITE_X + (longitude - LONGITUDE) * 110661 * .80,
            SITE_Z + (LATITUDE - latitude) * 110574 * .90)


def clip(a, b, bounds):
    """Clip one segment to the extract rectangle."""
    x, y = a
    dx, dy = b[0]-x, b[1]-y
    t0, t1 = 0.0, 1.0
    for p, q in ((-dx,x-bounds[0]),(dx,bounds[2]-x),(-dy,y-bounds[1]),(dy,bounds[3]-y)):
        if p == 0:
            if q < 0:
                return None
            continue
        f = q / p
        if p < 0:
            t0 = max(t0, f)
        else:
            t1 = min(t1, f)
        if t0 > t1:
            return None
    return ((round(x+t0*dx,1),round(y+t0*dy,1)), (round(x+t1*dx,1),round(y+t1*dy,1)))


def clipped_lines(points, bounds):
    line = []
    for a, b in zip(points, points[1:]):
        stretch = clip(a, b, bounds)
        if stretch and stretch[0] != stretch[1]:
            if line and stretch[0] != line[-1]:
                yield line
                line = []
            if not line:
                line.append(stretch[0])
            line.append(stretch[1])
        elif line:
            yield line
            line = []
    if line:
        yield line


def write_extract(source):
    root = ET.parse(source).getroot()
    nodes = {n.attrib["id"]: to_world(float(n.attrib["lat"]),float(n.attrib["lon"]))
             for n in root.findall("node")}
    roads = []
    for way in root.findall("way"):
        tags = {t.attrib["k"]:t.attrib["v"] for t in way.findall("tag")}
        kind = ROAD_KIND.get(tags.get("highway"))
        if not kind or tags.get("access") == "private":
            continue
        points = [nodes[n.attrib["ref"]] for n in way.findall("nd")]
        is_bridge = tags.get("bridge","no") != "no" or tags.get("name","").startswith("Jalan Layang")
        name = tags.get("name","")
        clip_bounds = [BOUNDS]
        if name == "Jalan Taman Galaksi Raya":
            clip_bounds = [(BOUNDS[0],BOUNDS[1],BOUNDS[2],-90.5),
                           (BOUNDS[0],.36,BOUNDS[2],BOUNDS[3])]
        for bounds in clip_bounds:
            for line in clipped_lines(points, bounds):
                if sum(hypot(b[0]-a[0],b[1]-a[1]) for a,b in zip(line,line[1:])) < 3:
                    continue
                roads.append({"name":name, "kind":"bridge" if is_bridge else kind, "points":line})
    roads.extend({"name":name,"kind":kind,"points":points,"authored":True} for name,kind,points in GAME_ROADS)
    for junction, name in [
        ([(44,38),(44,57),(44,73),(43.5,112)], "Penghubung Galaxy Selatan"),
        ([(45.3,-90.5),(46.4,-98),(46.4,-104)], "Penghubung Cikunir"),
    ]:
        roads.append({"name":name,"kind":"collector","points":junction})
    out = ROOT / "world/geo/galaxy_roads.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    payload = {"reference":{"lat":LATITUDE,"lon":LONGITUDE,"site":[SITE_X,SITE_Z]},
               "source":"OpenStreetMap contributors (ODbL)","bounds":BOUNDS,"roads":roads}
    out.write_text(json.dumps(payload, ensure_ascii=False, separators=(",",":"))+"\n", encoding="utf-8")
    print(f"{len(roads)} roads written to {out}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("osm_xml", type=Path)
    write_extract(parser.parse_args().osm_xml)
