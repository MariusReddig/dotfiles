local suppressMaximizeRule = hl.window_rule({
    -- Ignore maximize requests from all apps. You'll probably like this.
    name = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

local autoFitFloatingRule = hl.window_rule({
    -- Center every floating window and cap its size to the monitor, so
    -- windows that request a bigger-than-screen size get shrunk to fit
    -- instead of hanging off the edges.
    name = "auto-fit-floating-windows",
    match = { float = true },
    center = true,
    size = "<95% <95%",
})
