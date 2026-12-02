local state_dir = "/home/lommix/.local/state/blitzdenk/aseprite"
local request_path = state_dir .. "/request.lua"
local response_path = state_dir .. "/response.txt"

local function quote(value)
	return "'" .. value:gsub("'", "'\\''") .. "'"
end

local function shell(command, timeout)
	return blitz.shell({ cmd = command, timeout = timeout or 15 })
end

local function run(command)
	local output, ok = shell(command)
	if not ok then error("command failed: " .. tostring(output)) end
	return output
end

local tool = blitz.register_tool({
	name = "aseprite_lua",
	description = [[
Run Lua in the active Aseprite sprite. Returns the script return value or the Aseprite error.
Load helpers with dofile("/home/lommix/.config/aseprite/scripts/blitzdenk/api.lua") for pixel drawing, packed RGBA conversion, and palette remapping.
Set capture=true for a screenshot. Screenshots are off by default.
]],
	args = {
		script = { type = "string", description = "Aseprite Lua code to run", required = true },
		save = { type = "boolean", description = "Save the active sprite after successful execution" },
		capture = { type = "boolean", description = "Return an Aseprite window screenshot; defaults to false" },
	},
	func = function(ctx, call)
		local script = call.arguments.script
		if type(script) ~= "string" or script == "" then error("script is required") end
		if #script > 128 * 1024 then error("script is too large; maximum is 128 KiB") end

		local save = call.arguments.save == true
		local capture = call.arguments.capture == true
		ctx:set_status("running Aseprite Lua")

		run("mkdir -p " .. quote(state_dir))
		os.remove(response_path)
		local request = assert(io.open(request_path, "w"))
		request:write("__BLITZ_SAVE__ = " .. tostring(save) .. "\n")
		request:write(script)
		request:close()

		local output = run("xdotool search --onlyvisible --class Aseprite | head -n 1")
		local window_id = output:match("%d+")
		if not window_id then error("Aseprite window not found") end

		run("xdotool windowactivate --sync " .. window_id .. " 2>/dev/null || xdotool windowfocus " .. window_id)
		run("xdotool key --clearmodifiers F5")
		run("sleep 0.2")
		run("xdotool key --clearmodifiers alt+f Down Down Down Down Down Down Down Down Down Right Return")

		local wait_command = "for i in $(seq 1 240); do if [ -f " .. quote(response_path)
			.. " ]; then cat " .. quote(response_path) .. "; exit 0; fi; sleep 0.05; done; exit 124"
		local response, finished = shell(wait_command, 15)
		if not finished or response == "" then
			error("Aseprite script did not finish. Check the Aseprite security prompt or console.")
		end

		local status, result = response:match("^(%u+)\n(.*)$")
		if status == "ERROR" then error(result) end
		if status ~= "OK" then error("Aseprite returned an invalid response") end

		os.remove(request_path)
		os.remove(response_path)
		local message = "Aseprite script completed."
			.. (save and " Sprite saved." or " Sprite not saved.")
		if result ~= "" then message = message .. "\n" .. result end
		if not capture then return { msg = message } end

		local screenshot = blitz.write_tempfile("aseprite.png", "")
		run("import -window " .. window_id .. " " .. quote(screenshot))
		local image_file = assert(io.open(screenshot, "rb"))
		local image_data = image_file:read("*a")
		image_file:close()
		local encoded, encode_ok = blitz.base64.encode(image_data)
		if not encode_ok then error("failed to encode Aseprite screenshot") end

		return {
			msg = message,
			img = { media_type = "image/png", data = encoded },
		}
	end,
})

return { tool = tool }
