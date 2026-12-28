#!/usr/bin/env python3
"""
Generate lone's 6 original camera JSON definitions and 6 original 33x33x33 .cube LUTs.
All LUTs are mathematically synthesized from scratch (no third-party files or trademarks).
"""

import json
import os
import numpy as np

APP_DIR = os.path.join(os.path.dirname(os.path.dirname(__file__)), "flutter_app")
CAM_DIR = os.path.join(APP_DIR, "assets", "cameras")
LUT_DIR = os.path.join(APP_DIR, "assets", "lut", "cameras")
os.makedirs(CAM_DIR, exist_ok=True)
os.makedirs(LUT_DIR, exist_ok=True)

SIZE = 33


def clamp01(x):
    return np.clip(x, 0.0, 1.0)


def apply_lut_transform(r, g, b, cfg):
    # White balance (temperature & tint)
    temp = cfg.get("temp", 0.0)
    tint = cfg.get("tint", 0.0)
    r = r + temp * 0.08 + tint * 0.02
    g = g - tint * 0.04
    b = b - temp * 0.08 + tint * 0.02

    # Subtle lift / gamma / gain
    r = cfg.get("lift_r", 0.0) + np.power(clamp01(r), 1.0 / cfg.get("gamma_r", 1.0)) * cfg.get("gain_r", 1.0)
    g = cfg.get("lift_g", 0.0) + np.power(clamp01(g), 1.0 / cfg.get("gamma_g", 1.0)) * cfg.get("gain_g", 1.0)
    b = cfg.get("lift_b", 0.0) + np.power(clamp01(b), 1.0 / cfg.get("gamma_b", 1.0)) * cfg.get("gain_b", 1.0)

    # S-curve contrast around mid-gray 0.5
    contrast = cfg.get("contrast", 1.0)
    r = (r - 0.5) * contrast + 0.5
    g = (g - 0.5) * contrast + 0.5
    b = (b - 0.5) * contrast + 0.5

    # Fade blacks
    fade = cfg.get("fade", 0.0)
    if fade > 0:
        r = r * (1.0 - fade) + fade * 0.85
        g = g * (1.0 - fade) + fade * 0.86
        b = b * (1.0 - fade) + fade * 0.88

    # Saturation
    sat = cfg.get("sat", 1.0)
    luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
    r = luma + (r - luma) * sat
    g = luma + (g - luma) * sat
    b = luma + (b - luma) * sat

    # Highlight rolloff (soft film shoulder)
    shoulder = cfg.get("shoulder", 0.0)
    if shoulder > 0:
        r = np.where(r > 0.7, 0.7 + (r - 0.7) * (1.0 - shoulder * 0.45), r)
        g = np.where(g > 0.7, 0.7 + (g - 0.7) * (1.0 - shoulder * 0.45), g)
        b = np.where(b > 0.7, 0.7 + (b - 0.7) * (1.0 - shoulder * 0.45), b)

    return clamp01(r), clamp01(g), clamp01(b)


def write_cube(filename, title, cfg):
    path = os.path.join(LUT_DIR, filename)
    vals = np.linspace(0.0, 1.0, SIZE, dtype=np.float32)
    bb, gg, rr = np.meshgrid(vals, vals, vals, indexing="ij")
    r_out, g_out, b_out = apply_lut_transform(rr.ravel(), gg.ravel(), bb.ravel(), cfg)

    with open(path, "w", encoding="utf-8") as f:
        f.write(f'TITLE "{title}"\n')
        f.write(f"LUT_3D_SIZE {SIZE}\n")
        f.write("DOMAIN_MIN 0.0 0.0 0.0\n")
        f.write("DOMAIN_MAX 1.0 1.0 1.0\n")
        for r, g, b in zip(r_out, g_out, b_out):
            f.write(f"{r:.6f} {g:.6f} {b:.6f}\n")
    print(f"Generated LUT: {path}")


