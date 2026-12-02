#!/bin/bash
set -euo pipefail

# Compile the DSDL files
nnvg -v --outdir src/ --target-language py                                                dsdl/uavcan
nnvg -v --outdir src/ --target-language py --lookup-dir dsdl/uavcan                       dsdl/reg
nnvg -v --outdir src/ --target-language py --lookup-dir dsdl/uavcan --lookup-dir dsdl/reg dsdl/starcopter
nnvg -v --outdir src/ --target-language py --lookup-dir dsdl/uavcan --lookup-dir dsdl/reg dsdl/zubax

# Nunavut stamps the generation time into every module. Leave it in and every
# rebuild dirties src, which makes CI commit and start another build.
find src -name '*.py' -exec sed -i '/^# Generated at:/d' {} +

# The pickled model names pathlib.PosixPath or WindowsPath. Redirect those to
# the pure classes so one build loads on every platform.
patched=0
while IFS= read -r -d '' file; do
  # nnvg leaves removed types in place, and those copies are already patched.
  if ! grep -q -F 'return pickle.loads(gzip.decompress(base64.b85decode(encoded_string)))' "$file"; then
    continue
  fi
  chmod u+w "$file"
  patch --forward --batch --no-backup-if-mismatch "$file" scripts/restore-constant.diff
  patched=$((patched + 1))
done < <(grep -lZ -F 'def _restore_constant_' -r src --include='*.py')
if ((patched == 0)); then
  echo "nnvg produced no unpatched _restore_constant_ helpers" >&2
  exit 1
fi

# Move nunavut_support.py to nunavut_support/__init__.py
mkdir -p src/nunavut_support
mv -f src/nunavut_support.py src/nunavut_support/__init__.py
