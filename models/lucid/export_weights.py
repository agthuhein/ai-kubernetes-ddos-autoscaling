"""Export the trained LUCID Keras model (.h5) to a small .npz file for the numpy detector.

usage: python export_weights.py <model.h5> <out.npz>
"""
import sys
import numpy as np
from tensorflow.keras.models import load_model

model = load_model(sys.argv[1])
conv = model.get_layer('conv0').get_weights()   # kernel (h, 11, 1, k), bias (k,)
fc = model.get_layer('fc1').get_weights()       # kernel (k, 1), bias (1,)
np.savez(sys.argv[2], conv_w=conv[0], conv_b=conv[1], fc_w=fc[0], fc_b=fc[1])
print(f"exported {sys.argv[1]} -> {sys.argv[2]}: kernels {conv[0].shape}, "
      f"{model.count_params()} parameters")
