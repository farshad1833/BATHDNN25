@echo off
REM Resample the SWOT-derived input grids (VGG, east and north slope) to a
REM global 1-arc-minute geographic grid with GMT grdsample.
REM Each <name>.grd in this folder is written to <name>.nc.

set RES=1m
set REGION=-180/180/-80/80

for %%N in (vgg_swot_2025 east_swot_2025 north_swot_2025) do (
    gmt grdsample %%N.grd -G%%N.nc -I%RES% -R%REGION% -fg
    echo Resampling complete. Output saved to %%N.nc
)

pause
