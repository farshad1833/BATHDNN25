function interpolated_data = Downward_interpolation(grav_file, GG_data, BB0, d, n_batches)
format long;
disp('-------------------------------------------------------------');
disp('** Interpolate the downward continued gravity grids to the **');
disp('** low-pass filtered bathymetry level using linear interp  **');
disp('-------------------------------------------------------------');

% Read grid dimensions from NetCDF file
[lon_1, lat_1, ~] = read_nc_file(grav_file);
%% Creating Water_mask.nc by GMT
lon_min = min(lon_1);
lon_max = max(lon_1);
lat_min = min(lat_1);
lat_max = max(lat_1);

% Calculate latitude spacing
lat_spacing = mean(diff(lat_1));
% Calculate longitude spacing
lon_spacing = mean(diff(lon_1));

% Align ranges with spacings
lon_max = lon_min + floor((lon_max - lon_min) / lon_spacing) * lon_spacing;
lat_max = lat_min + floor((lat_max - lat_min) / lat_spacing) * lat_spacing;

% Format range and spacing strings
range_str = sprintf('%f/%f/%f/%f', lon_min, lon_max, lat_min, lat_max);
spacing_str = sprintf('%f/%f', lon_spacing, lat_spacing);

% Construct and execute the grdlandmask command
command = ['grdlandmask -R', range_str, ' -I', spacing_str, ' -N1/0 -Df -A1 -GWater_mask.nc=nb -V'];
%status = system(command);

% Check if the output file was generated
% if status == 0
%     disp('Water_mask.nc generated successfully.');
% else
%     disp('Error generating Water_mask.nc.');
% end
%%
% Ensure longitude and latitude are row vectors
lon_1 = lon_1(:)'; % Convert to row vector
lat_1 = lat_1(:)'; % Convert to row vector

% Create 3D grids for interpolation
[yy, xx, dd] = meshgrid(lon_1, lat_1, d);
[Y, X] = meshgrid(lon_1, lat_1);

% Scale bathymetry to match depth units
BB0_scaled = BB0 / 1000; % Convert bathymetry to kilometers

% Calculate batch size
total_size = size(yy, 1); % Total number of elements along the first dimension
batch_size = floor(total_size / n_batches); % Calculate batch size
remaining_rows = mod(total_size, n_batches); % Remaining rows for the last batch

% Preallocate the interpolated data array
interpolated_data = NaN(size(yy, 1), size(yy, 2));

% Perform batch interpolation
for i = 1:n_batches
    i
    if i == n_batches
        end_idx = i * batch_size + remaining_rows;
    else
        end_idx = i * batch_size;
    end
    start_idx = (i - 1) * batch_size + 1;

    % Extract subsets for interpolation
    xx_sub = xx(start_idx:end_idx, :, :);
    yy_sub = yy(start_idx:end_idx, :, :);
    dd_sub = dd(start_idx:end_idx, :, :);
    GG_data_sub = GG_data(start_idx:end_idx, :, :);
    BB0_sub = BB0_scaled(start_idx:end_idx, :, :);

    disp(size(yy_sub));
    disp(size(xx_sub));
    disp(size(dd_sub));
    disp(size(GG_data_sub));
    disp(size(GG_data));


    % Check if xx_sub, yy_sub, and dd_sub form a regular grid
    isRegularX = all(abs(diff(unique(xx_sub(:))) - mean(diff(unique(xx_sub(:))))) < 1e-6);
    isRegularY = all(abs(diff(unique(yy_sub(:))) - mean(diff(unique(yy_sub(:))))) < 1e-6);
    isRegularZ = all(abs(diff(unique(dd_sub(:))) - mean(diff(unique(dd_sub(:))))) < 1e-6);

    isRegular = isRegularX && isRegularY && isRegularZ;

    if isRegular
        disp('** is Regular **');
        % Proceed directly with interp3
       
        interpolated_data_sub = interp3(yy_sub, xx_sub, dd_sub, GG_data_sub, ...
            Y(start_idx:end_idx, :), X(start_idx:end_idx, :), -BB0_sub, 'linear');
    else
        disp('** is not Regular **');
        % Re-grid only if the data is irregular
        [xx_regular, yy_regular, dd_regular, GG_regular] = regularizeGrid(xx_sub, yy_sub, dd_sub, GG_data_sub);

        % Use interp3 with the regularized grid
        interpolated_data_sub = interp3(yy_regular, xx_regular, dd_regular, GG_regular, ...
            Y(start_idx:end_idx, :), X(start_idx:end_idx, :), -BB0_sub, 'linear');
    end


    % Perform 3D interpolation

    % interpolated_data_sub = interp3(yy_sub, xx_sub, dd_sub, GG_data_sub, Y(start_idx:end_idx, :), X(start_idx:end_idx, :), -BB0_sub, 'linear');

    % Store the results
    interpolated_data(start_idx:end_idx, :) = interpolated_data_sub;
end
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
function [xx_regular, yy_regular, dd_regular, GG_regular] = regularizeGrid(xx, yy, dd, GG)
% Define regular grid based on unique sorted values of the irregular data
xq = linspace(min(xx(:)), max(xx(:)), size(xx, 1));
yq = linspace(min(yy(:)), max(yy(:)), size(yy, 2));
zq = linspace(min(dd(:)), max(dd(:)), size(dd, 3));

[xx_regular, yy_regular, dd_regular] = ndgrid(xq, yq, zq);

% Interpolate irregular data onto the regular grid
GG_regular = interp3(yy, xx, dd, GG, yy_regular, xx_regular, dd_regular, 'linear', NaN);
end
