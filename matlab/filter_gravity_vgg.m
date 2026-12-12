% ===================================================================================
% Title: Gravity and Bathymetry Filtering and Visualization 
%% Author: Farshad Salajegheh
% Email: farshad.salajegheh@newcastle.edu.au
% Date: November 2024
%
% Description:
% This script performs  filtering and visualization of gravity and bathymetry data.
% It implements traditional Smith & Sandwell (1994)
% methods alongside alternative cosine tapering filtering approaches (Abulaitijiang, Adili
% Andersen, Ole Baltazar, Sandwell, David, 2019).
%
% The script includes:
% - Data validation: Ensures the gravity and bathymetry grids have matching dimensions.
% - Filtering: Applies various filters like band-pass, low-pass, and high-pass filters
%   with options for downward continuation.
% - Saving: Saves the processed grids to NetCDF files for further analysis.
% - Visualization: Provides dynamic visualizations with colorbars and appropriate labels.
%
% Features:
% - Compatibility with NetCDF files.
% - Automated latitude and longitude detection.
% - Handles both traditional and cosine tapering filtering methods.
% - Flexible customization of filter parameters and depth ranges.
%
% User Inputs:
% - Filter parameters, scaling factors, depth ranges, and input file paths
%   are defined in the script.
%
% Required Functions:
% - `Filter_Bath_Grav`: Applies the specified filtering method to the input grid.
% - `gravity_sandwich_interp`: Interpolates the downward continuation of gravity.
% - `save_grid_to_netcdf`: Saves processed grids to NetCDF files.
% - `get_lat_lon_vars`: Detects latitude and longitude variables in a NetCDF file.
% - `check_grid_dimensions`: Verifies that input grids have matching dimensions.
% - `plotWithVariableName`: Dynamically visualizes grids and generates output images.
%
% traditional_s_and_s: A flag to select the computation method for sFiltering.
%                      Possible values:
%                      - 1: Uses the traditional Sandwell and Smith (1994) method (W1W2).
%                      - 0: Uses the updated Abulaitijiang et al. (2019) method (Cosine tapering of W1).
%                      Set this variable to switch between the two methods depending on
%                      the desired approach for Filtering.
% Notes:
% - Ensure that required NetCDF files (`file_gra` and `file_bat`) are correctly set.
% - Compatible with MATLAB's Mapping Toolbox and NetCDF library.
%

% ===================================================================================

clear all;fclose all;
format long;

% Set GMT and m_map path
addpath('.\m_map')
addpath('.\gmt6.3\bin')

% User-defined parameters
filter = [100, 40, 20, 5]; % Filter parameters (cut-off wavelengths)
A = 81; % Scaling factor for the W2 filter

depth_downward =-2:0.5:11;

file_bat = 'GEBCO_2024_8km_filtered.nc'; 
file_vgg = 'grav_SWOT_02clear2.nc'; 

check_grid_dimensions(file_vgg, file_bat)
% Call the function to check grid dimensions

[~, ~, gra] = read_nc_file(file_vgg);
[~, ~, bat] = read_nc_file(file_bat);
%%
latitudes = linspace(-80, 80, size(gra,1));
longitudes = linspace(-180, 180,  size(gra,2));
clear gra
% Create output folder based on filter parameters and file name

split = 10; % Specifies the size of each latitude chunk (in degrees) to manage latitude dependency of longitudinal spacing
overlap = 2; % Specifies the degree of overlap between consecutive latitude chunks
%%
     low_B_w1 = Filter_Bath_Grav_split(11, file_bat, 'BATH', filter, A, split, overlap, 0); % Low-pass filter
     LowPass_B_W1 = cell2mat(low_B_w1);
     clear low_B_w1



%%
    band_VGG_w1w2_dow = Filter_Bath_Grav_split(1, file_vgg, 'GRAV', filter, A, split, overlap, 1, depth_downward);
    band_w1w2_dow_3d_VGG = cell2mat(reshape(band_VGG_w1w2_dow, 1, 1, []));
    clear band_VGG_w1w2_dow
%%
    BandPass_VGG_downwarded_to_LowPass_B_W1W2 = Downward_interpolation(file_vgg, band_w1w2_dow_3d_VGG, bat, depth_downward, 100);
    clear band_w1w2_dow_3d_VGG
    %%
        % Extract the base name of the input file (remove path and extension)
    [~, base_name, ~] = fileparts(file_vgg);
    
    % Define the output file name based on the input file name
    output_file = sprintf('BandPass_Down_%s.nc', base_name);

    save_grid_to_netcdf('temp.nc', latitudes, longitudes, BandPass_VGG_downwarded_to_LowPass_B_W1W2, '.')
    clear BandPass_VGG_downwarded_to_LowPass_B_W1W2

folder_name_ext = '.';

