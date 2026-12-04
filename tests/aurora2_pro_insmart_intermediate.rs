use mappings_tests::{fixture, get, read_script};
use translator::Translator;

fn translate(data: &std::collections::HashMap<String, Option<f32>>) -> std::collections::HashMap<String, Option<f32>> {
    let script = read_script("insmart/aurora2_pro_intermediate_insmart.lua");
    let translator = Translator::from_scripts(std::iter::empty(), std::iter::empty()).unwrap();
    translator.translate_direct(&script, data).unwrap().0
}

// OPERATING_PRESET: CUSTOM=0, OFF=1, HEATING_THERMOSTAT=2, HEATING_WEATHER=3,
// ACTIVE_COOLING=4, HEATING_UP_PROTOCOL=5

#[test]
fn off_when_powered_off() {
    let out = translate(&fixture(&[("p_357", 0.0)]));
    assert_eq!(get(&out, "enum_f32_operating_mode"), Some(1.0));
}

#[test]
fn heating_thermostat_when_custom_curve_on_heating_lh8() {
    let out = translate(&fixture(&[
        ("p_357", 1.0), // power on
        ("p_418", 0.0), // custom heating curve on (L27 zero means on)
        ("p_363", 1.0), // heating
        ("p_370", 18.0), // LH8
    ]));
    assert_eq!(get(&out, "enum_f32_operating_mode"), Some(2.0));
}

#[test]
fn heating_weather_when_custom_curve_off_heating_any_curve() {
    let out = translate(&fixture(&[
        ("p_357", 1.0),
        ("p_418", 1.0), // custom heating curve off
        ("p_363", 1.0), // heating
        ("p_370", 5.0), // any chosen curve
    ]));
    assert_eq!(get(&out, "enum_f32_operating_mode"), Some(3.0));
}

#[test]
fn active_cooling_when_cooling_cl9_outlet() {
    let out = translate(&fixture(&[
        ("p_357", 1.0),
        ("p_418", 1.0),
        ("p_363", 0.0),  // cooling
        ("p_369", 18.0), // CL9
        ("p_371", 1.0),  // outlet
    ]));
    assert_eq!(get(&out, "enum_f32_operating_mode"), Some(4.0));
}

#[test]
fn heating_up_protocol_when_curve_off_and_sound_standard() {
    let out = translate(&fixture(&[
        ("p_357", 1.0),
        ("p_418", 1.0),
        ("p_370", 0.0), // curve off
        ("p_368", 0.0), // sound standard
    ]));
    assert_eq!(get(&out, "enum_f32_operating_mode"), Some(5.0));
}

#[test]
fn falls_back_to_custom_when_no_preset_conditions_hold() {
    // custom heating curve on, heating, but NOT the LH8 curve the thermostat
    // preset requires -> none of the preset branches match.
    let out = translate(&fixture(&[
        ("p_357", 1.0),
        ("p_418", 0.0),
        ("p_363", 1.0),
        ("p_370", 5.0),
    ]));
    assert_eq!(get(&out, "enum_f32_operating_mode"), Some(0.0));
}

#[test]
fn sound_mode_standard_reversed() {
    let out = translate(&fixture(&[("p_357", 1.0), ("p_368", 0.0)]));
    assert_eq!(get(&out, "enum_f32_sound_mode"), Some(0.0)); // SOUND_MODE.STANDARD
}

#[test]
fn sound_mode_boost_reversed() {
    let out = translate(&fixture(&[("p_357", 1.0), ("p_368", 1.0)]));
    assert_eq!(get(&out, "enum_f32_sound_mode"), Some(3.0)); // SOUND_MODE.BOOST
}

#[test]
fn sound_mode_silent_reversed() {
    let out = translate(&fixture(&[("p_357", 1.0), ("p_368", 2.0)]));
    assert_eq!(get(&out, "enum_f32_sound_mode"), Some(1.0)); // SOUND_MODE.SILENT
}

#[test]
fn unknown_sound_mode_is_nil() {
    let out = translate(&fixture(&[("p_357", 1.0), ("p_368", 9.0)]));
    assert_eq!(get(&out, "enum_f32_sound_mode"), None);
}
