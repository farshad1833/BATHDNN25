function filtered_Gravity_bathymetry = Filter_Bath_Grav_split(mode, file, type, filter, A, split_size, overlap , down, dd)
% This function applies various filters to gravity or bathymetry data.
%% Author: Farshad Salajegheh (November 2024)
% Based on:
% Abulaitijiang, Andersen, Sandwell (2019), Smith & Sandwell (1994)
%
% Parameters:
%   mode: Filter mode (integer) determining the type of filter to apply.
%   file: Path to the NetCDF file containing input data.
%   type: Data type ('BATH' for bathymetry, 'GRAV' for gravity).
%   filter: Filter parameters (e.g., cut-off wavelengths).
%   A: Scaling factor for W2 filter.
%   down: If 1, performs downward continuation using depth vector dd.
%   dd: Depth vector for downward continuation (if down == 1).
% NOTES:

% Dividing the study area into smaller latitude-based sections with a 5° overlap
% between adjacent sections to minimize latitude-dependent biases in data processing.
% This function applies various filters to gravity or bathymetry data.
%% Filter Modes Description
% Mode 1  : W1*W2 filter with flex_response wavelength (135km), Smith & Sandwell (1994)
% Mode 2  : Gaussian filter with specified cut-off wavelength
% Mode 3  : Cosine tapering window filter, depth-independent
% Mode 4  : W1 filter using Cosine tapered, W2 filter using Smith & Sandwell's W2
% Mode 11 : Low-pass filter for Bathymetry (Smith & Sandwell, [1-W1])
% Mode 13 : Cosine tapered low-pass filter for Bathymetry. [1-Wcos]
% Mode 21 : High-pass filter for input GRID [1-W2]
% Mode 23 : Cosine tapered High-pass filter 


% Validate inputs
if down == 1 && nargin < 9
    error('Depth vector "dd" must be provided when down == 1.');
end


format long;

% Set flexural parameters
flex = 135.0; % Flexural waveband (wavelength >135 km removed)
crust = 7; % Normal ocean crust thickness in km

% Display filtering process info
disp('-------------------------------------------------------------');
disp(['** Filtering in process **', ' mode = ', num2str(mode)]);
disp(['** NC file = ', file]);

if down == 1 && nargin < 7
    error('Depth vector "dd" must be provided when down == 1.');
end

% Default depth if downward continuation is not applied
if down == 0
    dd = 0.0;
end

% Parse cosine taper parameters if mode requires them
if mod(mode, 10) == 3 || mod(mode, 10) == 4
    lc = 1 / filter(1);
    lp = 1 / filter(2);
    hp = 1 / filter(3);
    hc = 1 / filter(4);
    fprintf('Cosine taper parameters: %.2f %.2f %.2f %.2f (km)\n', lc, lp, hp, hc);
end

% Load NetCDF data
[lon_1, lat_1, data] = read_nc_file(file);



% Optionally split the area
if split_size > 0
    % Define latitude bands based on user-defined split size and overlap
    lat_min = min(lat_1);
    lat_max = max(lat_1);
    lat_bands = lat_min:split_size:lat_max;

    lat_ranges = [];
    for i = 1:length(lat_bands)-1
        if i == 1
            % First band starts without overlap
            lat_ranges = [lat_ranges; lat_bands(i), lat_bands(i+1) + overlap];
        elseif i == length(lat_bands)-1
            % Last band ends without missing any part of lat_max
            lat_ranges = [lat_ranges; lat_bands(i) - overlap, lat_max];
        else
            % All other bands overlap by the user-defined value
            lat_ranges = [lat_ranges; lat_bands(i) - overlap, lat_bands(i+1) + overlap];
        end
    end
else
    % No splitting, process the entire area
    lat_ranges = [min(lat_1), max(lat_1)];
end

% Initialize output as a cell array to store results for each depth
filtered_Gravity_bathymetry = cell(1, length(dd));

