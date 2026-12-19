# Set the directory we want to store zinit and plugins
ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"

# Download Zinit, if it's not there yet
if [ ! -d "$ZINIT_HOME" ]; then
   mkdir -p "$(dirname $ZINIT_HOME)"
   git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
fi

# Source/Load zinit
source "${ZINIT_HOME}/zinit.zsh"

# Add in zsh plugins
zinit light zsh-users/zsh-autosuggestions
zinit light zsh-users/zsh-syntax-highlighting
zinit light zsh-users/zsh-completions
zinit light Aloxaf/fzf-tab
zinit light softmoth/zsh-vim-mode

# Load completions
autoload -Uz compinit && compinit
export NGROK_URL="unthreateningly-scrubbable-lillia.ngrok-free.dev"
# History
HISTSIZE=5000
HISTFILE=$HOME/.config/zsh/custom/.zsh_history
SAVEHIST=$HISTSIZE
HISTDUP=erase
setopt appendhistory
setopt sharehistory
setopt hist_ignore_space
setopt hist_ignore_all_dups
setopt hist_save_no_dups
setopt hist_ignore_dups
setopt hist_find_no_dups

export EDITOR=nvim
export VISUAL=nvim

# Completion styling
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls --color $realpath'
zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'ls --color $realpath'

# Custom
source $HOME/.config/zsh/custom/path.zsh
source $HOME/.config/zsh/custom/functions.zsh
# Untracked, only on the work machine.
[[ -r $HOME/.config/zsh/custom/work_functions.zsh ]] && source $HOME/.config/zsh/custom/work_functions.zsh
source $HOME/.config/zsh/custom/config.zsh
source $HOME/.config/zsh/custom/aliases.zsh
source $HOME/.config/zsh/custom/android.zsh



eval "$(~/.local/bin/mise activate zsh)"

# Shell integrations
eval "$(starship init zsh)"
export PATH=$PATH:$HOME/.maestro/bin

export VIVI_ENABLE_SECRET_SETTINGS=true

pgrep -f "xclip -selection clipboard -o" >/dev/null || (
  while true; do
    xclip -selection clipboard -o 2>/dev/null | cliphist store 2>/dev/null
    sleep 0.5
  done >/dev/null 2>&1 &
)
