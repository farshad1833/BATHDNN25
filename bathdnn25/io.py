"""Reading and writing grids and the training workspace."""

import pickle

import numpy as np
import xarray as xr
from netCDF4 import Dataset

_LON_NAMES = ("lon", "longitude", "x")
_LAT_NAMES = ("lat", "latitude", "y")
_Z_NAMES = ("z", "bathymetry", "elevation")


def read_nc_file(filename):
    """Return ``(lon, lat, z)`` from a GMT-style NetCDF grid.

    The longitude, latitude and value variables are found by name
    (lon/longitude/x, lat/latitude/y, z/bathymetry/elevation).
    """
    with Dataset(filename, "r") as nc:
        names = nc.variables.keys()
        lon_var = next((v for v in names if v.lower() in _LON_NAMES), None)
        lat_var = next((v for v in names if v.lower() in _LAT_NAMES), None)
        z_var = next((v for v in names if v.lower() in _Z_NAMES), None)
        if lon_var is None or lat_var is None or z_var is None:
            raise ValueError(
                f"Missing expected variables in {filename}. Found: {list(names)}"
            )
        return (
            nc.variables[lon_var][:],
            nc.variables[lat_var][:],
            nc.variables[z_var][:],
        )


def load_workspace(filename):
    """Load the pickled workspace written by notebook 01."""
    with open(filename, "rb") as f:
        return pickle.load(f)


def save_workspace(workspace, filename):
    """Pickle the workspace dictionary to ``filename``."""
    with open(filename, "wb") as f:
        pickle.dump(workspace, f)
    print(f"Workspace saved to {filename}")


def write_bathymetry_netcdf(
    grid, lon2d, lat2d, output_file, history="Predicted to exclude land areas"
):
    """Write a predicted bathymetry grid (metres) to a NETCDF4 file with variable ``z``."""
    da = xr.DataArray(
        grid,
        coords={"lat": lat2d[:, 0], "lon": lon2d[0, :]},
        dims=["lat", "lon"],
        name="z",
        attrs={"long_name": "Predicted Bathymetry", "units": "meters"},
    )
    ds = da.to_dataset(name="z")
    ds.attrs = {
        "title": "Predicted Bathymetry Data (BathDNN25)",
        "institution": "University of Newcastle",
        "source": "DNN model predictions",
        "history": history,
        "references": "Salajegheh et al. (2025), Earth and Space Science, doi:10.1029/2025EA004545",
        "comment": "Bathymetry predictions derived from DNN",
    }
    ds["lon"].attrs.update(standard_name="longitude", units="degrees_east")
    ds["lat"].attrs.update(standard_name="latitude", units="degrees_north")
    ds.to_netcdf(output_file, format="NETCDF4")
    print(f"NetCDF file saved to: {output_file}")
    return ds


def as_float_array(x):
    """Convert a (possibly masked) array to a float array with NaN for masked values."""
    return np.ma.filled(np.ma.asarray(x, dtype=float), np.nan)
