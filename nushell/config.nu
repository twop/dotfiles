# config.nu
#
# Installed by:
# version = "0.101.0"
#
# This file is used to override default Nushell settings, define
# (or import) custom commands, or run any other startup tasks.
# See https://www.nushell.sh/book/configuration.html
#
# This file is loaded after env.nu and before login.nu
#
# You can open this file in your default editor using:
# config nu
#
# See `help config nu` for more options
#
# You can remove these comments if you want or leave
# them for future reference.
# /Users/simonkorzunov/pub-git-repos/nu_scripts/themes
# Define module and source search path
const NU_LIB_DIRS = [
  '/Users/simonkorzunov/pub-git-repos/nu_scripts/themes'
]

$env.config.show_banner = false

# ---- carapase configuration ----
$env.CARAPACE_BRIDGES = 'zsh,fish,bash,inshellisense' # optional
mkdir ~/.cache/carapace
carapace _carapace nushell | save --force ~/.cache/carapace/init.nu
source ~/.cache/carapace/init.nu
# ----end of carapace ----

# source nu-themes/one-dark.nu
source ./nord-night.nu

# source ./smart-cwd-yazi.nu


# ---- lauch yazi ---- 
def --env y [...args] {
	let tmp = (mktemp -t "yazi-cwd.XXXXXX")
	yazi ...$args --cwd-file $tmp
	let cwd = (open $tmp)
	if $cwd != "" and $cwd != $env.PWD {
		cd $cwd
	}
	rm -fp $tmp
}
# ---- launch broot ---- 
alias b = broot 

# ---- just shortcuts for frequently uses apps---- 
alias cr = cargo run 

# ---- launch gitui ---- 
alias gu = gitui

# zellij welcome
alias zw = zellij -l welcome

source ~/.config/zoxide.nu

use '~/.config/broot/launcher/nushell/br' *

mkdir ~/.cache/starship
starship init nu | save -f ~/.cache/starship/init.nu
use '~/.cache/starship/init.nu'

use std/util "path add"
path add "~/.local/bin"
