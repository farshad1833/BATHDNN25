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
notebooks/
  02_train_bathdnn25.ipynb            Train the DNN, predict the global grid, write NetCDF, test-set metrics
  05_shap_regional_sensitivity.ipynb  Regional SHAP feature importance (15 regions, 14 in the paper)
  06_plot_feature_importance.ipynb    Publication bar charts of regional importance
  legacy/
    00_prototype_5_features.ipynb     First 5-feature prototype (Dec 2024, Colab), for reference only
    00_prototype_5_features_local.ipynb  Same prototype, local-machine version with GMT gridding and comparison maps
    02_train_12_features_variant.ipynb  Earlier 12-feature training run, for reference only
results/
  combined_importance.csv             Regional SHAP importance table produced by notebook 05
```

The notebooks were developed on Google Colab with an A100 GPU. Notebook numbering follows the original workflow. The pre-processing step that builds the training workspace (step 1) is not yet in this repository; see *Input data* below.

## Model

The network trained in `02_train_bathdnn25.ipynb` is a Keras `Sequential` model:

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

As committed, notebook 02 drops input column 7 (low-pass filtered bathymetry). This is the ablation configuration that notebook 05 analyses. Comment out the three `np.delete` lines to train on all inputs.

## Input data

The training notebooks read a pickled workspace (`workspace_14_features_Biao_8km.pkl`, about 23 GB) that contains:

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

The BathDNN25 grid and the associated data are available on Figshare. See the Data Availability Statement of the paper for the exact links. Large inputs, trained models (`.keras`) and output grids (`.nc`) are **not** stored in this repository.

## Setup

```bash
git clone https://github.com/farshad1833/BATHDNN25.git
cd BATHDNN25
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
```

A GPU with plenty of memory is strongly recommended: the full model was trained on an NVIDIA A100 with a high-RAM Colab runtime. PyGMT (only needed for the maps in the legacy prototype) also needs GMT 6 installed, for example with `conda install -c conda-forge pygmt`.

## Usage

1. Put the input workspace and grids in a data folder.
2. In each notebook, set `DATA_DIR` in the first code cell. On Colab it defaults to `/content/drive/MyDrive/BathDNN25` after mounting Google Drive. Locally it defaults to `./data` or to the `BATHDNN25_DATA_DIR` environment variable.
3. Run the notebooks in order:
   - `02_train_bathdnn25.ipynb` trains the model. It writes `bathymetry_model_*.keras`, the training history (`.pkl`) and the predicted grid (`*.nc`), and prints residual statistics and R² on the test set.
   - `05_shap_regional_sensitivity.ipynb` writes `<region>_importance.csv`, `bar_<region>.png` and `combined_importance.csv`.
   - `06_plot_feature_importance.ipynb` writes the per-region figures to `plots_shap_domains_pro/`.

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
