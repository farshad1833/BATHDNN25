@echo off
REM Define variables
set REGION_GLOBAL=90/180/-60/0
set RESOLUTION=1m
set COARSE_RESOLUTION=10m
set INPUT_BATHY=bathymetry_model_12288_resampled.nc
set COASTLINE=australia_coastline.xy
set BUFFER_INITIAL=buffer_100km.nc
set BUFFER_RESAMPLED=buffer_100km_resampled.nc
set OUTPUT_BATHY=coastal_bathymetry.nc

REM Step 1: Extract Australia's coastline to restricted region
echo Extracting Australia's coastline...
gmt coast -R%REGION_GLOBAL% -Df -M -W1p,black > %COASTLINE%
if errorlevel 1 (
    echo Failed to extract coastline data.
    exit /b 1
)

REM Step 2: Create a coarse 100 km buffer
echo Creating a coarse 100 km buffer around the coastline...
gmt grdmask %COASTLINE% -R-180/180/-80/80 -I%COARSE_RESOLUTION% -NNaN/1/1 -Gbuffer_coarse.nc -S200k
if errorlevel 1 (
    echo Failed to create coarse buffer mask.
    exit /b 1
)

REM Step 3: Resample the coarse buffer to match bathymetry resolution
echo Resampling the coarse buffer to match the bathymetry grid...
gmt grdsample buffer_coarse.nc -R%INPUT_BATHY% -I%RESOLUTION% -G%BUFFER_INITIAL%
if errorlevel 1 (
    echo Failed to resample buffer grid.
    exit /b 1
)

REM Step 4: Apply the buffer mask to the bathymetry grid
echo Applying the buffer mask to extract coastal bathymetry...
gmt grdmath %INPUT_BATHY% %BUFFER_INITIAL% MUL = %OUTPUT_BATHY%
if errorlevel 1 (
    echo Failed to apply buffer mask to bathymetry data.
    exit /b 1
)

REM Notify success
echo Coastal bathymetry data successfully extracted to %OUTPUT_BATHY%.
