METALS = ("gold", "silver", "rose", "mint")
OPTIONS = {"backdrop": ("night", "forest", "hearth"), "gift": ("chocolate", "cookie", "music"), "ribbon": METALS, "lights": ("fairy", "drop", "stars", "none"), "weather": ("auto", "off", "light", "steady", "heavy"), "palette": ("pine", "ice", "plum", "amber"), "ground": ("pair", "cluster", "clear", "bear", "train", "village"),
           "crown": ("star", "snow", "none", "comet"), "ornament": ("pearl", "crystal", "ruby", "gold")}
for feature in ("moon","aurora","wildlife","fire","chocolate","cookie","music","bear","train","wire","bulbs","topper","beads"):
    OPTIONS[feature] = ("off", "on")
PROPS = ("candy", "candle", "wreath")
for prop in PROPS:
    OPTIONS[prop] = ("off", "nw", "n", "ne", "w", "e", "sw", "s", "se")
COLORS = {"#e48390", "#edc87e", "#9fd6df", "#83c8a6", "#c0a7ef", "#f1e8d6"}
