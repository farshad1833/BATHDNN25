#!/bin/bash

# Input and output filenames
INPUT_IMG="grav_SWOT_01.img"
TEMP_GRD="temp.grd"
TEMP_CUT_GRD="temp_cut.grd"
TEMP_RESAMPLED_GRD="temp_resampled.grd"
OUTPUT_NC="grav_SWOT_01.nc"

X_INC="0.0166666666667"
Y_INC="0.0166666666667"

# Delete temporary files if they exist
rm -f "$TEMP_GRD" "$TEMP_CUT_GRD" "$TEMP_RESAMPLED_GRD" "$OUTPUT_NC"

# Convert byte order from LE to BE (important step)
dd if="$INPUT_IMG" of="topo_ship_BE.img" bs=21600 conv=swab

# Update INPUT_IMG to point to converted BE file
INPUT_IMG="topo_ship_BE.img"

# Convert GMT IMG to GRD
gmt img2grd "$INPUT_IMG" -R-180/180/-80/80 -I1m -G"$TEMP_GRD"

# Ensure exact latitude match before resampling
gmt grdcut "$TEMP_GRD" -G"$TEMP_CUT_GRD" -R-180/180/-80/80 -fg

# Resample GRD to 1-minute resolution and save as intermediate GRD
gmt grdsample "$TEMP_CUT_GRD" -G"$TEMP_RESAMPLED_GRD" -I1m -fg

# Final Step: Force exact latitude bounds to remove precision errors
gmt grdcut "$TEMP_RESAMPLED_GRD" -G"$TEMP_GRD" -R-180/180/-80/80 -fg

gmt grdsample "$TEMP_GRD" -G"$OUTPUT_NC" -I"$X_INC"/"$Y_INC" -R-180/180/-80/80 -fg

gmt grdmath "$OUTPUT_NC" 10 DIV = "$OUTPUT_NC"

echo "Conversion complete: $INPUT_IMG -> $OUTPUT_NC"
