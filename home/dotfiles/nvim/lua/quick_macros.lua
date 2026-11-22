-- ADVANCED SELECTION UTILITIES

-- Helper local function for regex pattern escaping
local function escape_pattern(text)
    return text:gsub("([^%w])", "%%%1")
end

-- Prompted string replacement inside visual selections
vim.keymap.set("v", "rr", function()
    local from = vim.fn.input("Replace what: ")
    if from == "" then return end
    local to = vim.fn.input("Replace with: ")
    from = vim.fn.escape(from, "[[/.*$^~[]]]")
    to = vim.fn.escape(to, [[\/]])
    vim.cmd(string.format("'<,'>s/%s/%s/g", from, to))
end, { silent = true, desc = "Prompted regex replace in selection" })

-- Replace visual selection EVERYWHERE in the current file.
-- The selection is used as the literal "from" pattern; you only type the "to" text.
vim.keymap.set("v", "r", function()
    -- Yank current selection into register x
    vim.cmd([[normal! "xy]])
    local from = vim.fn.getreg("x")
    if from == "" then return end

    -- Trim trailing newline (visual-line mode V includes it)
    from = from:gsub("\n$", "")

    -- Multi-line selections can't be matched with a plain :s pattern
    if from:find("\n") then
        vim.notify(
            "Multi-line replacement not supported — use rr instead",
            vim.log.levels.WARN
        )
        return
    end

    local to = vim.fn.input("Replace selection with: ")
    if to == "" then return end

    -- Escape for \V (very-nomagic) pattern: only / and \ are special.
    -- Order matters: escape \ first so the /-escapes below aren't re-escaped.
    local escaped_from = from:gsub("\\", "\\\\"):gsub("/", "\\/")

    -- Escape for the replacement: /, &, ~, \ are special in :s replacements.
    local escaped_to = to
        :gsub("\\", "\\\\")
        :gsub("/", "\\/")
        :gsub("&", "\\&")
        :gsub("~", "\\~")

    vim.cmd(string.format("%%s/\\V%s/%s/g", escaped_from, escaped_to))
end, { silent = true, desc = "Replace selection everywhere in file" })

-- Swaps surrounding bracket formats on selected rows
vim.keymap.set("v", "rw", function()
    local from = vim.fn.input("Replace wrapper {}, [], (): ")
    if from == "" or #from < 2 then return end
    local to = vim.fn.input("Replace with {}, [], (): ")
    if to == "" or #to < 2 then return end

    local start = vim.fn.getpos("v")
    local finish = vim.fn.getpos(".")
    local srow, erow = math.min(start[2], finish[2]), math.max(start[2], finish[2])
    local lines = vim.api.nvim_buf_get_lines(0, srow - 1, erow, false)

    for i, line in ipairs(lines) do
        local l = line
        l = l:gsub(escape_pattern(from:sub(1, 1)), to:sub(1, 1))
        l = l:gsub(escape_pattern(from:sub(2, 2)), to:sub(2, 2))
        lines[i] = l
    end
    vim.api.nvim_buf_set_lines(0, srow - 1, erow, false, lines)
end, { silent = true, desc = "Replace targeted surrounding brackets" })

-- Wraps visual boundaries inside an input pair character matrix
vim.keymap.set("v", "<leader>w", function()
    vim.cmd([[normal! "xy]])
    local pairs = {
        ["("] = { "(", ")" }, [")"] = { "(", ")" },
        ["["] = { "[", "]" }, ["]"] = { "[", "]" },
        ["{"] = { "{", "}" }, ["}"] = { "{", "}" },
        ["<"] = { "<", ">" }, [">"] = { "<", ">" },
    }
    vim.schedule(function()
        vim.ui.input({ prompt = "Wrap selection with: " }, function(input)
            if not input or input == "" then return end
            local open_char, close_char = input, input
            if pairs[input] then open_char, close_char = pairs[input][1], pairs[input][2] end
            local macro = "gv" .. "c" .. open_char .. "<C-r>x" .. close_char .. "<Esc>"
            local keys = vim.api.nvim_replace_termcodes(macro, true, false, true)
            vim.api.nvim_feedkeys(keys, "n", false)
        end)
    end)
end, { desc = "Wrap visual selection with match pair characters" })

-- ─────────────────────────────────────────────────────────────
-- Buffer navigation — text buffers only, no loop
-- ─────────────────────────────────────────────────────────────

local function get_text_buffers()
    local all = vim.fn.getbufinfo({ buflisted = 1 })
    local filtered = {}
    for _, b in ipairs(all) do
        local buftype = vim.fn.getbufvar(b.bufnr, '&buftype')
        if buftype == '' and b.name ~= '' then
            table.insert(filtered, b)
        end
    end
    return filtered
end

local function goto_next_buffer()
    local bufs = get_text_buffers()
    if #bufs == 0 then return end

    local cur = vim.fn.bufnr('%')
    local idx = 0
    for i, b in ipairs(bufs) do
        if b.bufnr == cur then idx = i; break end
    end

    if idx == 0 then
        -- Currently on a terminal/help/scratch — jump into the list from the top.
        vim.cmd('buffer ' .. bufs[1].bufnr)
        return
    end

    if idx == #bufs then
        vim.notify("Reached the end of the buffer list", vim.log.levels.INFO)
        return
    end

    vim.cmd('buffer ' .. bufs[idx + 1].bufnr)
end

local function goto_prev_buffer()
    local bufs = get_text_buffers()
    if #bufs == 0 then return end

    local cur = vim.fn.bufnr('%')
    local idx = 0
    for i, b in ipairs(bufs) do
        if b.bufnr == cur then idx = i; break end
    end

    if idx == 0 then
        -- Currently on a terminal/help/scratch — jump into the list from the bottom.
        vim.cmd('buffer ' .. bufs[#bufs].bufnr)
        return
    end

    if idx == 1 then
        vim.notify("Reached the start of the buffer list", vim.log.levels.INFO)
        return
    end

    vim.cmd('buffer ' .. bufs[idx - 1].bufnr)
end

-- Delete any existing global mapping on <M-Tab> (some plugins claim it)
pcall(vim.keymap.del, "n", "<M-Tab>")
vim.keymap.set("n", "<M-Tab>", goto_next_buffer, {
    desc = "Next text buffer",
    silent = true,
})

-- Same for <S-Tab> in case a plugin has claimed it
pcall(vim.keymap.del, "n", "<S-Tab>")
vim.keymap.set("n", "<S-Tab>", goto_prev_buffer, {
    desc = "Previous text buffer",
    silent = true,
})

-- Alternate buffer toggle
vim.keymap.set("n", "<Tab>", "<cmd>b#<CR>", {
    desc = "Toggle alternate buffer",
    silent = true,
})

-- LSP and some pickers set <M-Tab> BUFFER-LOCALLY, which beats global mappings.
-- Re-claim it on every buffer enter and after LspAttach (deferred one tick so
-- the plugin's mapping lands first, then we override it).
vim.api.nvim_create_autocmd({ "BufEnter", "BufWinEnter", "LspAttach" }, {
    callback = function(args)
        local buf = args.buf
        if not buf or buf == 0 then return end
        vim.schedule(function()
            pcall(vim.keymap.del, "n", "<M-Tab>", { buffer = buf })
            vim.keymap.set("n", "<M-Tab>", goto_next_buffer, {
                buffer = buf,
                silent = true,
                desc = "Next text buffer",
            })
        end)
    end,
})
