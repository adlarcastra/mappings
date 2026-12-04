use mappings_tests::{fixture, get, read_script};
use translator::Translator;

fn translate(data: &std::collections::HashMap<String, Option<f32>>) -> std::collections::HashMap<String, Option<f32>> {
    let script = read_script("alflex/aurora3_pro_intermediate_alflex.lua");
    let translator = Translator::from_scripts(std::iter::empty(), std::iter::empty()).unwrap();
    translator.translate_direct(&script, data).unwrap().0
}

// holding_2102 is a "stop"-style flag: >0 means off, 0 (or missing) means on.
const ON: (&str, f64) = ("holding_2102", 0.0);
const OFF: (&str, f64) = ("holding_2102", 1.0);

// OPERATING_PRESET: CUSTOM=0, OFF=1, HEATING_THERMOSTAT=2, HEATING_WEATHER=3,
// ACTIVE_COOLING=4, HEATING_UP_PROTOCOL=5

#[test]
fn off_when_power_flag_raised() {
    let out = translate(&fixture(&[OFF]));
    assert_eq!(get(&out, "enum_f32_operating_mode"), Some(1.0));
}

#[test]
fn heating_thermostat_when_heating_and_both_zones_custom() {
    let out = translate(&fixture(&[
        ON,
        ("holding_2101", 2.0), // heating
        ("holding_6124", 1.0), // heating curve control
        ("holding_6190", 9.0), // custom curve (low)
        ("holding_6191", 9.0), // custom curve (high)
    ]));
    assert_eq!(get(&out, "enum_f32_operating_mode"), Some(2.0));
}

#[test]
fn heating_weather_when_either_zone_is_a_named_curve() {
    let out = translate(&fixture(&[
        ON,
        ("holding_2101", 2.0), // heating
        ("holding_6124", 1.0), // heating curve control
        ("holding_6190", 9.0), // custom curve (low)
        ("holding_6191", 3.0), // HH3 (not custom)
    ]));
    assert_eq!(get(&out, "enum_f32_operating_mode"), Some(3.0));
}

#[test]
fn active_cooling_when_mode_is_cooling() {
    let out = translate(&fixture(&[ON, ("holding_2101", 1.0)]));
    assert_eq!(get(&out, "enum_f32_operating_mode"), Some(4.0));
}

#[test]
fn heating_up_protocol_when_target_lwt() {
    let out = translate(&fixture(&[
        ON,
        ("holding_2101", 2.0), // heating (not cooling, so it doesn't match ACTIVE_COOLING first)
        ("holding_6124", 0.0), // target LWT
    ]));
    assert_eq!(get(&out, "enum_f32_operating_mode"), Some(5.0));
}

#[test]
fn falls_back_to_custom_in_automatic_mode() {
    let out = translate(&fixture(&[
        ON,
        ("holding_2101", 3.0), // automatic: not cooling, not (heating + curve control)
        ("holding_6124", 1.0), // heating curve control (not target LWT either)
    ]));
    assert_eq!(get(&out, "enum_f32_operating_mode"), Some(0.0));
}

#[test]
fn sound_mode_standard_reversed() {
    let out = translate(&fixture(&[ON, ("holding_2104", 0.0)]));
    assert_eq!(get(&out, "enum_f32_sound_mode"), Some(0.0));
}

#[test]
fn sound_mode_silent_reversed() {
    let out = translate(&fixture(&[ON, ("holding_2104", 1.0)]));
    assert_eq!(get(&out, "enum_f32_sound_mode"), Some(1.0));
}

#[test]
fn sound_mode_extra_silent_reversed() {
    let out = translate(&fixture(&[ON, ("holding_2104", 2.0)]));
    assert_eq!(get(&out, "enum_f32_sound_mode"), Some(2.0));
}

#[test]
fn unknown_sound_mode_is_nil() {
    let out = translate(&fixture(&[ON, ("holding_2104", 9.0)]));
    assert_eq!(get(&out, "enum_f32_sound_mode"), None);
}