% Loop over depths for filtering
for jj = 1:length(dd)
    current_dd = dd(jj);
    if length(dd) > 1
        disp(['** Processing downward continuation depth: ', num2str(current_dd), ' km **']);
    end

    % Initialize matrix for the current depth
    filtered_result = nan(size(data));

    % Loop through latitude bands with overlap
% Loop through latitude bands with overlap
for band = 1:size(lat_ranges, 1)
    % Get the latitude range for the current band
    lat_range = lat_ranges(band, :);

    % Extract the data for the current latitude band
    lat_mask = (lat_1 >= lat_range(1) & lat_1 <= lat_range(2));
    data_subset = data(lat_mask, :);
    lat_subset = lat_1(lat_mask);

    % Extend edges of the data grid for this band
    [gravityMatrixPadded, rowStart, rowEnd, colStart, colEnd] = ExtendEdges(data_subset, 'extendedge', 'cosine', 0.2);


        % Compute Earth's radius and spacing
        delx = mean(diff(lon_1)); % Longitude spacing in degrees
        dely = mean(diff(lat_subset)); % Latitude spacing in degrees
        earthRadius = 6371; % Earth's radius in kilometers

        dx_mean = (2 * pi * earthRadius) * cosd(mean(lat_subset)) * delx / 360; % Longitude spacing at mean latitude
        dy_mean = (2 * pi * earthRadius) * dely / 360; % Latitude spacing
        DD(band) = max(dx_mean , dy_mean);

        % Frequency steps
        dfx = 1 / dx_mean;
        dfy = 1 / dy_mean;

        % Frequency grid setup for this band
        [Mp, Np] = size(gravityMatrixPadded);
        [u, v] = meshgrid(linspace(-0.5 * dfx, 0.5 * dfx, Np), linspace(-0.5 * dfy, 0.5 * dfy, Mp));
        radius = sqrt(u.^2 + v.^2); % Radial frequency grid

        %% Filtering Logic for this band
        % Compute low-pass filter (W2)
        WWW2_G = 1 + A * (radius.^4) .* exp(4 * pi * radius * current_dd);

        % Compute filters based on mode
        if mode == 4
            % Cosine tapered band-pass filter (W1)
            WWW1 = ones(size(radius));
            WWW1(radius < lp) = 0.5 * (1 + cos(pi * (radius(radius < lp) - lp) / (lc - lp)));
            WWW1(radius < lc) = 0.0;
        elseif mode == 1 || mode == 11
            % High-pass filter (W1) based on Smith & Sandwell
            phi_lambda = 1.0 ./ (1 + (radius * flex).^4);
            WWW1 = 1 - exp(-2.0 * pi * crust * radius) .* phi_lambda;
        elseif mode == 2
            % Gaussian filter (W1)
            WWW1 = 1 - exp(-2.0 * pi^2 * radius.^2 * 30.0^2);
        end

        if mod(mode, 10) == 3
            % Cosine taper filter
            WWcos = ones(size(radius));
            WWcos(radius < lp) = 0.5 * (1 + cos(pi * (radius(radius < lp) - lp) / (lc - lp)));
            WWcos(radius < lc) = 0.0;
            WWcos(radius > hp) = 0.5 * (1 + cos(pi * (radius(radius > hp) - hp) / (hc - hp)));
            WWcos(radius > hc) = 0.0;
        end


        % Determine the applied filter based on the mode
        switch mode
            case {4, 1, 2}
                % W1 or W1/W2 filtering
                filter_applied = WWW1 ./ WWW2_G;
            case 3
                % Cosine taper filter
                filter_applied = WWcos;
            case 11
                % Low-pass filter [1 - W1]
                filter_applied = 1 - WWW1;
            case 13
                % Cosine tapered low-pass filter
                filter_applied = 1 - WWcos;
                filter_applied(radius >= lp) = 0.0; % Suppress high frequency
            case 21
                % High-pass filter for input GRID
                filter_applied = 1 - 1.0 ./ WWW2_G;
            case 23
                % Cosine tapered high-pass filter
                filter_applied = 1 - WWcos;
                filter_applied(radius < lp) = 0.0; % Suppress low frequency
            otherwise
                error('Invalid mode specified');
        end

        % Perform FFT-based filtering
        F = fftshift(fft2(gravityMatrixPadded));
        if strcmp(type, 'GRAV')
            filteredF = F .* filter_applied .* exp(2 * pi * radius * current_dd);
        elseif strcmp(type, 'BATH')
            filteredF = F .* filter_applied;
        else
            error('Invalid type specified. Use ''GRAV'' or ''BATH''.');
        end

        % Transform back to spatial domain and crop to original size
        filtered_band = real(ifft2(ifftshift(filteredF)));

        % Store filtered results for this band
        lat_mask_full = find(lat_mask);

        

        %%

        filtered_result(lat_mask_full, :) = nanmean(cat(3, ...
            filtered_result(lat_mask_full, :), ...
            filtered_band(rowStart:rowEnd, colStart:colEnd)), 3);


    end





    filtered_Gravity_bathymetry{jj} = filtered_result;
    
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

