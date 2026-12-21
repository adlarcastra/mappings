use mappings_tests::{fixture, read_script};
use translator::Translator;

fn write(
    data: &std::collections::HashMap<String, Option<f32>>,
    parameter_name: &str,
    new_value: f64,
) -> Vec<(String, f64)> {
    let script = read_script("insmart/aurora2_pro_write_insmart.lua");
    let translator = Translator::from_scripts(std::iter::empty(), std::iter::empty()).unwrap();
    translator
        .translate_write_direct(&script, data, parameter_name, new_value)
        .unwrap()
        .0
}

// OPERATING_PRESET: CUSTOM=0, OFF=1, HEATING_THERMOSTAT=2, HEATING_WEATHER=3,
// ACTIVE_COOLING=4, HEATING_UP_PROTOCOL=5

#[test]
fn off_powers_down_when_on() {
    let changes = write(&fixture(&[("p_357", 1.0)]), "enum_f32_operating_mode", 1.0);
    assert_eq!(changes, vec![("357".to_string(), 0.0)]);
}

#[test]
fn off_is_a_no_op_when_already_off() {
    let changes = write(&fixture(&[("p_357", 0.0)]), "enum_f32_operating_mode", 1.0);
    assert!(changes.is_empty());
}

#[test]
fn heating_thermostat_switches_on_custom_curve_and_lh8() {
    // already on, custom curve off, already heating, curve not LH8
    let data = fixture(&[
        ("p_357", 1.0),
        ("p_418", 1.0), // custom heating curve off
        ("p_363", 1.0), // heating
        ("p_370", 5.0),
    ]);
    let changes = write(&data, "enum_f32_operating_mode", 2.0);
    assert_eq!(
        changes,
        vec![("418".to_string(), 0.0), ("370".to_string(), 18.0)]
    );
}

#[test]
fn heating_weather_picks_hh_curve_register_value() {
    let data = fixture(&[
        ("p_357", 1.0),
        ("p_418", 1.0),
        ("p_363", 1.0),
        ("p_370", 5.0),
        ("arg:enum_f32_heating_curve_preset", 3.0), // CURVE_HEATING.HH3
    ]);
    let changes = write(&data, "enum_f32_operating_mode", 3.0);
    assert_eq!(changes, vec![("370".to_string(), 3.0)]);
}

#[test]
fn heating_weather_picks_hl_curve_register_value() {
    let data = fixture(&[
        ("p_357", 1.0),
        ("p_418", 1.0),
        ("p_363", 1.0),
        ("p_370", 5.0),
        ("arg:enum_f32_heating_curve_preset", 10.0), // CURVE_HEATING.HL2
    ]);
    let changes = write(&data, "enum_f32_operating_mode", 3.0);
    assert_eq!(changes, vec![("370".to_string(), 12.0)]);
}

#[test]
fn active_cooling_is_a_no_op_when_already_matching() {
    let data = fixture(&[
        ("p_357", 1.0),
        ("p_418", 1.0),
        ("p_363", 0.0),
        ("p_369", 18.0),
        ("p_371", 1.0),
    ]);
    let changes = write(&data, "enum_f32_operating_mode", 4.0);
    assert!(changes.is_empty());
}

#[test]
fn active_cooling_from_opposite_baseline_sets_everything() {
    let data = fixture(&[
        ("p_357", 0.0),
        ("p_418", 0.0),
        ("p_363", 1.0),
        ("p_369", 0.0),
        ("p_371", 0.0),
    ]);
    let changes = write(&data, "enum_f32_operating_mode", 4.0);
    assert_eq!(
        changes,
        vec![
            ("357".to_string(), 1.0),
            ("418".to_string(), 1.0),
            ("363".to_string(), 0.0),
            ("369".to_string(), 18.0),
            ("371".to_string(), 1.0),
        ]
    );
}

