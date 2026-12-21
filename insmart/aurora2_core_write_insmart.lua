-- Device:            Aurora 2 Core
-- Module provider:   Insmart
-- parameter_name + value -> insmart api calls

local OPERATING_PRESET = {
	CUSTOM              = 0, -- read only: device matches no preset (manual change, failed rollback, ...)
	OFF                 = 1, -- power off
	HEATING_THERMOSTAT  = 2, -- power on, mode heating, p28 = always on, Type temperature setting = heating curve control, Zone 1 high-temperature heating curve operation = 9, Zone 2 high-temperature heating curve operation = 9
	HEATING_WEATHER     = 3, -- power on, mode heating, Custom stooklijn verwarmen buiten 1 = user arg, Custom stooklijn verwarmen buiten 2 = user arg, Custom curve verwarmen water temp 1 = user arg, Custom curve verwarmen water temp 2 = user arg
	ACTIVE_COOLING      = 4, -- power on, mode cooling
	HEATING_UP_PROTOCOL = 5, -- not available
	HEATING_WEATHER_CUSTOM = 6, --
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

-- local function curve_heating_to_bdk_register(curve_heating)
-- end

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
			local power_on                           = current_data.p_357 == 1

			local mode                               = current_data.p_363 - 1
			-- 0 cooling
			-- 1 heating
			-- 2 unknown
			-- 3 automatic

			local type_temp_setting                  = current_data.p_629
			-- mirrors Aurora 3 (p_629): 1 = heating curve control

			local zone1_high                         = current_data.p_618
			-- mirrors Aurora 3 (p_618): 1-8 HH1-HH8, 9 = custom curve

			local zone1_low                          = current_data.p_617
			-- mirrors Aurora 3 (p_617): 1-8 HL1-HL8, 9 = custom curve

			local circulation_set_temp_cadence       = current_data.p_342
			-- 0 1min aan/3min uit
			-- 1 1min aan/10min uit
			-- 2 2min aan/15min uit
			-- 3 Altijd aan

			local custom_curve_ambient_left          = current_data.p_631
			local custom_curve_ambient_right         = current_data.p_632
			local custom_curve_set_temp_left         = current_data.p_633
			local custom_curve_set_temp_right        = current_data.p_634

			local chosen_curve_heating               = current_data["arg:enum_f32_heating_curve_preset"]            -- CURVE_HEATING

			local chosen_custom_curve_ambient_left   = current_data["arg:degrees_f32_heating_curve_ambient_left"] -- 1
			local chosen_custom_curve_set_temp_left  = current_data["arg:degrees_f32_heating_curve_set_temp_left"] -- 1
			local chosen_custom_curve_ambient_right  = current_data["arg:degrees_f32_heating_curve_ambient_right"] -- 2
			local chosen_custom_curve_set_temp_right = current_data["arg:degrees_f32_heating_curve_set_temp_right"] -- 2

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
				if mode ~= 1 then -- 1 = heating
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
				if circulation_set_temp_cadence ~= 3 then -- 3 = always on
					table.insert(changes, { "342", 3 })
				end

				return changes
			elseif value == OPERATING_PRESET.HEATING_WEATHER then
				local changes = {}

				if not power_on then
					table.insert(changes, { "357", 1 })
				end
				if mode ~= 1 then -- 1 = heating
					table.insert(changes, { "363", 2 })
				end
				chosen_custom_curve_ambient_left = require_arg(current_data, "degrees_f32_heating_curve_ambient_left")
				chosen_custom_curve_set_temp_left = require_arg(current_data, "degrees_f32_heating_curve_set_temp_left")
				chosen_custom_curve_ambient_right = require_arg(current_data, "degrees_f32_heating_curve_ambient_right")
				chosen_custom_curve_set_temp_right = require_arg(current_data, "degrees_f32_heating_curve_set_temp_right")

				if custom_curve_ambient_left ~= chosen_custom_curve_ambient_left then
					table.insert(changes, { "631", chosen_custom_curve_ambient_left })
				end
				if custom_curve_ambient_right ~= chosen_custom_curve_ambient_right then
					table.insert(changes, { "632", chosen_custom_curve_ambient_right })
				end
				if custom_curve_set_temp_left ~= chosen_custom_curve_set_temp_left then
					table.insert(changes, { "633", chosen_custom_curve_set_temp_left })
				end
				if custom_curve_set_temp_right ~= chosen_custom_curve_set_temp_right then
					table.insert(changes, { "634", chosen_custom_curve_set_temp_right })
				end

				return changes
			elseif value == OPERATING_PRESET.ACTIVE_COOLING then
				local changes = {}

				if not power_on then
					table.insert(changes, { "357", 1 })
				end
				if mode ~= 0 then -- 0 = cooling
					table.insert(changes, { "363", 1 })
				end

				return changes
			else
				error("Aurora 2 Core does not support operating preset: " .. value)
			end
		end,
		enum_f32_sound_mode = function(_, value)
			if value ~= SOUND_MODE.STANDARD then
				error("Aurora 2 Core only supports standard")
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
