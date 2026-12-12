@echo off
REM Batch file to resample NetCDF grid using GMT

REM Define input and output file names
set INPUT=vgg_swot_2025.grd
set OUTPUT=vgg_swot_2025.nc

REM Define resolution and region
set RES=1m
set REGION=-180/180/-80/80

REM Run GMT grdsample with -fg for geographic coordinates
gmt grdsample %INPUT% -G%OUTPUT% -I%RES% -R%REGION% -fg
echo Resampling complete. Output saved to %OUTPUT%


REM Define input and output file names
set INPUT=east_swot_2025.grd
set OUTPUT=east_swot_2025.nc



REM Run GMT grdsample with -fg for geographic coordinates
gmt grdsample %INPUT% -G%OUTPUT% -I%RES% -R%REGION% -fg
echo Resampling complete. Output saved to %OUTPUT%


REM Define input and output file names
set INPUT=north_swot_2025.grd
set OUTPUT=north_swot_2025.nc



REM Run GMT grdsample with -fg for geographic coordinates
gmt grdsample %INPUT% -G%OUTPUT% -I%RES% -R%REGION% -fg
echo Resampling complete. Output saved to %OUTPUT%



pause