# 1. Generate 6 original LUTs
LUT_SPECS = {
    "lone_portra.cube": (
        "lone PORTRA",
        dict(temp=0.16, tint=0.06, contrast=1.04, sat=0.96, fade=0.03, shoulder=0.35,
             lift_r=0.012, lift_g=0.008, lift_b=0.006, gain_r=1.02, gain_g=1.00, gain_b=0.97,
             gamma_r=1.02, gamma_g=1.00, gamma_b=0.99),
    ),
    "lone_gold.cube": (
        "lone GOLD",
        dict(temp=0.28, tint=0.04, contrast=1.10, sat=1.06, fade=0.02, shoulder=0.28,
             lift_r=0.016, lift_g=0.010, lift_b=0.000, gain_r=1.05, gain_g=1.01, gain_b=0.93,
             gamma_r=1.03, gamma_g=1.01, gamma_b=0.96),
    ),
    "lone_ccd_04.cube": (
        "lone CCD 04",
        dict(temp=-0.26, tint=-0.08, contrast=1.14, sat=0.98, fade=0.01, shoulder=0.12,
             lift_r=0.000, lift_g=0.006, lift_b=0.018, gain_r=0.96, gain_g=1.01, gain_b=1.06,
             gamma_r=0.98, gamma_g=1.00, gamma_b=1.04),
    ),
    "lone_ccd_pro.cube": (
        "lone CCD PRO",
        dict(temp=0.18, tint=-0.04, contrast=1.08, sat=1.02, fade=0.02, shoulder=0.18,
             lift_r=0.010, lift_g=0.008, lift_b=0.000, gain_r=1.03, gain_g=1.02, gain_b=0.94,
             gamma_r=1.02, gamma_g=1.01, gamma_b=0.97),
    ),
    "lone_inst_sq.cube": (
        "lone INST SQ",
        dict(temp=0.10, tint=0.03, contrast=0.98, sat=0.90, fade=0.06, shoulder=0.40,
             lift_r=0.022, lift_g=0.020, lift_b=0.018, gain_r=1.00, gain_g=0.99, gain_b=0.96,
             gamma_r=1.02, gamma_g=1.01, gamma_b=1.00),
    ),
    "lone_inst_mini.cube": (
        "lone INST MINI",
        dict(temp=-0.08, tint=0.02, contrast=0.96, sat=0.94, fade=0.04, shoulder=0.42,
             lift_r=0.014, lift_g=0.018, lift_b=0.022, gain_r=0.99, gain_g=1.01, gain_b=1.03,
             gamma_r=1.04, gamma_g=1.04, gamma_b=1.04),
    ),
}

for fname, (title, cfg) in LUT_SPECS.items():
    write_cube(fname, title, cfg)


def load_template(name):
    with open(os.path.join(CAM_DIR, name), "r", encoding="utf-8") as f:
        return json.load(f)


def save_camera(name, data):
    path = os.path.join(CAM_DIR, name)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    print(f"Generated Camera JSON: {path}")


# 2. Film cameras (template: cpm35.json)
film_ratios = [
    {"id": "ratio_2_3", "label": "3:2", "supportsFrame": False, "width": 2, "height": 3},
    {"id": "ratio_3_4", "label": "4:3", "supportsFrame": False, "width": 3, "height": 4},
]
film_watermarks = {
    "presets": [
        {"id": "date_orange", "name": "橙色日期", "color": "#FF8A3D", "position": "bottom_right", "fontSize": 18, "fontFamily": "DigitalMono"},
        {"id": "none", "name": "无水印"},
    ],
    "editor": {"allowColorChange": True, "allowPositionChange": True, "allowSizeChange": True, "allowOrientationChange": True},
}

