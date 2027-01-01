# Landscapes in Blender and Godot

Start with a believable landform. Erosion or real elevation data can give a mountain a clearer shape than noise alone. Lay out the road as a curve and fit the terrain around it. A small set of rock meshes can cover a large area when rotated, scaled and grouped into formations. Bake fine detail into normal maps, blend materials by slope and height, and try triplanar mapping where textures stretch on steep faces. [Large terrains in Houdini](https://80.lv/articles/using-houdini-for-large-terrains-006sdf) · [Building a racing game with your own engine](https://80.lv/articles/building-a-racing-game-with-your-own-engine)

## Make an approaching mountain feel closer

Keep far ridges simple and use haze to separate them. Give a mountain the road approaches enough depth for parallax. Keep its silhouette recognizable as strata, ledges and vegetation come into view. Compare the same approach from the chase camera in motion. Look for visible swaps, seams and shimmering, and check the full route at dusk so distant rock and foam do not stay too bright. [Coastal look issue](https://github.com/orltom/rush/issues/8)

Godot can generate mesh LODs for imported models. For generated terrain, try distance-based material detail first and compare explicit mesh levels if the silhouette needs them. Test transitions on the project's Compatibility renderer before relying on fades. [Godot mesh LOD](https://docs.godotengine.org/en/4.5/tutorials/3d/mesh_lod.html) · [Godot visibility ranges](https://docs.godotengine.org/en/4.5/tutorials/3d/visibility_ranges.html)

## Sources to evaluate

| Source | What it offers |
| --- | --- |
| [Poly Haven](https://polyhaven.com/license) | CC0 rock, plant and terrain scans. Start with `rock_face_01`, `namaqualand_cliff_01`, `coastal_cliff_01` or `cliff_side`. Some tree scans have millions of triangles. Simplify them or bake distant versions before importing. |
| [swissALTI3D](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices) | Swiss elevation data for alpine terrain. Follow the attribution terms for the selected dataset. |
| [USGS 3DEP](https://catalog.data.gov/dataset/usgs-1-meter-digital-elevation-model-d8a6f) | US elevation data for canyon terrain. Check the metadata for the files you use. |
| [Terrain3D](https://github.com/TokisanGames/Terrain3D) | An MIT-licensed terrain system for Godot. Try it on a small scene before adding a native dependency. |
| [A.N.T. Landscape](https://docs.blender.org/manual/en/latest/addons/add_mesh/ant_landscape.html) | A Blender tool for experimenting with generated terrain and erosion. |

A small authoring study tested Blender displacement and glTF export in the cloud and downloaded a Poly Haven asset. The elevation datasets were candidates. For other libraries, including Quaternius, check the terms on the specific pack for redistribution of source files. Record the source and license as each asset is added. [Asset licensing decision](../adr/ADR-007-asset-provenance-and-licenses.md)
