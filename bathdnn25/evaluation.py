"""De-normalisation, gridding and accuracy statistics."""

import numpy as np
from sklearn.metrics import mean_absolute_error, mean_squared_error, r2_score


def denormalise(values, mean, std):
    """Undo z-score normalisation: ``values * std + mean``."""
    return np.asarray(values).flatten() * std + mean


def predictions_to_grid(predictions, valid_idx, grid_shape_like):
    """Place 1-D predictions back on the 2-D grid (NaN elsewhere)."""
    grid = np.full_like(grid_shape_like, np.nan, dtype=float)
    grid.ravel()[valid_idx] = predictions
    return grid


def mask_bathymetry(grid, landmask, min_depth=-12000.0):
    """Set land (landmask == 0), positive values and depths below ``min_depth`` to NaN."""
    grid = np.where(landmask == 0, np.nan, grid)
    grid = np.where(grid > 0, np.nan, grid)
    return np.where(grid < min_depth, np.nan, grid)


def residual_statistics(observed, predicted, verbose=True):
    """Return (and print) std, mean, min, max and RMS of ``observed - predicted``."""
    residuals = np.asarray(observed) - np.asarray(predicted)
    stats = {
        "std": float(np.std(residuals)),
        "mean": float(np.mean(residuals)),
        "min": float(np.min(residuals)),
        "max": float(np.max(residuals)),
        "rms": float(np.sqrt(np.mean(residuals**2))),
    }
    if verbose:
        print(f"Standard Deviation of Residuals: {stats['std']:.2f}")
        print(f"Mean of Residuals: {stats['mean']:.2f}")
        print(f"Minimum Residual: {stats['min']:.2f}")
        print(f"Maximum Residual: {stats['max']:.2f}")
        print(f"RMS of Residuals: {stats['rms']:.2f}")
    return residuals, stats


def regression_metrics(observed, predicted, verbose=True):
    """Return (and print) R², MSE and MAE."""
    metrics = {
        "r2": r2_score(observed, predicted),
        "mse": mean_squared_error(observed, predicted),
        "mae": mean_absolute_error(observed, predicted),
    }
    if verbose:
        print("Test Set Results:")
        print(f"R² Score: {metrics['r2']:.4f}")
        print(f"Mean Squared Error (MSE): {metrics['mse']:.2f}")
        print(f"Mean Absolute Error (MAE): {metrics['mae']:.2f}")
    return metrics
