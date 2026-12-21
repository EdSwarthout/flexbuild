#!/usr/bin/env python3
# Copyright 2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause
#
# List the Edge TPUs pycoral can see, one per line, with the device string
# that selects each one (edgetpu-demo --device, or model.tflite@device).
from pycoral.utils.edgetpu import list_edge_tpus

tpus = list_edge_tpus()
if not tpus:
    print('No Edge TPU found')
    raise SystemExit(1)
count = {}
for i, tpu in enumerate(tpus):
    n = count.get(tpu['type'], 0)
    count[tpu['type']] = n + 1
    print(f":{i}  {tpu['type']}:{n}  {tpu['path']}")
