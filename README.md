# BathDNN25: global bathymetry from SWOT altimetry with deep neural networks

This repository holds the code behind **BathDNN25**, a global seafloor bathymetry model predicted by a deep neural network (DNN) from SWOT-derived marine gravity products and trained on 34,485,514 shipborne soundings.

> Salajegheh, F., Deng, X., Andersen, O. B., Coleman, R., & Khaki, M. (2025). SWOT global bathymetry modeling using deep neural networks trained on multiple geophysical features. *Earth and Space Science*, 12(11), e2025EA004545. https://doi.org/10.1029/2025EA004545

## Overview

Wide-swath altimetry from the Surface Water and Ocean Topography (SWOT) mission resolves the marine gravity field at shorter wavelengths than conventional nadir altimetry. BathDNN25 uses SWOT-derived gravity, vertical gravity gradient (VGG) and deflections of the vertical, together with filtered versions of these fields, as inputs to a fully connected DNN that predicts depth at every ocean grid node.

Key points from the paper:

- **Multi-scale inputs.** The model uses gravity anomaly, VGG and north/east deflections of the vertical, their band-pass filtered versions, low-pass filtered gravity and low-pass filtered bathymetry, plus position encodings (sin/cos of longitude and latitude).
- **Validation.** Against independent shipborne soundings and seamount summits, the residual standard deviations are about 99 m globally and 167 m across about 9,300 seamounts.
- **Comparison.** Against Harper & Sandwell (2024), the residual errors are reduced by more than 51% for soundings and 113% for seamounts.
- **Interpretability.** SHAP analysis in 14 oceanic regions and ablation tests with four model variants show how much each input contributes.

## Repository layout

```
bathdnn25/                            Small Python package shared by the notebooks
  io.py                               Read GMT NetCDF grids, load/save the workspace, write the output grid
  model.py                            The BathDNN25 network, training callbacks
  evaluation.py                       De-normalising, gridding, masking, residual statistics and metrics
matlab/                               Filtering of gravity/VGG/deflection and bathymetry grids
  filter_gravity_vgg.m                Driver: band-pass + downward continuation, low-pass grids
  Filter_Bath_Grav_split.m            Filters (Smith & Sandwell 1994 W1*W2, cosine tapered, low/high-pass) in latitude strips
  Downward_interpolation.m            Interpolates downward-continued gravity to the low-pass bathymetry level
notebooks/
  01_data_preparation.ipynb           Build the training workspace (features, masks, normalisation, train/test split, seamounts)
  02_train_bathdnn25.ipynb            Train the DNN (optionally dropping inputs for ablation), then fine-tune
  03_predict_and_evaluate.ipynb       Predict the global grid, write NetCDF, test-set statistics and figures
  04_hyperparameter_tuning.ipynb      Keras Tuner hyperparameter search
  05_shap_regional_sensitivity.ipynb  Regional SHAP feature importance (15 regions, 14 in the paper)
  06_plot_feature_importance.ipynb    Publication bar charts of regional importance
  legacy/                             Earlier versions of every step, kept for reference
analysis/                             Validation and evaluation notebooks (regional statistics, depth-dependent
                                      residuals, wavelength bands, feature correlation, coastal comparison, ...)
plotting/                             Regional map notebooks (PyGMT) used for the figures
scripts/gmt/                          GMT helper scripts (IMG to NetCDF conversion, resampling, coastal mask)
results/
  combined_importance.csv             Regional SHAP importance table produced by notebook 05
```

The training notebooks (02 to 06) were run on Google Colab with an A100 GPU. Data preparation, analysis and plotting were run locally with paths relative to a project data folder.

## Workflow