%%

    
    
    % Define the spacing and region (adjust as needed)
    spacing = '0.016666666666667'; % Grid spacing in degrees
    region = '-180/180/-80.016666666666666/80.016666666666667'; % Optional region specification
    
    % Construct the GMT grdsample command
    cmd = sprintf('gmt grdsample %s -G%s -I%s -fg -R%s -rp', 'temp.nc',output_file, spacing, region);
    
    % Run the command using MATLAB's system function
    [status, cmdout] = system(cmd);
    
    % Check if the command executed successfully
    if status == 0
        fprintf('grdsample executed successfully. Output saved to: %s\n', 'temp.nc');
    else
        fprintf('Error executing grdsample:\n%s\n', cmdout);
    end

%% Define input and output filenames

outputFile = sprintf('%s_resampled_filtered_8km.nc', base_name);
cutoffDeg = 8;  % Gaussian half-width in km

% Construct the GMT command string
cmd = sprintf('grdfilter %s -D3 -Fg%g -G%s -V', output_file, cutoffDeg, outputFile);

% Run the command from MATLAB
[status, result] = system(cmd);

% Display output and check for errors
disp(result);
if status ~= 0
    error('GMT command failed with status %d', status);
end
%% Visualization, the user can put the below line inside a loop to plot all the filtering results
[longitudes, latitudes, gridData] = read_nc_file(outputFile);
% 
%%
function plotWithVariableName(A,folder)
% Get the name of the variable passed as input

filename = A; % The filename
[longitudes, latitudes, gridData] = read_nc_file(filename);
[~, varName, ~] = fileparts(filename); % Remove extension and extract the name% varName = varName(1:end-4)
% Plot with the variable name as the title
f = figure('units', 'normalized', 'outerposition', [0 0 1 1]);
m_proj('mercator', 'long', [min(longitudes) round(max(longitudes))], 'lat', [min(latitudes) max(latitudes)]);
m_pcolor(longitudes, latitudes, gridData);  % Visualize the data
m_grid('linewi', 2, 'tickdir', 'out', 'fontsize', 15, 'FontName', 'Cambria Math', 'FontWeight', 'bold');
m_gshhs_i('color', [0.1 0.1 0.1], 'LineWidth', 0.5);
m_gshhs_i('patch', [.8 .8 .8]);
uplim = prctile(gridData(:), 95);
dowlim = prctile(gridData(:), 5);
clim([dowlim uplim])
colormap(jet(60))
h = colorbar('eastoutside');
h.LineWidth = 2;
h.FontName = 'Cambria Math';
h.FontSize = 20;
h.FontWeight = 'bold';
% Determine ylabel based on the variable name
if contains(varName, '_G')
    yLabelText = 'mGal';
elseif contains(varName, '_B')
    yLabelText = 'Meter';
else
    yLabelText = ''; % Default to empty if no match
end
varName1 = strrep(varName, '_B', '_Bathymetry');
varName2 = strrep(varName1, '_G', '_Gravity');
varName3 = strrep(varName2, '_Down_', '_Downwarded_');
displayName = strrep(varName3, '_', ' ');
ylabel(h, yLabelText) % Assign ylabel dynamically
title(gca, sprintf(displayName), 'FontSize', 20, 'FontName', 'Cambria Math', 'FontWeight', 'bold')
cu =pwd;
cd (folder)
 % exportgraphics(f,[varName,'.jpg'],'ContentType','image','Resolution',300);hold off;
 % close(f);
 cd(cu)
end

%%
function check_grid_dimensions(file_gra, file_bat)
% Check if the dimensions of two NetCDF grids are the same.
%
% Parameters:
%   file_gra: Path to the gravity NetCDF file.
%   file_bat: Path to the bathymetry NetCDF file.
%
% Throws an error if the dimensions do not match.

% Read information about the files
info_gra = ncinfo(file_gra);
info_bat = ncinfo(file_bat);

% Identify variable names for gravity and bathymetry data
data_var_gra = find_variable(info_gra, {'z', 'data', 'values', 'GRAV_data'});
data_var_bat = find_variable(info_bat, {'z', 'data', 'values', 'BATH_data'});

% Error handling for missing variables
if isempty(data_var_gra)
    error('Data variable not found in the gravity file: %s', file_gra);
end
if isempty(data_var_bat)
    error('Data variable not found in the bathymetry file: %s', file_bat);
end

% Get dimensions of the grids
dim_gra = size(ncread(file_gra, data_var_gra));
dim_bat = size(ncread(file_bat, data_var_bat));

% Compare dimensions
if ~isequal(dim_gra, dim_bat)
    error('The dimensions of the grids do not match.\nGravity grid: [%d x %d]\nBathymetry grid: [%d x %d]', ...
        dim_gra(1), dim_gra(2), dim_bat(1), dim_bat(2));
end

% If dimensions match, display success message
fprintf('The dimensions of the grids match: [%d x %d].\n', dim_gra(1), dim_gra(2));
end

function varname = find_variable(info, candidates)
% Finds the first matching variable name from a list of candidates
varname = '';
for i = 1:length(info.Variables)
    if ismember(info.Variables(i).Name, candidates)
        varname = info.Variables(i).Name;
        break;
    end