# 2a. PORTRA (FREE)
portra = load_template("cpm35.json")
portra["id"] = "lone_portra"
portra["name"] = "PORTRA"
portra["category"] = "film"
portra["mode"] = "photo"
portra["supportsPhoto"] = True
portra["supportsVideo"] = False
portra["focalLengthLabel"] = "35mm"
portra["defaultLook"].update({
    "baseLut": "assets/lut/cameras/lone_portra.cube",
    "baseLutDaylight": "assets/lut/cameras/lone_portra.cube",
    "baseLutIndoor": "assets/lut/cameras/lone_portra.cube",
    "baseLutNight": "assets/lut/cameras/lone_portra.cube",
    "lutStrength": 0.85,
    "contrast": 1.04,
    "saturation": 0.96,
    "temperature": 10,
    "tint": 2.0,
    "grain": 0.55,
    "grainSize": 1.05,
    "grainAmount": 0.09,
    "halation": 0.035,
    "bloom": 0.02,
    "vignette": 0.10,
    "lightLeakAmount": 0.04,
    "sharpen": 0.02,
    "skinHueProtect": True,
    "skinSatProtect": 0.94,
    "fadeAmount": 0.028,
})
portra["modules"]["filters"] = []
portra["modules"]["frames"] = []
portra["modules"]["ratios"] = film_ratios
portra["modules"]["watermarks"] = film_watermarks
portra["defaultSelection"] = {
    "filterId": None, "lensId": "std", "ratioId": "ratio_2_3",
    "frameId": None, "watermarkPresetId": "date_orange", "extraId": None,
}
portra["uiCapabilities"].update({"enableFilter": False, "enableFrame": False, "enableExtra": False, "enableFilmRoll": False})
portra["videoConfig"]["enabled"] = False
portra["meta"] = {"version": "1.0", "premium": False, "sortOrder": 10, "tags": ["film", "warm", "skin", "fine-grain", "free"]}
save_camera("lone_portra.json", portra)

# 2b. GOLD (PRO)
gold = load_template("cpm35.json")
gold["id"] = "lone_gold"
gold["name"] = "GOLD"
gold["category"] = "film"
gold["mode"] = "photo"
gold["supportsPhoto"] = True
gold["supportsVideo"] = False
gold["focalLengthLabel"] = "35mm"
gold["defaultLook"].update({
    "baseLut": "assets/lut/cameras/lone_gold.cube",
    "baseLutDaylight": "assets/lut/cameras/lone_gold.cube",
    "baseLutIndoor": "assets/lut/cameras/lone_gold.cube",
    "baseLutNight": "assets/lut/cameras/lone_gold.cube",
    "lutStrength": 0.88,
    "contrast": 1.12,
    "saturation": 1.06,
    "temperature": 22,
    "tint": 1.5,
    "grain": 0.92,
    "grainSize": 1.35,
    "grainAmount": 0.16,
    "halation": 0.055,
    "bloom": 0.03,
    "vignette": 0.14,
    "lightLeakAmount": 0.06,
    "sharpen": 0.03,
    "skinHueProtect": True,
    "skinSatProtect": 0.96,
    "fadeAmount": 0.02,
})
gold["modules"]["filters"] = []
gold["modules"]["frames"] = []
gold["modules"]["ratios"] = film_ratios
gold["modules"]["watermarks"] = film_watermarks
gold["defaultSelection"] = {
    "filterId": None, "lensId": "std", "ratioId": "ratio_2_3",
    "frameId": None, "watermarkPresetId": "date_orange", "extraId": None,
}
gold["uiCapabilities"].update({"enableFilter": False, "enableFrame": False, "enableExtra": False, "enableFilmRoll": False})
gold["videoConfig"]["enabled"] = False
gold["meta"] = {"version": "1.0", "premium": True, "sortOrder": 20, "tags": ["film", "gold", "street", "grain", "pro"]}
save_camera("lone_gold.json", gold)


# 3. CCD cameras (template: ccd_r.json)
ccd_ratios = [
    {"id": "ratio_3_4", "label": "4:3", "supportsFrame": False, "width": 3, "height": 4},
]
ccd_watermarks = {
    "presets": [
        {"id": "date_cyan", "name": "青白日期", "color": "#8CE4FF", "position": "bottom_right", "fontSize": 18, "fontFamily": "DigitalMono"},
        {"id": "date_white", "name": "冷白日期", "color": "#EBF2F7", "position": "bottom_right", "fontSize": 18, "fontFamily": "DigitalMono"},
        {"id": "none", "name": "无水印"},
    ],
    "editor": {"allowColorChange": True, "allowPositionChange": True, "allowSizeChange": True, "allowOrientationChange": True},
}

