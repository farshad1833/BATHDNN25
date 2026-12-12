"""Helper functions shared by the BathDNN25 notebooks.

Salajegheh et al. (2025), Earth and Space Science, doi:10.1029/2025EA004545.
"""

from .io import read_nc_file, load_workspace, save_workspace, write_bathymetry_netcdf
from .model import build_bathdnn25, default_callbacks, set_learning_rate
from .evaluation import (
    denormalise,
    residual_statistics,
    regression_metrics,
    predictions_to_grid,
    mask_bathymetry,
)

__all__ = [
    "read_nc_file",
    "load_workspace",
    "save_workspace",
    "write_bathymetry_netcdf",
    "build_bathdnn25",
    "default_callbacks",
    "set_learning_rate",
    "denormalise",
    "residual_statistics",
    "regression_metrics",
    "predictions_to_grid",
    "mask_bathymetry",
]
