#!/bin/bash
set -euo pipefail

# Nunavut 3 merges a namespace file with the copy already in the output
# directory, and refuses one that has no manifest of its types. Nunavut 2
# wrote no manifest. Drop those files so this run can write them. A file that
# already has a manifest is kept and extended. Type modules nnvg does not
# regenerate stay where they are.
while IFS= read -r -d '' file; do
  if ! grep -q -F 'nunavut-namespace-manifest-begin' "$file"; then
    rm -f "$file"
  fi
done < <(find src -name '__init__.py' -print0)

# Compile the DSDL files
nnvg -v --outdir src/ --target-language py                                                dsdl/uavcan
nnvg -v --outdir src/ --target-language py --lookup-dir dsdl/uavcan                       dsdl/reg
nnvg -v --outdir src/ --target-language py --lookup-dir dsdl/uavcan --lookup-dir dsdl/reg dsdl/starcopter
nnvg -v --outdir src/ --target-language py --lookup-dir dsdl/uavcan --lookup-dir dsdl/reg dsdl/zubax

# Nunavut stamps the generation time into each namespace file. Leave it in and
# every rebuild dirties src, which makes CI commit and start another build.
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

# Pickled models embed the absolute DSDL path. CI checks out at one fixed
# path, so repeated runs already match. Leave the blobs alone.
# Move nunavut_support.py to nunavut_support/__init__.py
mkdir -p src/nunavut_support
mv -f src/nunavut_support.py src/nunavut_support/__init__.py

# nnvg writes an index namespace file at the output root. src/ holds several
# packages, so that file is not one of them.
rm -f src/__init__.py