# 3a. CCD 04 (FREE)
ccd04 = load_template("ccd_r.json")
ccd04["id"] = "lone_ccd_04"
ccd04["name"] = "CCD 04"
ccd04["category"] = "ccd"
ccd04["mode"] = "photo"
ccd04["supportsPhoto"] = True
ccd04["supportsVideo"] = False
ccd04["focalLengthLabel"] = "35mm"
ccd04["defaultLook"].update({
    "baseLut": "assets/lut/cameras/lone_ccd_04.cube",
    "lutStrength": 0.90,
    "contrast": 1.15,
    "saturation": 0.98,
    "temperature": -24,
    "tint": -6.0,
    "sharpen": 0.11,
    "sharpness": 1.08,
    "grain": 0.45,
    "luminanceNoise": 0.085,
    "chromaNoise": 0.072,
    "noiseAmount": 0.095,
    "chromaticAberration": 0.18,
    "bloom": 0.035,
    "halation": 0.012,
    "vignette": 0.12,
    "lightLeakAmount": 0.0,
})
ccd04["modules"]["filters"] = []
ccd04["modules"]["frames"] = []
ccd04["modules"]["ratios"] = ccd_ratios
ccd04["modules"]["watermarks"] = ccd_watermarks
ccd04["defaultSelection"] = {
    "filterId": None, "lensId": "std", "ratioId": "ratio_3_4",
    "frameId": None, "watermarkPresetId": "date_cyan", "extraId": None,
}
ccd04["uiCapabilities"].update({"enableFilter": False, "enableFrame": False, "enableExtra": False, "enableFilmRoll": False})
ccd04["videoConfig"]["enabled"] = False
ccd04["meta"] = {"version": "1.0", "premium": False, "sortOrder": 30, "tags": ["ccd", "cool", "high-contrast", "flash", "free"]}
save_camera("lone_ccd_04.json", ccd04)

# 3b. CCD PRO (PRO)
ccd_pro = load_template("ccd_r.json")
ccd_pro["id"] = "lone_ccd_pro"
ccd_pro["name"] = "CCD PRO"
ccd_pro["category"] = "ccd"
ccd_pro["mode"] = "photo"
ccd_pro["supportsPhoto"] = True
ccd_pro["supportsVideo"] = False
ccd_pro["focalLengthLabel"] = "38mm"
ccd_pro["defaultLook"].update({
    "baseLut": "assets/lut/cameras/lone_ccd_pro.cube",
    "lutStrength": 0.86,
    "contrast": 1.09,
    "saturation": 1.02,
    "temperature": 14,
    "tint": -3.0,
    "sharpen": 0.09,
    "sharpness": 1.04,
    "grain": 0.42,
    "luminanceNoise": 0.068,
    "chromaNoise": 0.055,
    "noiseAmount": 0.075,
    "chromaticAberration": 0.14,
    "bloom": 0.025,
    "halation": 0.015,
    "vignette": 0.11,
    "lightLeakAmount": 0.0,
})
ccd_pro["modules"]["filters"] = []
ccd_pro["modules"]["frames"] = []
ccd_pro["modules"]["ratios"] = ccd_ratios
ccd_pro["modules"]["watermarks"] = ccd_watermarks
ccd_pro["defaultSelection"] = {
    "filterId": None, "lensId": "std", "ratioId": "ratio_3_4",
    "frameId": None, "watermarkPresetId": "date_white", "extraId": None,
}
ccd_pro["uiCapabilities"].update({"enableFilter": False, "enableFrame": False, "enableExtra": False, "enableFilmRoll": False})
ccd_pro["videoConfig"]["enabled"] = False
ccd_pro["meta"] = {"version": "1.0", "premium": True, "sortOrder": 40, "tags": ["ccd", "warm", "early-digital", "pro"]}
save_camera("lone_ccd_pro.json", ccd_pro)


