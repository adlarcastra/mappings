use mappings_tests::{fixture, get, read_script};
use translator::Translator;

const SCRIPTS: [&str; 3] = [
    "insmart/aurora2_core_intermediate_insmart.lua",
    "insmart/aurora2_pro_intermediate_insmart.lua",
    "insmart/aurora3_pro_intermediate_insmart.lua",
];

fn translate(script: &str, data: &std::collections::HashMap<String, Option<f32>>) -> std::collections::HashMap<String, Option<f32>> {
    let script = read_script(script);
    let translator = Translator::from_scripts(std::iter::empty(), std::iter::empty()).unwrap();
    translator.translate_direct(&script, data).unwrap().0
}

#[test]
fn has_thermostat_when_room_temperature_is_reported() {
    for script in SCRIPTS {
        let out = translate(script, &fixture(&[("p_357", 1.0), ("p_9", 20.5)]));
        assert_eq!(get(&out, "onoff_f32_has_thermostat"), Some(1.0), "{script}");
    }
}

#[test]
fn no_thermostat_without_room_temperature() {
    for script in SCRIPTS {
        let out = translate(script, &fixture(&[("p_357", 1.0)]));
        assert_eq!(get(&out, "onoff_f32_has_thermostat"), Some(0.0), "{script}");
    }
}

#[test]
fn historic_passes_has_thermostat_through() {
    let out = translate("historic.lua", &fixture(&[("onoff_f32_has_thermostat", 1.0)]));
    assert_eq!(get(&out, "onoff_f32_has_thermostat"), Some(1.0));
}
