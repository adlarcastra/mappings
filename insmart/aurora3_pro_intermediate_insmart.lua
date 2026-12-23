-- Device:            Aurora 3 pro
-- Module provider:   Insmart
-- raw insmart data -> intermediate representation

local OPERATING_PRESET = {
	CUSTOM              = 0,       -- read only: device matches no preset (manual change, failed rollback, ...)
	OFF                 = 1,       -- power off
	HEATING_THERMOSTAT  = 2,       -- power on, mode heating, zone1high custom, zone1low custom, typetempsetting heatingcurvecontrol
	HEATING_WEATHER     = 3,       -- power on, mode heating, zone1high customerchoice, zone1low customerchoice, typetempsetting heatingcurvecontrol
	ACTIVE_COOLING      = 4,       -- power on, mode cooling
	HEATING_UP_PROTOCOL = 5,       -- power on, typetempsetting targetlwt
	HEATING_WEATHER_CUSTOM = 6,
}

return function(p)
	local hz_f32_compressor_frequency = p.p_325:unwrap_or(0.0)
	local degrees_f32_supply_temp = p.p_290:unwrap_or(0.0)
	local degrees_f32_return_temp = p.p_328:unwrap_or(0.0)

	local heatpump_actively_heating = hz_f32_compressor_frequency > 0 and
			(degrees_f32_supply_temp - degrees_f32_return_temp) > 0.5

	local sound_mode = p.p_368
	-- 0 standard
	-- 1 silent level 1
	-- 2 silent level 2

	------------------------------------------------------------
	-- Heating / cooling mode selection
	------------------------------------------------------------
	local degrees_f32_set_water_temp = nil

	local mode = p.p_363 - 1
	-- 0 cooling
	-- 1 heating
	-- 2 automatic
	-- 3 cooling and DHW

