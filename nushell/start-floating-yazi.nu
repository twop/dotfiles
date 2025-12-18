let target_dir = $env.PWD
let run_command = "nu ~/.config/nushell/smart-cwd-yazi.nu"
# let run_command = "cd " + $env.PWD + "; yazi"
zellij run -f -c -- $run_command
