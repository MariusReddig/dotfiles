---monitor-specific-rules---
hl.workspace_rule({ workspace = "name:game", monitor = "desc:AOC Q27G4N 2KQR1HA000189" })
hl.workspace_rule({
    workspace = "3",
    monitor = "desc:Samsung Electric Company SAMSUNG",
    default = true,
    persistent = true,
})
hl.workspace_rule({ workspace = "2", monitor = "desc:AOC Q27G4N 2KQR1HA000189", default = true, persistent = true })
hl.workspace_rule({
    workspace = "1",
    monitor = "desc:Fujitsu Siemens Computers GmbH B19-7 LED YV6V005490",
    default = true,
    persistent = true,
})

hl.window_rule({
    match = { class = "wine-sni-bridge" },
    workspace = "1 silent",
    float = true,
    no_focus = true,
    opacity = "0.0",
    border_size = false,
    no_shadow = true,
    no_blur = true,
    no_anim = true,
})