1. **Inputs.** Convert the SWOT gravity products and ship bathymetry to 1-arc-minute NetCDF (`scripts/gmt/convert_img_to_nc.*`, `resample_swot_inputs.bat`).
2. **Filtering.** Make the band-pass (downward-continued) and low-pass versions of the gravity, VGG and deflection grids, and the low-pass bathymetry, by running `matlab/filter_gravity_vgg.m`. This needs [m_map](https://www.eoas.ubc.ca/~rich/map.html) and GMT 6 on the MATLAB path.
3. **Workspace.** Build the workspace with `notebooks/01_data_preparation.ipynb`.
4. **Training.** Train the DNN with `notebooks/02_train_bathdnn25.ipynb`. `04_hyperparameter_tuning.ipynb` documents the hyperparameter search.
5. **Prediction.** Predict the global grid and evaluate it on the test set with `notebooks/03_predict_and_evaluate.ipynb`.
6. **Interpretation.** Compute regional SHAP importance with `notebooks/05_shap_regional_sensitivity.ipynb`, then plot it with `06_plot_feature_importance.ipynb`.
7. **Validation and figures.** Use the notebooks in `analysis/` and `plotting/`.

## Model

The network (`bathdnn25.build_bathdnn25`, trained in `02_train_bathdnn25.ipynb`) is a Keras `Sequential` model:

| Block | Units | Dropout | L2 |
|---|---|---|---|
| BatchNorm + Dense (ReLU) | 16384 | 0.30 | 5e-5 |
| BatchNorm + Dense (ReLU) | 8192 | 0.20 | 1e-4 |
| BatchNorm + Dense (ReLU) | 4096 | 0.10 | 2e-4 |
| BatchNorm + Dense (ReLU) | 2048 | 0.05 | 3e-4 |
| BatchNorm + Dense (ReLU) | 1024 | 0.025 | 5e-4 |
| BatchNorm + Dense (ReLU) | 1024 | 0.0125 | 7e-4 |
| Dense (linear) | 1 | | |

The model is trained with these settings:

- Adam optimiser with learning rate 5e-5 and gradient clipping (`clipnorm=1.0`)
- MSE loss, with MAE as a metric
- Batch size 24,576 and 10% of the data held out for validation
- Early stopping with patience 5, and `ReduceLROnPlateau` (factor 0.5, patience 3)

Inputs and depths are standardised (z-scores). Predictions are converted back to metres and masked to ocean nodes with depths between -12,000 m and 0 m.

Notebook 02 has a `DROP_FEATURES` setting. As committed it is `[7]`, which drops the low-pass filtered bathymetry: this is the ablation configuration that notebooks 03 and 05 use. Set it to `[]` to train on all inputs. After the first run the model is fine-tuned with a learning rate of 1e-5 (`FINE_TUNE = True`).

## Input data

`01_data_preparation.ipynb` writes a pickled workspace (`workspace_14_features_Biao_8km.pkl`, about 23 GB) that the training notebooks read. It contains:

| Key | Content |
|---|---|
| `X_train`, `X_test`, `Y_train`, `Y_test` | Standardised features and depths at shipborne sounding locations |
| `X_all_n` | Standardised features on every ocean grid node |
| `X_mean`, `X_std`, `Y_mean`, `Y_std` | Normalisation constants |
| `lon`, `lat`, `landmask`, `valid_idx` | Output grid, land mask and indices of valid ocean nodes |

Column order of the features (13 columns before the ablation): `lon_s`, `lon_c`, `latitude`, `gravity`, `vgg_swot`, `north_swot`, `east_swot`, `topo_low`, `grav_on_topo`, `VGG_on_topo`, `Se_on_topo`, `Sn_on_topo`, `grav_low` (the `*_on_topo` fields are band-pass filtered, `*_low` low-pass filtered).

The source datasets are:

- SWOT-derived marine gravity anomaly, vertical gravity gradient and north/east deflections of the vertical
- Shipborne single- and multibeam soundings (training targets and validation)
- Seamount summit depths (independent validation)
- GEBCO grid (comparison only)

The training notebook and the BathDNN25 grid (`bathymetry_model_Feb_2025.nc`) are archived on Zenodo: [10.5281/zenodo.16925775](https://doi.org/10.5281/zenodo.16925775) (CC BY 4.0). Large inputs, trained models (`.keras`) and output grids (`.nc`) are **not** stored in this repository.

## Setup

```bash
git clone https://github.com/farshad1833/BATHDNN25.git
cd BATHDNN25
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
```

A GPU with plenty of memory is strongly recommended: the full model was trained on an NVIDIA A100 with a high-RAM Colab runtime. PyGMT and the GMT command-line calls (data preparation, validation and the maps in `plotting/`) need GMT 6 installed, for example with `conda install -c conda-forge pygmt`.

## Usage

1. Put the input workspace and grids in a data folder.
2. The notebooks import the `bathdnn25` package from the repository root. Run them from inside the cloned repository; on Colab, clone the repository to `/content/BATHDNN25` first (`!git clone https://github.com/farshad1833/BATHDNN25.git /content/BATHDNN25`).
3. In each notebook, set `DATA_DIR` in the first code cell. In the Colab notebooks (02 to 06 and the legacy prototypes) it defaults to `/content/drive/MyDrive/BathDNN25` after mounting Google Drive, and otherwise to `./data`. In the local notebooks it defaults to the current folder. In both cases you can override it with the `BATHDNN25_DATA_DIR` environment variable.
4. Run the notebooks in order:
   - `01_data_preparation.ipynb` writes the workspace pickle. It expects the filtered grids in `biao_cleared_data/` and needs GMT for `grdlandmask` and `grdtrack`.
   - `02_train_bathdnn25.ipynb` trains the model and writes `bathymetry_model_*.keras` and the training history (`.pkl`).
   - `03_predict_and_evaluate.ipynb` writes the predicted grid (`bathymetry_model_*.nc`), prints residual statistics, R², MSE and MAE on the test set, and plots the residual histogram, predicted against observed depth and the loss curves.
   - `05_shap_regional_sensitivity.ipynb` writes `<region>_importance.csv`, `bar_<region>.png` and `combined_importance.csv`.
   - `06_plot_feature_importance.ipynb` writes the per-region figures to `plots_shap_domains_pro/`.

## Data and code archive

- **Zenodo:** the model grid and training notebook are at https://doi.org/10.5281/zenodo.16925775
- **Paper:** https://doi.org/10.1029/2025EA004545

## Citation

If you use this code or the BathDNN25 grid, please cite the paper (see also `CITATION.cff`):

```bibtex
@article{Salajegheh2025BathDNN25,
  author  = {Salajegheh, Farshad and Deng, Xiaoli and Andersen, Ole Baltazar and Coleman, Richard and Khaki, Mehdi},
  title   = {SWOT Global Bathymetry Modeling Using Deep Neural Networks Trained on Multiple Geophysical Features},
  journal = {Earth and Space Science},
  year    = {2025},
  volume  = {12},
  number  = {11},
  pages   = {e2025EA004545},
  doi     = {10.1029/2025EA004545}
}
```

## Contact

Farshad Salajegheh: open an issue on this repository.
