-- Device:            Aurora 2 pro
-- Module provider:   Insmart
-- parameter_name + value -> insmart api calls

-- enums that corrospond to rust/ts enums
local OPERATING_PRESET = {
	CUSTOM              = 0, -- read only: device matches no preset (manual change, failed rollback, ...)
	OFF                 = 1, -- power off
	HEATING_THERMOSTAT  = 2, -- power on, l27 0, mode heating, heating curve lh8,
	HEATING_WEATHER     = 3, -- power on, l27 1, mode heating, chosen heating curve
	ACTIVE_COOLING      = 4, -- power on, l27 1, mode cooling, heating curve cl9, p116 outlet
	HEATING_UP_PROTOCOL = 5, -- power on, l27 1, heating curve off, set temp customer, sound mode standard
	HEATING_WEATHER_CUSTOM = 6, --

}

local SOUND_MODE = {
	STANDARD = 0,
	SILENT = 1,
	EXTRA_SILENT = 2,
	BOOST = 3,
}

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

-- Maps the CURVE_HEATING enum (arg:enum_f32_heating_curve_preset) to the device's p_370 value.
-- p_370: 0 Uit, 1-8 HH1-HH8, 9-10 UNKNOWN, 11-18 LH1-LH8
local function curve_heating_to_bdk_value(curve_heating)
	if curve_heating == CURVE_HEATING.OFF then
		return 0
	elseif curve_heating >= CURVE_HEATING.HH1 and curve_heating <= CURVE_HEATING.HH8 then
		return curve_heating
	elseif curve_heating >= CURVE_HEATING.HL1 and curve_heating <= CURVE_HEATING.HL8 then
		return curve_heating + 2
	end

	error("Aurora 2 does not support heating curve: " .. tostring(curve_heating))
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

			local custom_heating_curve_on = current_data.p_418 == 0 -- L27 zero means on

			local mode = current_data.p_363
			-- 0 cooling
			-- 1 heating
			-- 2 warm water
			-- 3 UNKNOWN
			-- 4 UNKNOWN
			-- 5 heating and warm water

			local curve_heating = current_data.p_370
			-- 0  Uit
			-- 1  HH1
			-- 2  HH2
			-- 3  HH3
			-- 4  HH4
			-- 5  HH5
			-- 6  HH6
			-- 7  HH7
			-- 8  HH8
			-- 9  UNKNOWN
			-- 10 UNKNOWN
			-- 11 LH1
			-- 12 LH2
			-- 13 LH3
			-- 14 LH4
			-- 15 LH5
			-- 16 LH6
			-- 17 LH7
			-- 18 LH8

			local curve_cooling = current_data.p_369
			-- 0  Off
			-- 1  CH1
			-- 2  CH2
			-- 3  CH3
			-- 4  CH4
			-- 5  CH5
			-- 6  CH6
			-- 7  CH7
			-- 9  UNKNOWN
			-- 10 UNKNOWN
			-- 11 CL1
			-- 12 CL2
			-- 13 CL3
			-- 14 CL4
			-- 15 CL5
			-- 16 CL6
			-- 17 CL7
			-- 18 CL9

			local operation_in_outlet = current_data.p_371
			-- 0 Inlet
			-- 1 Outlet

			local sound_mode = current_data.p_368
			-- 0 standard
			-- 1 boost
			-- 2 silent

			-- Aurora 2 updates this automatically if there is a heating curve active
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
				if not custom_heating_curve_on then
					table.insert(changes, { "418", 0 })
				end
				if mode ~= 1 then -- 1 = heating
					table.insert(changes, { "363", 1 })
				end
				if curve_heating ~= 18 then -- LH8
					table.insert(changes, { "370", 18 })
				end

				return changes
			elseif value == OPERATING_PRESET.HEATING_WEATHER then
				local changes = {}

				if not power_on then
					table.insert(changes, { "357", 1 })
				end
				if custom_heating_curve_on then
					table.insert(changes, { "418", 1 })
				end
				if mode ~= 1 then -- 1 = heating
					table.insert(changes, { "363", 1 })
				end

				chosen_curve_heating = require_arg(current_data, "enum_f32_heating_curve_preset")
				local bdk_curve_heating = curve_heating_to_bdk_value(chosen_curve_heating)
				if curve_heating ~= bdk_curve_heating then
					table.insert(changes, { "370", bdk_curve_heating })
				end

				return changes
			elseif value == OPERATING_PRESET.ACTIVE_COOLING then
				local changes = {}

				if not power_on then
					table.insert(changes, { "357", 1 })
				end
				if custom_heating_curve_on then
					table.insert(changes, { "418", 1 })
				end
				if mode ~= 0 then -- 0 = cooling
					table.insert(changes, { "363", 0 })
				end
				if curve_cooling ~= 18 then -- 18 = CL8
					table.insert(changes, { "369", 18 })
				end
				if operation_in_outlet ~= 1 then -- 1 = outlet
					table.insert(changes, { "371", 1 })
				end

				return changes
			elseif value == OPERATING_PRESET.HEATING_UP_PROTOCOL then
				local changes = {}

				if not power_on then
					table.insert(changes, { "357", 1 })
				end
				if custom_heating_curve_on then
					table.insert(changes, { "418", 1 })
				end
				if curve_heating ~= 0 then -- 0 = Off
					table.insert(changes, { "370", 0 })
				end
				chosen_set_temp_heating = require_arg(current_data, "degrees_f32_set_water_temp")
				if set_water_temp_heating ~= chosen_set_temp_heating then
					table.insert(changes, { "593", chosen_set_temp_heating })
				end
				if sound_mode ~= 0 then -- 0 = standard
					table.insert(changes, { "368", 0 })
				end

				return changes
			else
				error("Aurora 2 does not operating preset: " .. value)
			end
		end,
		enum_f32_sound_mode = function(current_data, value)
			local sound_mode = current_data.p_368
			-- 0 standard
			-- 1 boost
			-- 2 silent

			local target
			if value == SOUND_MODE.STANDARD then
				target = 0
			elseif value == SOUND_MODE.SILENT then
				target = 2
			elseif value == SOUND_MODE.BOOST then
				target = 1
			else
				error("Aurora 2 does not support sound mode: " .. value)
			end

			if sound_mode ~= target then
				return { { "368", target } }
			end

			return {}
		end,
		degrees_f32_heating_start_ambient_temp = function(current_data, value)
			local heating_start_ambient_temp = current_data.p_341 -- degrees
			if heating_start_ambient_temp ~= value then
				return { { "341", value } }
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