% Transpose z if dimensions mismatch with lon and lat
if size(z, 1) ~= length(lat) || size(z, 2) ~= length(lon)
    z = double(z');
end
end

%%
function [AA, rowStart, rowEnd, colStart, colEnd] = ExtendEdges(BB, flag, taperType, taperWidth)
    % Function to extend matrix edges with optional tapering.
    %
    % Parameters:
    %   BB: Original matrix to be extended.
    %   flag: Extension method ('zeropad' or 'extendedge').
    %   taperType: Tapering type ('cosine' only for now).
    %   taperWidth: Width of the taper (0 to 1, for cosine).
    %
    % Returns:
    %   AA: Extended matrix with applied tapering.
    %   rowStart, rowEnd: Indices of the original rows in the extended matrix.
    %   colStart, colEnd: Indices of the original columns in the extended matrix.

    % Original matrix dimensions
    [mo, no] = size(BB);

    % Padding size
    padSizeRow = ceil(mo * taperWidth); % 15% of rows
    padSizeCol = ceil(no * taperWidth); % 15% of columns
    mg = mo + 2 * padSizeRow; % New row size
    ng = no + 2 * padSizeCol; % New column size

    % Initialize extended matrix with zeros
    AA = zeros(mg, ng);

    % Place the original matrix in the center
    rowStart = padSizeRow + 1;
    rowEnd = rowStart + mo - 1;
    colStart = padSizeCol + 1;
    colEnd = colStart + no - 1;
    AA(rowStart:rowEnd, colStart:colEnd) = BB;

    % Handle edge extension
    if strcmpi(flag, 'extendedge')
        % Extend right and left edges
        for i = 1:padSizeCol
            % Right side extension
            AA(rowStart:rowEnd, colEnd + i) = 0.5 * (BB(:, end) + BB(:, 1)) + ...
                0.5 * (BB(:, end) - BB(:, 1)) * cos(pi * i / padSizeCol);
            % Left side extension
            AA(rowStart:rowEnd, colStart - i) = 0.5 * (BB(:, 1) + BB(:, end)) + ...
                0.5 * (BB(:, 1) - BB(:, end)) * cos(pi * i / padSizeCol);
        end

        % Extend top and bottom edges
        for i = 1:padSizeRow
            % Bottom side extension
            AA(rowEnd + i, :) = 0.5 * (AA(rowEnd, :) + AA(rowStart, :)) + ...
                0.5 * (AA(rowEnd, :) - AA(rowStart, :)) * cos(pi * i / padSizeRow);
            % Top side extension
            AA(rowStart - i, :) = 0.5 * (AA(rowStart, :) + AA(rowEnd, :)) + ...
                0.5 * (AA(rowStart, :) - AA(rowEnd, :)) * cos(pi * i / padSizeRow);
        end

        % Apply cosine tapering if specified
        if strcmpi(taperType, 'cosine')
            % Generate tapering windows
            taperRow = tukeywin(mg, taperWidth);
            taperCol = tukeywin(ng, taperWidth);
            taperWindow = taperRow * taperCol';

            % Apply the tapering window to the extended matrix
            AA = AA .* taperWindow;
        end
    end
end