end
end

%%
function save_grid_to_netcdf(filename, latitudes, longitudes, grid, folder)
% Save a 2D grid to a NetCDF file
%
% Parameters:
%   - filename: Name of the output NetCDF file
%   - latitudes: Latitude vector
%   - longitudes: Longitude vector
%   - grid: 2D grid to be saved

% Delete the file if it exists
cu =pwd;
cd (folder)
if exist(filename, 'file')
    delete(filename);
end

% Create a new NetCDF file
ncid = netcdf.create(filename, 'NETCDF4');

% Define dimensions
lat_dimid = netcdf.defDim(ncid, 'lat', length(latitudes));
lon_dimid = netcdf.defDim(ncid, 'lon', length(longitudes));

% Define variables
lat_varid = netcdf.defVar(ncid, 'lat', 'NC_FLOAT', lat_dimid);
lon_varid = netcdf.defVar(ncid, 'lon', 'NC_FLOAT', lon_dimid);
grid_varid = netcdf.defVar(ncid, 'z', 'NC_FLOAT', [lon_dimid,lat_dimid]);

% End definition mode
netcdf.endDef(ncid);

% Write data to variables
netcdf.putVar(ncid, lat_varid, latitudes);
netcdf.putVar(ncid, lon_varid, longitudes);
netcdf.putVar(ncid, grid_varid, grid');

% Close the NetCDF file
netcdf.close(ncid);

fprintf('Saved grid to %s\n', filename);
cd (cu)
end


%%
function [lon, lat, z] = read_nc_file(filename)
    % Function to read a NetCDF file and extract longitude, latitude, and data values
    % based on different possible variable names.
    %
    % Parameters:
    %   - filename: Name of the NetCDF file to be read.
    %
    % Returns:
    %   - lon: Longitude values (or x-coordinates)
    %   - lat: Latitude values (or y-coordinates)
    %   - z: Data values
    
    % Open the NetCDF file
    ncid = netcdf.open(filename, 'NC_NOWRITE');
    try
        % Get the number of variables in the file
        [~, numVars, ~, ~] = netcdf.inq(ncid);

        % Initialize variables
        lon = [];
        lat = [];
        z = [];

        % Loop through variables to identify longitude, latitude, and data values
        for varid = 0:numVars-1
            varName = netcdf.inqVar(ncid, varid);

            % Match longitude or x variable
            if any(strcmpi(varName, {'lon', 'longitude', 'x'}))
                lon = double(netcdf.getVar(ncid, varid));
            end

            % Match latitude or y variable
            if any(strcmpi(varName, {'lat', 'latitude', 'y'}))
                lat = double(netcdf.getVar(ncid, varid));
            end

            % Match data values variable
            if any(strcmpi(varName, {'z', 'value'}))
                z = double(netcdf.getVar(ncid, varid));
            end
        end

        % Check if all required variables were found
        if isempty(lon)
            error('Longitude (or x) variable not found in the file.');
        end
        if isempty(lat)
            error('Latitude (or y) variable not found in the file.');
        end
        if isempty(z)
            error('Data values (z) variable not found in the file.');
        end

    catch ME
        % Close the file if an error occurs and rethrow the error
        netcdf.close(ncid);
        rethrow(ME);
    end

    % Close the NetCDF file
    netcdf.close(ncid);

    % Ensure dimensions are consistent
    if isrow(lon)
        lon = double(lon(:)); % Ensure longitude is a column vector
    end
    if isrow(lat)
        lat = double(lat(:)); % Ensure latitude is a column vector
    end

    % Transpose `z` if dimensions mismatch with lon and lat
    if size(z, 1) ~= length(lat) || size(z, 2) ~= length(lon)
        z = double(z');
    end
end

%%
function regions = subdivide_grid(lon, lat, data, lon_step, lat_step)
    % Subdivide the grid into smaller regions
    %
    % Parameters:
    %   - lon: Longitude values
    %   - lat: Latitude values
    %   - data: Grid data
    %   - lon_step: Longitude step size
    %   - lat_step: Latitude step size
    %
    % Returns:
    %   - regions: A cell array where each cell contains a struct with lon, lat, and data for a sub-region.

    regions = {};
    lon_min = min(lon);
    lon_max = max(lon);
    lat_min = min(lat);
    lat_max = max(lat);

    region_idx = 1;
    for lon_start = lon_min:lon_step:lon_max-lon_step
        for lat_start = lat_min:lat_step:lat_max-lat_step
            lon_mask = lon >= lon_start & lon < lon_start + lon_step;
            lat_mask = lat >= lat_start & lat < lat_start + lat_step;

            % Extract sub-grid
            sub_lon = lon(lon_mask);
            sub_lat = lat(lat_mask);
            sub_data = data(lat_mask, lon_mask);

            % Store the region in the cell array
            regions{region_idx} = struct('lon', sub_lon, 'lat', sub_lat, 'data', sub_data);
            region_idx = region_idx + 1;
        end
    end
end

