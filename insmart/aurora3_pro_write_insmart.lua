-- Device:            Aurora 3 pro
-- Module provider:   Insmart
-- parameter_name + value -> insmart api calls

local OPERATING_PRESET = {
	CUSTOM                 = 0, -- read only: device matches no preset (manual change, failed rollback, ...)
	OFF                    = 1, -- power off
	HEATING_THERMOSTAT     = 2, -- power on, mode heating, zone1high custom, zone1low custom, typetempsetting heatingcurvecontrol
	HEATING_WEATHER        = 3, -- power on, mode heating, zone1high customerchoice, zone1low customerchoice, typetempsetting heatingcurvecontrol
	ACTIVE_COOLING         = 4, -- power on, mode cooling
	HEATING_UP_PROTOCOL    = 5, -- power on, typetempsetting targetlwt
	HEATING_WEATHER_CUSTOM = 6,
}

local SOUND_MODE = {
	STANDARD = 0,
	SILENT = 1,
	EXTRA_SILENT = 2,
	BOOST = 3,
}

-- enums that corrospond to rust/ts enums
local CURVE_HEATING = {
	OFF = 0,
	HH1 = 1,
	HH2 = 2,
	HH3 = 3,
	HH4 = 4,
	HH5 = 5,
	HH6 = 6,
	HH7 = 7,
	HH8 = 8,
	HL1 = 9,
	HL2 = 10,
	HL3 = 11,
	HL4 = 12,
	HL5 = 13,
	HL6 = 14,
	HL7 = 15,
	HL8 = 16
}

-- Maps the CURVE_HEATING enum (arg:enum_f32_heating_curve_preset) to an Aurora 3 (register id, raw value)
-- pair. Unlike Aurora 2 (single p_370 register for all 16 curves), Aurora 3 splits this across
-- two independent registers: HH1-HH8 live on p_618 (raw 1-8), HL1-HL8 live on p_617 (raw 1-8).
local function curve_heating_to_bdk_register(curve_heating)
	if curve_heating >= CURVE_HEATING.HH1 and curve_heating <= CURVE_HEATING.HH8 then
		return "618", curve_heating
	elseif curve_heating >= CURVE_HEATING.HL1 and curve_heating <= CURVE_HEATING.HL8 then
		return "617", curve_heating - 8
	end

	error("Aurora 3 does not support heating curve: " .. tostring(curve_heating))
end

-- Reads a user-chosen value sent as `user_values` (exposed here under an `arg:` prefix).
-- Missing keys resolve to NaN, so refuse those instead of writing NaN to the device.
local function require_arg(current_data, name)
	local value = current_data["arg:" .. name]
	if value == nil or value ~= value then
		error("Missing user value: " .. name)
	end
	return value
end

return function(current_data, parameter_name, new_value)
	local mappings = {
		enum_f32_operating_mode = function(current_data, value)
			local power_on = current_data.p_357 == 1

			local mode = current_data.p_363
			-- 1 cooling
			-- 2 heating
			-- 3 automatic
			-- 4 cooling and DHW

			local zone1_low = current_data.p_617
			-- 1-8 HL1-HL8
			-- 9  custom curve

			local zone1_high = current_data.p_618
			-- 1-8 HH1-HH8
			-- 9  custom curve

			local type_temp_setting = current_data.p_629
			-- 0 target LWT
			-- 1 heating curve control
			-- 3 room temperature

			local set_water_temp_heating = current_data.p_593

			local chosen_curve_heating = current_data["arg:enum_f32_heating_curve_preset"] -- CURVE_HEATING
			local chosen_set_temp_heating = current_data["arg:degrees_f32_set_water_temp"]

			if value == OPERATING_PRESET.OFF then
				if power_on then
					return { { "357", 0 } }
				end
				return {}
			elseif value == OPERATING_PRESET.HEATING_THERMOSTAT then
				local changes = {}

				if not power_on then
					table.insert(changes, { "357", 1 })
				end
				if mode ~= 2 then -- 2 = heating
					table.insert(changes, { "363", 2 })
				end
				if type_temp_setting ~= 1 then -- 1 = heating curve control
					table.insert(changes, { "629", 1 })
				end
				if zone1_high ~= 9 then -- 9 = custom curve
					table.insert(changes, { "618", 9 })
				end
				if zone1_low ~= 9 then -- 9 = custom curve
					table.insert(changes, { "617", 9 })
				end

				return changes
			elseif value == OPERATING_PRESET.HEATING_WEATHER then
				local changes = {}

				if not power_on then
					table.insert(changes, { "357", 1 })
				end
				if mode ~= 2 then -- 2 = heating
					table.insert(changes, { "363", 2 })
				end
				if type_temp_setting ~= 1 then -- 1 = heating curve control
					table.insert(changes, { "629", 1 })
				end

				chosen_curve_heating = require_arg(current_data, "enum_f32_heating_curve_preset")
				local curve_register, curve_value = curve_heating_to_bdk_register(chosen_curve_heating)
				local curve_current = curve_register == "618" and zone1_high or zone1_low
				if curve_current ~= curve_value then
					table.insert(changes, { curve_register, curve_value })
				end

				return changes
			elseif value == OPERATING_PRESET.ACTIVE_COOLING then
				local changes = {}

				if not power_on then
					table.insert(changes, { "357", 1 })
				end
				if mode ~= 1 then -- 1 = cooling
					table.insert(changes, { "363", 1 })
				end

				return changes
			elseif value == OPERATING_PRESET.HEATING_UP_PROTOCOL then
				local changes = {}

				if not power_on then
					table.insert(changes, { "357", 1 })
				end
				if type_temp_setting ~= 0 then -- 0 = target LWT
					table.insert(changes, { "629", 0 })
				end
				chosen_set_temp_heating = require_arg(current_data, "degrees_f32_set_water_temp")
				if set_water_temp_heating ~= chosen_set_temp_heating then
					table.insert(changes, { "593", chosen_set_temp_heating })
				end

				return changes
			else
				error("Aurora 3 does not support operating preset: " .. value)
			end
		end,
		enum_f32_sound_mode = function(current_data, value)
			local sound_mode = current_data.p_368
			-- 0 standard
			-- 1 silent level 1
			-- 2 silent level 2

			local target
			if value == SOUND_MODE.STANDARD then
				target = 0
			elseif value == SOUND_MODE.SILENT then
				target = 1
			elseif value == SOUND_MODE.EXTRA_SILENT then
				target = 2
			else
				error("Aurora 3 does not support sound mode: " .. value)
			end

			if sound_mode ~= target then
				return { { "368", target } }
			end

			return {}
		end,
		degrees_f32_heating_start_ambient_temp = function(current_data, value)
			local heating_start_ambient_temp = current_data.p_677 -- degrees
			if heating_start_ambient_temp ~= value then
				return { { "677", value } }
			end

			return {}
		end,
	}

	local mapping = mappings[parameter_name]

	if not mapping then
		error("No write mapping found for parameter: " .. parameter_name)
	end

	return mapping(current_data, new_value)
end
