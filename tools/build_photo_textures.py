#!/usr/bin/env python3
"""Lays photographed surfaces from Poly Haven (polyhaven.com, all CC0) over the painted ones that build_textures.gd made:
grass, planks, castle stone, thatch and so on, in ground.png, surfaces.png, their _hd versions, and bark.png. Run it
after build_textures.gd, then let Godot import again:

    python3 tools/build_photo_textures.py [folder to keep the downloads in]

Needs numpy and Pillow. What isn't listed below (mail, fur, rope, iron, steel) stays painted.

As in the painted ones, colours average out to a middle grey, so that whatever they are laid on keeps its own colour,
and alpha is how far something sticks out. How many metres each covers is TILE in model.gdshader and terrain.gdshader.
"""
import json
import pathlib
import sys
import urllib.request

import numpy
from PIL import Image

ART = pathlib.Path(__file__).resolve().parent.parent / "art/textures"
GROUND = ["grass", "dirt", "rock", "snow", "sand", "paving", "litter"]
SURFACES = ["wood", "stone", "thatch", "shingles", "plaster", "canvas", "iron", "leather", "rope", "cloth", "mail", "fur", "steel"]
BARK = ["pine", "birch", "oak", "stone"]

# The asset, quarter turns to the left, and how strong its colours and its light and dark are next to the photograph.
PHOTOS = {
	"ground": {
		"grass": ("leafy_grass", 0, 0.45, 1.1),
		"dirt": ("dry_ground_rocks", 0, 0.6, 1.1),
		"rock": ("cliff_side", 0, 0.45, 1.0),
		"snow": ("snow_02", 0, 0.5, 0.7),
		"sand": ("coast_sand_01", 0, 0.6, 1.0),
		"paving": ("cobblestone_floor_08", 0, 0.7, 1.1),
		"litter": ("forest_leaves_03", 0, 0.9, 1.0),
	},
	"surfaces": {
		"wood": ("weathered_planks", 1, 0.6, 1.0),
		"stone": ("medieval_blocks_05", 0, 0.55, 1.0),
		"thatch": ("thatch_roof_angled", 0, 0.6, 1.0),
		"shingles": ("roof_slates_02", 0, 0.8, 1.1),
		"plaster": ("grey_plaster_02", 0, 0.5, 0.6),
		"canvas": ("hessian_230", 0, 0.5, 0.8),
		"leather": ("brown_leather", 0, 0.5, 1.3),
		"cloth": ("rough_linen", 0, 0.4, 1.2),
	},
	"bark": {
		"pine": ("pine_bark", 0, 0.8, 1.1),
		"oak": ("bark_brown_02", 0, 0.5, 1.0),
		"stone": ("rock_boulder_dry", 0, 0.7, 1.0),
	},
}
# How much of the light and dark that is wider than an eighth of the picture stays: it is what gives away the repeating.
BROAD = 0.35


def fetch(asset, folder):
	"""Colour, shade in the hollows and height of one asset, each from 0 to 1."""
	files = None
	pictures = []
	for name in ["Diffuse", "AO", "Displacement"]:
		path = folder / f"{asset}_{name}.jpg"
		if not path.exists():
			if files is None:
				request = urllib.request.Request(f"https://api.polyhaven.com/files/{asset}", headers={"User-Agent": "texture-tool"})
				files = json.load(urllib.request.urlopen(request, timeout=60))
			kind = next((k for k in files if k.lower() == name.lower()), None)
			if kind is None:
				pictures.append(None)
				continue
			request = urllib.request.Request(files[kind]["1k"]["jpg"]["url"], headers={"User-Agent": "texture-tool"})
			path.write_bytes(urllib.request.urlopen(request, timeout=120).read())
		picture = Image.open(path)
		if name == "Displacement" and picture.mode.startswith("I"):
			pictures.append(numpy.asarray(picture, float) / 65535.0)
		else:
			pictures.append(numpy.asarray(picture.convert("RGB" if name == "Diffuse" else "L"), float) / 255.0)
	return pictures


def blurred(values, width):
	"""Without a seam, as the picture repeats."""
	for axis in (0, 1):
		waves = numpy.fft.fftfreq(values.shape[axis])
		shape = [1] * values.ndim
		shape[axis] = -1
		soft = numpy.exp(-2.0 * (numpy.pi * width * waves) ** 2).reshape(shape)
		values = numpy.fft.ifft(numpy.fft.fft(values, axis=axis) * soft, axis=axis).real
	return values


def layer(asset, turns, colour, contrast, side, folder):
	"""RGBA, colours around 1."""
	diffuse, hollows, height = fetch(asset, folder)
	light = diffuse @ numpy.array([0.3, 0.59, 0.11])
	broad = blurred(light, light.shape[0] / 8.0)
	even = light / broad * (1.0 + (broad / broad.mean() - 1.0) * BROAD)
	hue = diffuse / numpy.maximum(light, 0.02)[..., None]
	hue = 1.0 + (hue / hue.mean((0, 1)) - 1.0) * colour
	if hollows is not None:
		even *= 0.6 + 0.4 * hollows / hollows.mean()
	painted = hue * (1.0 + (even / even.mean() - 1.0) * contrast)[..., None]
	if height is None:
		height = light
	low, high = numpy.percentile(height, [1, 99])
	height = numpy.clip((height - low) / max(high - low, 1e-4), 0.0, 1.0)
	made = numpy.dstack([painted / painted.mean((0, 1)), height])
	made = numpy.rot90(made, turns)
	if made.shape[0] != side:
		bands = [Image.fromarray(made[..., i].astype("f")).resize((side, side), Image.LANCZOS) for i in range(4)]
		made = numpy.dstack([numpy.asarray(band) for band in bands])
	return made


def lay(file, names, photos, keeps_mean, folder):
	path = ART / file
	sheet = numpy.asarray(Image.open(path).convert("RGBA"), float) / 255.0
	sheet = sheet.copy()
	side = sheet.shape[1]
	for name, photo in photos.items():
		rows = slice(names.index(name) * side, (names.index(name) + 1) * side)
		mean = sheet[rows, :, :3].mean((0, 1)) if keeps_mean else 0.5
		made = layer(*photo, side, folder)
		made[..., :3] *= mean
		sheet[rows] = numpy.clip(made, 0.0, 1.0)
	Image.fromarray((sheet * 255.0 + 0.5).astype("uint8")).save(path)
	print(path.name, "x".join(map(str, sheet.shape[:2])))


if __name__ == "__main__":
	downloads = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "/tmp/skarnhold_photos")
	downloads.mkdir(parents=True, exist_ok=True)
	for end in ["", "_hd"]:
		lay(f"ground{end}.png", GROUND, PHOTOS["ground"], False, downloads)
		lay(f"surfaces{end}.png", SURFACES, PHOTOS["surfaces"], False, downloads)
	lay("bark.png", BARK, PHOTOS["bark"], True, downloads)
