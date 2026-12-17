"""Smoke-test the installed wheel.

Importing a generated type unpickles its PyDSDL model. A Linux build pickles
pathlib.PosixPath, which Windows refuses to construct, so this has to pass on
the wheel a consumer installs rather than on a source checkout.
"""

import pathlib
import sys

import nunavut_support
import reg
import starcopter
import uavcan
import uavcan.node
import zubax
from nunavut_support import deserialize, get_model, serialize
from uavcan.node import Heartbeat_1_0
from zubax.primitive.integer14 import Vector4_1_0


def main() -> None:
    for module in (nunavut_support, reg, starcopter, uavcan, zubax, uavcan.node):
        location = pathlib.Path(module.__file__).resolve()
        if "site-packages" not in location.parts and "dist-packages" not in location.parts:
            raise SystemExit(f"{module.__name__} loaded from {location}, expected the installed wheel")

    assert Heartbeat_1_0._EXTENT_BYTES_ == 12

    model = get_model(Vector4_1_0)
    assert type(model.source_file_path) is pathlib.PurePosixPath, type(model.source_file_path)
    assert model.source_file_path.name == "Vector4.1.0.dsdl"
    assert type(model.source_file_path_to_root) is pathlib.PurePosixPath, type(model.source_file_path_to_root)

    original = Vector4_1_0([1, -2, 8191, -8192])
    payload = b"".join(bytes(fragment) for fragment in serialize(original))
    assert payload.hex() == "0180ffffff0180", payload.hex()

    restored = deserialize(Vector4_1_0, [memoryview(bytearray(payload))])
    assert restored is not None
    assert restored.value.tolist() == [1, -2, 8191, -8192]
    round_trip = b"".join(bytes(fragment) for fragment in serialize(restored))
    assert round_trip == payload

    print(f"ok {sys.platform} {sys.version.split()[0]} {payload.hex()}")


if __name__ == "__main__":
    main()
