"""Every piece of the town kit by name."""
from functools import partial

from forms import (arcade, bay_front, billboard, corner_turret, curled_lamp, mast, terrace, yard)
from harbour import (boat, bollard, container, crane, goods, hall, planter,
                     table)
from houses import town_house
from landmarks import church, gate, lighthouse
from rest import canopy, chevron, shop, stop_sign, truck

PIECES = {
    "coast_a": partial(town_house, 11, 3, 8.4),
    "coast_b": partial(town_house, 12, 2, 9.0, True),
    "coast_c": partial(corner_turret, 81),
    "coast_d": partial(town_house, 14, 4, 8.2),
    "coast_e": partial(arcade, 82),
    "coast_f": partial(town_house, 16, 3, 8.6, True),
    "coast_g": partial(town_house, 27, 4, 10.6, False, False),
    "coast_i": partial(bay_front, 83),
    "coast_j": partial(yard, 84),
    "coast_k": partial(terrace, 85),
    "coast_l": partial(bay_front, 86, 3, 10.4),
    "coast_h": partial(town_house, 28, 2, 7.6, True, False),
    "hall_a": partial(hall, 41, 22.0),
    "hall_b": partial(hall, 42, 16.5),
    "container": container,
    "crane": crane,
    "boat_a": partial(boat, 51),
    "boat_b": partial(boat, 52),
    "lantern": curled_lamp,
    "mast": mast,
    "billboard": billboard,
    "goods_a": partial(goods, 61),
    "goods_b": partial(goods, 62),
    "planter_a": partial(planter, 63),
    "planter_b": partial(planter, 64),
    "table": table,
    "bollard": bollard,
    "gate_2": partial(gate, 5.4),
    "gate_3": partial(gate, 7.9),
    "church_coast": church,
    "church_alpine": partial(church, True),
    "lighthouse": lighthouse,
    "canopy": canopy,
    "rest_shop": shop,
    "truck_a": partial(truck, (0.50, 0.05, 0.04), (0.78, 0.78, 0.76)),
    "truck_b": partial(truck, (0.05, 0.16, 0.34), (0.60, 0.34, 0.08)),
    "stop_sign": stop_sign,
    "chevron": chevron,
}
# Which file each piece goes to. Only what a town needs gets loaded.
FILES = {
    "coast": [name for name in PIECES if name.startswith("coast_")],
    "rest": ["canopy", "rest_shop", "truck_a", "truck_b", "stop_sign", "chevron"],
    "harbour": ["hall_a", "hall_b", "container", "crane", "boat_a", "boat_b", "lighthouse", "bollard", "mast"],
    "street": ["lantern", "billboard", "goods_a", "goods_b", "planter_a", "planter_b", "table", "gate_2", "gate_3",
               "church_coast", "church_alpine"],
}
# Pieces with a second, plain shape for the distance.
FAR = ("coast_", "church_")
