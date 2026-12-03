local M = {}

local supported_extensions = {
	wav = true,
	ogg = true,
	mp3 = true,
}

local namespace = vim.api.nvim_create_namespace("lommix_oil_audio")
local state = {
	job = nil,
	path = nil,
	buffer = nil,
	extmark = nil,
	group = nil,
}

local function audio_at_cursor()
	local oil = require("oil")
	local entry = oil.get_cursor_entry()
	if not entry or entry.type ~= "file" then
		return nil
	end

	local extension = entry.name:match("%.([^.]+)$")
	if not extension or not supported_extensions[extension:lower()] then
		return nil
	end

	local directory = oil.get_current_dir()
	if not directory then
		return nil
	end
	return directory .. entry.name
end

local function clear_indicator()
	if state.buffer and state.extmark and vim.api.nvim_buf_is_valid(state.buffer) then
		vim.api.nvim_buf_del_extmark(state.buffer, namespace, state.extmark)
	end
	state.buffer = nil
	state.extmark = nil
end

local function clear_autocmds()
	if state.group then
		pcall(vim.api.nvim_del_augroup_by_id, state.group)
		state.group = nil
	end
end

local function clear_playback()
	state.job = nil
	state.path = nil
	clear_indicator()
	clear_autocmds()
end

function M.stop()
	local job = state.job
	clear_playback()
	if job then
		pcall(job.kill, job, 15)
	end
end

local function watch_buffer(buffer)
	state.group = vim.api.nvim_create_augroup("lommix_oil_audio", { clear = true })
	vim.api.nvim_create_autocmd({ "BufLeave", "BufDelete", "BufWipeout" }, {
		group = state.group,
		buffer = buffer,
		callback = M.stop,
	})
	vim.api.nvim_create_autocmd("VimLeavePre", {
		group = state.group,
		callback = M.stop,
	})
end

local function show_indicator(buffer, line)
	state.buffer = buffer
	state.extmark = vim.api.nvim_buf_set_extmark(buffer, namespace, line, 0, {
		virt_text = { { "  ▶ playing", "DiagnosticOk" } },
		virt_text_pos = "eol",
		hl_mode = "combine",
	})
end

local function play(path)
	if vim.fn.executable("mpv") ~= 1 then
		vim.notify("Audio playback requires mpv", vim.log.levels.ERROR)
		return
	end

	local buffer = vim.api.nvim_get_current_buf()
	local line = vim.api.nvim_win_get_cursor(0)[1] - 1
	state.path = path
	show_indicator(buffer, line)
	watch_buffer(buffer)

	local job
	job = vim.system(
		{ "mpv", "--no-video", "--really-quiet", "--terminal=no", "--force-window=no", "--", path },
		{ text = true },
		vim.schedule_wrap(function(result)
			if state.job ~= job then
				return
			end
			clear_playback()
			if result.code ~= 0 and result.signal == 0 then
				local details = vim.trim(result.stderr or "")
				local message = "Audio playback failed: " .. vim.fs.basename(path)
				if details ~= "" then
					message = message .. "\n" .. details
				end
				vim.notify(message, vim.log.levels.ERROR)
			end
		end)
	)
	state.job = job
end

function M.toggle()
	local path = audio_at_cursor()
	if not path then
		return false
	end

	if state.job and state.path == path then
		M.stop()
		return true
	end

	M.stop()
	play(path)
	return true
end

return M
