@echo off
setlocal enabledelayedexpansion

REM Set input and output filenames
set INPUT_IMG=topo_ship.img
set TEMP_GRD=temp.grd
set TEMP_CUT_GRD=temp_cut.grd
set TEMP_RESAMPLED_GRD=temp_resampled.grd
set OUTPUT_NC=topo_ship.nc

set X_INC=0.0166666666667
set Y_INC=0.0166666666667

REM Delete temporary files if they exist
if exist %TEMP_GRD% del %TEMP_GRD%
if exist %TEMP_CUT_GRD% del %TEMP_CUT_GRD%
if exist %TEMP_RESAMPLED_GRD% del %TEMP_RESAMPLED_GRD%
if exist %OUTPUT_NC% del %OUTPUT_NC%

REM Convert GMT IMG to GRD
gmt img2grd %INPUT_IMG% -R-180/180/-80/80 -I1m -G%TEMP_GRD%

REM Ensure exact latitude match before resampling
gmt grdcut %TEMP_GRD% -G%TEMP_CUT_GRD% -R-180/180/-80/80 -fg

REM Resample GRD to 1-minute resolution and save as intermediate NetCDF
gmt grdsample %TEMP_CUT_GRD% -G%TEMP_RESAMPLED_GRD% -I1m -fg

REM FINAL STEP: Force exact latitude bounds to remove precision errors
gmt grdcut %TEMP_RESAMPLED_GRD% -G%TEMP_GRD% -R-180/180/-80/80 -fg

gmt grdsample %TEMP_GRD% -G%OUTPUT_NC% -I%X_INC%/%Y_INC% -R-180/180/-80/80  -fg


echo Conversion complete: "%INPUT_IMG% -> %OUTPUT_NC%"
pause
