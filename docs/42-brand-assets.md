# Approved FAUNEX artwork

The Nexus Ribbon silhouette was traced from the owner-selected raster concept; it is not an original editable vector master. The trace preserves the animal silhouette, orbital ribbon and network cut-out, with cocoa and purple substitutions. The owner has not specified exact hex values. Flutter renders the SVG directly. The Android client-preview CI regenerates native launcher PNGs; the same generator prepares iOS AppIcon assets after native scaffold creation. No new app identifier was introduced.

Local setup after flutter create: install CairoSVG and run python scripts/generate_faunex_icons.py apps/mobile. Native splash and design review at small icon sizes remain separate acceptance tasks.