# 4. Instant cameras (templates: inst_sqc.json & inst_c.json)
# 4a. INST SQ (FREE, 1:1 white frame wide bottom)
inst_sq = load_template("inst_sqc.json")
inst_sq["id"] = "lone_inst_sq"
inst_sq["name"] = "INST SQ"
inst_sq["category"] = "instant"
inst_sq["mode"] = "photo"
inst_sq["supportsPhoto"] = True
inst_sq["supportsVideo"] = False
inst_sq["focalLengthLabel"] = "35mm"
inst_sq["defaultLook"].update({
    "baseLut": "assets/lut/cameras/lone_inst_sq.cube",
    "lutStrength": 0.88,
    "contrast": 0.98,
    "saturation": 0.90,
    "temperature": 8,
    "tint": 2.0,
    "grain": 0.42,
    "halation": 0.025,
    "bloom": 0.03,
    "vignette": 0.10,
    "fadeAmount": 0.06,
    "sharpen": 0.01,
})
inst_sq["modules"]["filters"] = []
inst_sq["modules"]["ratios"] = [
    {"id": "ratio_1_1", "label": "1:1", "supportsFrame": True, "width": 1, "height": 1},
]
inst_sq["modules"]["frames"] = [inst_sq["modules"]["frames"][0]]  # 经典白边相纸（底部留宽）
inst_sq["defaultSelection"] = {
    "filterId": None, "lensId": "std", "ratioId": "ratio_1_1",
    "frameId": "instant_default", "watermarkPresetId": "none", "extraId": None,
}
inst_sq["uiCapabilities"].update({"enableFilter": False, "enableFrame": True, "enableExtra": False, "enableFilmRoll": False})
inst_sq["videoConfig"]["enabled"] = False
inst_sq["meta"] = {"version": "1.0", "premium": False, "sortOrder": 50, "tags": ["instant", "square", "white-frame", "faded", "free"]}
save_camera("lone_inst_sq.json", inst_sq)

# 4b. INST MINI (PRO, 3:4 white frame wide bottom)
inst_mini = load_template("inst_c.json")
inst_mini["id"] = "lone_inst_mini"
inst_mini["name"] = "INST MINI"
inst_mini["category"] = "instant"
inst_mini["mode"] = "photo"
inst_mini["supportsPhoto"] = True
inst_mini["supportsVideo"] = False
inst_mini["focalLengthLabel"] = "35mm"
inst_mini["defaultLook"].update({
    "baseLut": "assets/lut/cameras/lone_inst_mini.cube",
    "lutStrength": 0.84,
    "contrast": 0.96,
    "saturation": 0.94,
    "temperature": -6,
    "tint": 1.5,
    "grain": 0.30,
    "halation": 0.02,
    "bloom": 0.04,
    "vignette": 0.06,
    "fadeAmount": 0.04,
    "sharpen": 0.02,
})
inst_mini["modules"]["filters"] = []
inst_mini["modules"]["ratios"] = [
    {"id": "ratio_3_4", "label": "3:4", "supportsFrame": True, "width": 3, "height": 4},
]
inst_mini["modules"]["frames"] = [inst_mini["modules"]["frames"][0]]  # 经典白边相纸（底部留宽）
inst_mini["defaultSelection"] = {
    "filterId": None, "lensId": "std", "ratioId": "ratio_3_4",
    "frameId": "instant_default", "watermarkPresetId": "none", "extraId": None,
}
inst_mini["uiCapabilities"].update({"enableFilter": False, "enableFrame": True, "enableExtra": False, "enableFilmRoll": False})
inst_mini["videoConfig"]["enabled"] = False
inst_mini["meta"] = {"version": "1.0", "premium": True, "sortOrder": 60, "tags": ["instant", "portrait", "white-frame", "airy", "pro"]}
save_camera("lone_inst_mini.json", inst_mini)
