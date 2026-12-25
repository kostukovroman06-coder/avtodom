#!/usr/bin/env python3
"""Берёт настоящую линию трассы Москва - СПб из OpenStreetMap (через OSRM).
Если сервис недоступен, остаётся приблизительный маршрут из data/route.json."""
import json, math, sys, urllib.request

PATH = "data/route.json"
STEP_KM = 1.2

def km(a, b):
    lat = math.radians((a[0] + b[0]) / 2)
    return math.hypot((a[0] - b[0]) * 110.54, (a[1] - b[1]) * 111.32 * math.cos(lat))

data = json.load(open(PATH, encoding="utf-8"))
# Опорные города заставляют маршрут идти по М-10, а не по платной М-11.
via = [(c["lat"], c["lon"]) for c in data["cities"]]
coords = ";".join(f"{lon},{lat}" for lat, lon in via)
url = f"https://router.project-osrm.org/route/v1/driving/{coords}?overview=full&geometries=geojson"
try:
    req = urllib.request.Request(url, headers={"User-Agent": "avtodom-game-build"})
    with urllib.request.urlopen(req, timeout=60) as r:
        route = json.load(r)["routes"][0]
    line = [(lat, lon) for lon, lat in route["geometry"]["coordinates"]]
    points = [line[0]]
    for p in line[1:]:
        if km(points[-1], p) >= STEP_KM:
            points.append(p)
    points.append(line[-1])
    total = route["distance"] / 1000
    if not 600 <= total <= 850 or len(points) < 200:
        raise ValueError(f"подозрительный маршрут: {total:.0f} км, {len(points)} точек")
    data["points"] = [[round(a, 5), round(b, 5)] for a, b in points]
    data["source"] = "OpenStreetMap"
    json.dump(data, open(PATH, "w", encoding="utf-8"), ensure_ascii=False)
    print(f"ROUTE OSM: {total:.0f} км, {len(points)} точек")
except Exception as e:
    print(f"ROUTE FALLBACK: {e}", file=sys.stderr)
