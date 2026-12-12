@echo off
REM Batch file to resample NetCDF grid using GMT

REM Define input and output file names
set INPUT=bathymetry_model_24576_feature_12_no_B_LP.nc
set OUTPUT=bathymetry_model_24576_feature_12_no_B_LP_re.nc

REM Define resolution and region
set RES=1m
set REGION=-180/180/-80/80

REM Run GMT grdsample with -fg for geographic coordinates
gmt grdsample %INPUT% -G%OUTPUT% -I%RES% -R%REGION% -fg

echo Resampling complete. Output saved to %OUTPUT%
pause
