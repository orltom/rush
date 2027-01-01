class_name SceneryStyle
extends Resource
## How the land along a road looks: its colours and what grows there. The shape comes from
## the sections of the track. The defaults are the Pacific coast.

@export_group("Ground")
@export var rock := Color("8a7868")
@export var scrub := Color(0.21, 0.24, 0.12)
## How much more of the ground is green than on the coast.
@export var scrub_cover := 0.0
@export var haze := Color(0.35, 0.37, 0.46)
## Flat ground above this height is white.
@export var snow_line_m := 100000.0
## Strength of the coloured layers in the rock, from 0 to 1.
@export var bands := 0.0
## Steps in the slope, from 0 for a smooth one to 1 for a staircase.
@export var terraces := 0.0
## Layers of land.gdshader: rock, the ground on level places, loose stones and the ground
## seen closely. The tints are applied to the photographs.
@export var rock_layer := 0
@export var rock_tile_m := 9.0
@export var ground_layer := 4
@export var scree_layer := 5
@export var near_layer := 7
@export var rock_tint := Color(0.80, 0.74, 0.68)
@export var ground_tint := Color(0.92, 0.86, 0.66)
## How much of the slope carries ground instead of rock, from 0 to 1.
@export var cover := 0.45
## The far side is a valley or a second wall instead of the sea.
@export var valley := false

@export_group("Plants per 200 m")
@export var foliage := Color.WHITE
@export var grass := 110
@export var bushes := 60
@export var stones := 14
@export var outcrops := 7
## Pictures of scanned plants in tracks/scenery/plants, and the rows of trees and bushes.
@export_enum("coast", "fir", "scrub", "desert") var tree_sheet := "coast"
@export var tree_rows := PackedInt32Array([0, 1, 2, 3, 4])
@export var tree_groups := 11
## Smallest and largest size compared to the scan.
@export var tree_scale := Vector2(1.5, 2.5)
@export var tree_tint := Color.WHITE
@export_enum("coast", "fir", "scrub", "desert") var bush_sheet := "scrub"
@export var bush_rows := PackedInt32Array([0, 1, 2, 3, 4])
@export var bush_scale := Vector2(0.7, 1.7)
@export var bush_tint := Color(0.62, 0.62, 0.50)
## Scanned rocks in tracks/scenery/rocks.
@export_enum("moss", "dry") var rocks := "dry"
@export var rock_paint := Color.WHITE
## Lowest and highest place on the slope, as a share of its height.
@export var tree_belt := Vector2(0.15, 0.8)

## Cacti, camps and vultures of the desert.
@export var canyon_life := false

@export_group("Skyline")
@export var ridge := Color("495364")
@export var ridge_haze := Color(0.45, 0.40, 0.52)
@export var ridge_height := 1.0
## Flat tops instead of peaks.
@export var mesas := false

@export_group("Buildings")
@export_enum("coast", "alpine", "desert") var town := "coast"
