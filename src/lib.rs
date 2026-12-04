//! Shared test fixtures for exercising the Lua mapping scripts through the
//! real `translator-lua` engine (mlua + the project's `Value`/NaN sentinel
//! semantics), rather than a hand-rolled stub that could miss engine quirks.

use std::collections::HashMap;
use std::fs;
use std::path::Path;

/// Reads a mapping script relative to the repo root (e.g.
/// `"insmart/aurora2_pro_write_insmart.lua"`).
pub fn read_script(relative_path: &str) -> String {
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join(relative_path);
    fs::read_to_string(&path).unwrap_or_else(|e| panic!("failed to read {path:?}: {e}"))
}

/// Builds a `current_data`/`p` fixture from `(key, value)` pairs. Keys not
/// listed are simply absent -- translator-lua's missing-key metatable
/// resolves them to NaN ("missing"), so arithmetic/comparisons on unrelated
/// fields stay safe without needing to populate every parameter.
pub fn fixture(pairs: &[(&str, f64)]) -> HashMap<String, Option<f32>> {
    pairs
        .iter()
        .map(|(k, v)| (k.to_string(), Some(*v as f32)))
        .collect()
}

/// Looks up a translated output field as `f64`, flattening the `Option<Option<_>>`
/// that comes from a missing key vs. a present-but-nil value.
pub fn get(out: &HashMap<String, Option<f32>>, key: &str) -> Option<f64> {
    out.get(key).copied().flatten().map(|v| v as f64)
}