-- cooling 367
-- heating 593
	if mode == 0 then
		-- These get changed automatically depending on heating curve
		degrees_f32_set_water_temp = p.p_635 -- cooling		
	elseif mode == 1 then
		-- These get changed automatically depending on heating curve
		degrees_f32_set_water_temp = p.p_3 -- heating
	end

	------------------------------------------------------------
	-- Raw sensors
	------------------------------------------------------------
	local flow_lmin    = p.p_373:unwrap_or(0.0)
	local supply_temp  = p.p_290:unwrap_or(0.0)
	local return_temp  = p.p_328:unwrap_or(0.0)

	local voltage      = p.p_327:unwrap_or(0.0)
	local current      = p.p_326:unwrap_or(0.0)

	-- sample period (5 minutes)
	local sample_hours = 5.0 / 60.0

	------------------------------------------------------------
	-- Instant power (kW)
	------------------------------------------------------------
	local thermal_kw   =
			(flow_lmin / 60) * 4.186 * (supply_temp - return_temp)

	local electric_kw  =
			(voltage * current) / 1000

	------------------------------------------------------------
	-- Energy per sample (kWh)
	------------------------------------------------------------
	local thermal_kwh  = thermal_kw * sample_hours
	local electric_kwh = electric_kw * sample_hours

	------------------------------------------------------------
	-- Instant COP (safe)
	------------------------------------------------------------
	local cop          = 0.0
	if electric_kw > 0 and heatpump_actively_heating then
		cop = math.max(0.0, thermal_kw / electric_kw)
	end

	------------------------------------------------------------
	-- 24h energy (ASSUMES p already stores rolling kWh totals)
	-- IMPORTANT: these MUST be kWh, not kW
	------------------------------------------------------------
	local thermal_24h =
			p.prev_kwh_f32_thermal_energy_24h:unwrap_or(0.0)
			- (p.day_ago_kwh_f32_thermal_energy:unwrap_or(0.0))
			+ thermal_kwh

	local electric_24h =
			p.prev_kwh_f32_electric_energy_24h:unwrap_or(0.0)
			- p.day_ago_kwh_f32_electric_energy:unwrap_or(0.0)
			+ electric_kwh

	local cop_24h = 0.0
	if electric_24h > 0 and heatpump_actively_heating then
		cop_24h = thermal_24h / electric_24h
	end

	------------------------------------------------------------
	-- Totals (energy-based accumulation)
	------------------------------------------------------------
	local thermal_total =
			p.prev_kwh_f32_thermal_energy_total:unwrap_or(0.0) + thermal_kwh

	local electric_total =
			p.prev_kwh_f32_electric_energy_total:unwrap_or(0.0) + electric_kwh

	------------------------------------------------------------
	-- Return structured output
	------------------------------------------------------------
	return {

		--------------------------------------------------------
		-- Control
		--------------------------------------------------------
		degrees_f32_set_water_temp             = degrees_f32_set_water_temp,
		enum_f32_heating_mode                  = mode,
		enum_f32_sound_mode										 = sound_mode,

		--------------------------------------------------------
		-- Temperatures
		--------------------------------------------------------
		degrees_f32_desired_temp               = p.p_8,
		degrees_f32_outside_temp               = p.p_22,
		degrees_f32_return_temp                = degrees_f32_return_temp,
		degrees_f32_room_temp                  = p.p_9,
		-- 1 when an OpenTherm thermostat reports a room temperature (p_9).
		-- On/off thermostats send no OpenTherm data, so they count as no thermostat.
		-- unwrap_or works on both translator versions (Value wrapper and NaN sentinel).
		onoff_f32_has_thermostat               = (p.p_9:unwrap_or(-9999) ~= -9999) and 1 or 0,
		degrees_f32_supply_temp                = degrees_f32_supply_temp,

		--------------------------------------------------------
		-- Heating curve
		--------------------------------------------------------
		degrees_f32_heating_curve_high         = p.p_617,
		degrees_f32_heating_curve_low          = p.p_618,
		degrees_f32_heating_start_ambient_temp = p.p_677,
		degrees_f32_set_temp_heating_curve     = p.p_633,
		enum_f32_heating_curve_preset          = p.p_370,
		onoff_f32_custom_heating_curve         = p.p_629, -- incorrect

		--------------------------------------------------------
		-- Power (instant)
		--------------------------------------------------------
		kw_f32_thermal_power                   = thermal_kw,
		kw_f32_electric_power                  = electric_kw,
		percent_f32_cop                        = cop,

		--------------------------------------------------------
		-- Energy (sample-based)
		--------------------------------------------------------
		kwh_f32_thermal_energy                 = thermal_kwh,
		kwh_f32_electric_energy                = electric_kwh,

		--------------------------------------------------------
		-- 24h energy + COP
		--------------------------------------------------------
		kwh_f32_thermal_energy_24h             = thermal_24h,
		kwh_f32_electric_energy_24h            = electric_24h,
		percent_f32_cop_24h                    = cop_24h,

		--------------------------------------------------------
		-- Totals
		--------------------------------------------------------
		kwh_f32_thermal_energy_total           = thermal_total,
		kwh_f32_electric_energy_total          = electric_total,

		--------------------------------------------------------
		-- Frequencies / flow
		--------------------------------------------------------
		hz_f32_compressor_frequency            = hz_f32_compressor_frequency,
		hz_f32_fan_frequency                   = p.p_315,
		lmin_f32_water_flow                    = flow_lmin,

		--------------------------------------------------------
		-- Status
		--------------------------------------------------------
		onoff_f32_power_on                     = p.p_357,

		--------------------------------------------------------
		-- JAN controller
		--------------------------------------------------------
		degrees_f32_jan_control_max_temp       = p.p_439,
		degrees_f32_jan_control_min_temp       = p.p_440,
		sec_f32_jan_control_interval           = p.p_441,
		x_f32_jan_control_Kp                   = p.p_821,
		x_f32_jan_control_Ki                   = p.p_820,
		x_f32_jan_control_Kd                   = p.p_822,
		x_f32_jan_control_output_to_device     = p.p_442,
		x_f32_jan_control_output_to_sdk        = p.p_437,
	}
end
