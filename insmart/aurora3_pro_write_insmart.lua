-- Device:            Aurora 3 pro
-- Module provider:   Insmart
-- parameter_name + value -> insmart api calls

local OPERATING_PRESET = {
	CUSTOM              = 0, -- read only: device matches no preset (manual change, failed rollback, ...)
	OFF                 = 1, -- power off
	HEATING_THERMOSTAT  = 2, -- power on, mode heating, zone1high custom, zone1low custom, typetempsetting heatingcurvecontrol
	HEATING_WEATHER     = 3, -- power on, mode heating, zone1high customerchoice, zone1low customerchoice, typetempsetting heatingcurvecontrol
	ACTIVE_COOLING      = 4, -- power on, mode cooling
	HEATING_UP_PROTOCOL = 5, -- power on, typetempsetting targetlwt
}

local SOUND_MODE = {
	STANDARD = 0,
	SILENT = 1,
	EXTRA_SILENT = 2,
	BOOST = 3,
}

return function(current_data, parameter_name, new_value)
	local mappings = {
		enum_f32_operating_mode = function(_, value)
			return {
				{ "363", value - 1 }
			}
		end,
		enum_f32_sound_mode = function(_, value)
			return {
				{ "363", value - 1 }
			}
		end,

	}

	local mapping = mappings[parameter_name]

	if not mapping then
		error("No write mapping found for parameter: " .. parameter_name)
	end

	return mapping(current_data, new_value)
end
