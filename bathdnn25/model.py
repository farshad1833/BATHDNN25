"""BathDNN25 network definition and training helpers."""

import tensorflow as tf
from tensorflow.keras import layers, models, regularizers

# (units, dropout, L2) for each hidden block, as used in the paper model.
BATHDNN25_LAYERS = [
    (16384, 0.30, 0.00005),
    (8192, 0.20, 0.0001),
    (4096, 0.10, 0.0002),
    (2048, 0.05, 0.0003),
    (1024, 0.025, 0.0005),
    (1024, 0.0125, 0.0007),
]


def build_bathdnn25(n_features, learning_rate=5e-5, hidden_layers=BATHDNN25_LAYERS):
    """Build and compile the fully connected BathDNN25 regression network.

    Each hidden block is BatchNormalization -> Dense(ReLU, L2) -> Dropout,
    followed by a single linear output. Adam with ``clipnorm=1.0``, MSE loss.
    """
    model = models.Sequential()
    model.add(layers.Input(shape=(n_features,), name="Input_Layer"))
    for i, (units, dropout, l2) in enumerate(hidden_layers, start=1):
        model.add(layers.BatchNormalization(name=f"BatchNorm_{i}"))
        model.add(
            layers.Dense(
                units,
                activation="relu",
                kernel_regularizer=regularizers.L2(l2),
                name=f"Layer_{i}",
            )
        )
        model.add(layers.Dropout(dropout, name=f"Dropout_{i}"))
    model.add(layers.Dense(1, activation="linear", name="Output_Layer"))

    optimizer = tf.keras.optimizers.Adam(learning_rate=learning_rate, clipnorm=1.0)
    model.compile(optimizer=optimizer, loss="mse", metrics=["mae"])
    return model


def default_callbacks(min_lr=1e-11, early_stop_patience=5, lr_patience=3):
    """Early stopping (best weights restored) and ReduceLROnPlateau on ``val_loss``."""
    return [
        tf.keras.callbacks.EarlyStopping(
            monitor="val_loss", patience=early_stop_patience, restore_best_weights=True
        ),
        tf.keras.callbacks.ReduceLROnPlateau(
            monitor="val_loss",
            factor=0.5,
            patience=lr_patience,
            min_lr=min_lr,
            verbose=1,
        ),
    ]


def set_learning_rate(model, learning_rate):
    """Change the optimiser learning rate of a compiled (e.g. re-loaded) model."""
    if isinstance(model.optimizer.learning_rate, tf.Variable):
        model.optimizer.learning_rate.assign(learning_rate)
    else:
        model.optimizer.learning_rate = learning_rate
    print(f"Updated learning rate: {float(model.optimizer.learning_rate.numpy()):.3g}")