#[test]
fn heating_up_protocol_turns_curve_off_and_applies_manual_temp() {
    let data = fixture(&[
        ("p_357", 1.0),
        ("p_418", 0.0), // custom curve on -> must be turned off
        ("p_370", 18.0),
        ("p_593", 20.0),
        ("p_368", 1.0), // not standard
        ("arg:degrees_f32_set_water_temp", 25.0),
    ]);
    let changes = write(&data, "enum_f32_operating_mode", 5.0);
    assert_eq!(
        changes,
        vec![
            ("418".to_string(), 1.0),
            ("370".to_string(), 0.0),
            ("593".to_string(), 25.0),
            ("368".to_string(), 0.0),
        ]
    );
}

#[test]
fn sound_mode_standard_writes_raw_zero() {
    let changes = write(&fixture(&[("p_368", 1.0)]), "enum_f32_sound_mode", 0.0);
    assert_eq!(changes, vec![("368".to_string(), 0.0)]);
}

#[test]
fn sound_mode_silent_writes_raw_two() {
    let changes = write(&fixture(&[("p_368", 0.0)]), "enum_f32_sound_mode", 1.0);
    assert_eq!(changes, vec![("368".to_string(), 2.0)]);
}

#[test]
fn sound_mode_boost_writes_raw_one() {
    let changes = write(&fixture(&[("p_368", 0.0)]), "enum_f32_sound_mode", 3.0);
    assert_eq!(changes, vec![("368".to_string(), 1.0)]);
}

#[test]
fn sound_mode_already_matching_is_a_no_op() {
    let changes = write(&fixture(&[("p_368", 2.0)]), "enum_f32_sound_mode", 1.0);
    assert!(changes.is_empty());
}

#[test]
fn heating_start_ambient_temp_writes_new_value() {
    let changes = write(
        &fixture(&[("p_341", 5.0)]),
        "degrees_f32_heating_start_ambient_temp",
        10.0,
    );
    assert_eq!(changes, vec![("341".to_string(), 10.0)]);
}

#[test]
fn heating_start_ambient_temp_is_a_no_op_when_already_matching() {
    let changes = write(
        &fixture(&[("p_341", 10.0)]),
        "degrees_f32_heating_start_ambient_temp",
        10.0,
    );
    assert!(changes.is_empty());
}

#[test]
fn sound_mode_extra_silent_is_unsupported() {
    let result: Result<_, _> = {
        let script = read_script("insmart/aurora2_pro_write_insmart.lua");
        let translator = Translator::from_scripts(std::iter::empty(), std::iter::empty()).unwrap();
        translator.translate_write_direct::<f64, f64>(
            &script,
            &fixture(&[("p_368", 0.0)]),
            "enum_f32_sound_mode",
            2.0,
        )
    };
    assert!(result.is_err());
}

fn write_err(
    data: &std::collections::HashMap<String, Option<f32>>,
    parameter_name: &str,
    new_value: f64,
) -> String {
    let script = read_script("insmart/aurora2_pro_write_insmart.lua");
    let translator = Translator::from_scripts(std::iter::empty(), std::iter::empty()).unwrap();
    match translator.translate_write_direct::<f64, f64>(&script, data, parameter_name, new_value) {
        Ok(result) => panic!("expected an error, got {:?}", result.0),
        Err(error) => error.to_string(),
    }
}

#[test]
fn heating_weather_without_curve_user_value_is_refused() {
    let data = fixture(&[("p_357", 1.0), ("p_363", 2.0)]);
    let error = write_err(&data, "enum_f32_operating_mode", 3.0);
    assert!(error.contains("Missing user value: enum_f32_heating_curve_preset"), "{error}");
}

#[test]
fn heating_up_protocol_without_set_temp_user_value_is_refused() {
    let data = fixture(&[("p_357", 1.0), ("p_593", 20.0)]);
    let error = write_err(&data, "enum_f32_operating_mode", 5.0);
    assert!(error.contains("Missing user value: degrees_f32_set_water_temp"), "{error}");
}
