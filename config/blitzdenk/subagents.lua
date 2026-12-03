local prompts = require("prompts")
local models = require("provider")
local tools = require("tools")

local M = {}

-------------------------------------------------------------------------------------------------
--- Sub agent devs
-------------------------------------------------------------------------------------------------
M.researcher_id = blitz.add_agent({
	name = "researcher",
	description = [[
Answers questions by reading code, files, docs and seraching the internet. Locates
definitions, symbols, paths, and patterns; reports facts.
Can search the web. Not for finding bugs in written code; use code-reviewer.
]],
	prompt = prompts.explore,
	effort = "medium",
	model = models.default_model,
	tools = {
		blitz.tools.BASH,
		blitz.tools.READ,
		tools.web_fetch,
		tools.web_search,
	},
})

M.reviewer_id = blitz.add_agent({
	name = "code-reviewer",
	description = [[
Finds bugs, logic errors, edge cases, and correctness issues in code that
was just written or changed: a diff, a function, a module, or a PR.
Read-only; reports findings, never edits.
]],
	prompt = prompts.review,
	effort = "high",
	model = models.default_model,
	tools = {
		blitz.tools.READ,
		blitz.tools.BASH,
	},
})

M.builder_id = blitz.add_agent({
	name = "builder",
	description = "Implements one approved slice of a spec inside a fixed write set. No user contact, no subagents.",
	prompt = prompts.builder,
	effort = "high",
	model = models.default_model,
	tools = {
		blitz.tools.BASH,
		blitz.tools.READ,
		blitz.tools.WRITE,
		blitz.tools.EDIT,
	},
})

M.prose_reviewer_id = blitz.add_agent({
	name = "prose-reviewer",
	description = [[
Finds AI slop, structural tells, and hollow claims in text meant for people:
docs, website copy, posts, emails, READMEs. Reviews English and German.
Read-only; reports findings, never edits. Do not use for conversation or
code review.
]],
	prompt = prompts.prose_review,
	effort = "max",
	model = models.default_model,
	clean = true,
	skills = false,
	in_agent_tool = false,
	tools = {
		blitz.tools.READ,
		blitz.tools.BASH,
	},
})

M.orchistrator_id = blitz.add_agent({
	name = "lead",
	description = "The team leader will handle big tasks by working his own team of agents.",
	prompt = prompts.orchistrate,
	effort = "max",
	model = models.kimi,
	in_agent_tool = false,
	tools = {
		blitz.toolsets.BASH_BACKGROUND,
		blitz.toolsets.SUBAGENTS,
		blitz.tools.READ,
		blitz.tools.WRITE,
		blitz.tools.EDIT,
		blitz.tools.ASK,
	},
})

blitz.set_agent_subagents(M.orchistrator_id, {
	M.researcher_id,
	M.builder_id,
	M.reviewer_id,
})

return M
