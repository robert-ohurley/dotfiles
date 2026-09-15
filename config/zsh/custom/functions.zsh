mkbranch() {
  local number="$1"
  shift

  local parts=()
  for word in "$@"; do
    # Convert to lowercase and replace spaces/underscores with dash
    kebab=$(echo "$word" | tr '[:upper:]' '[:lower:]' | tr ' _' '-')
    parts+=("$kebab")
  done

  local suffix=$(IFS=- ; echo "${parts[*]}")

  branch_name="vivi-${number}-${suffix}"

  echo "$branch_name" | xclip -selection clipboard
  git checkout -b "$branch_name"
}


mkprname() {
  local branch_name prefix rest pr_title
  branch_name=$(git branch --show-current)

  prefix=$(echo "$branch_name" | sed -E 's/^(vivi-[0-9]+)-.*/\1/I' | tr '[:lower:]' '[:upper:]')
  rest=$(echo "$branch_name" | sed -E "s/^vivi-[0-9]+-//I" | tr '-' ' ' | awk '{print tolower($0)}')
  rest=$(echo "$rest" | awk '{$1=toupper(substr($1,1,1)) substr($1,2); print}')

  pr_title="${prefix} ${rest}"

  # Copy to clipboard only if a GUI clipboard is available
  if command -v xclip >/dev/null 2>&1 && { [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; }; then
    printf '%s' "$pr_title" | xclip -selection clipboard >/dev/null 2>&1 || true
  fi

  printf '%s' "$pr_title"
}

mkpr() {
  local base="${1:-master}"
  GH_EDITOR=true GH_PROMPT_DISABLED=1 gh pr create \
    --base "$base" \
    --head "$(git branch --show-current)" \
    --title "$(mkprname)" \
    --body "" \
    --web
}

# raisepr [head] [into] <base>
#   raisepr main                  # current branch -> main
#   raisepr feature-x main
#   raisepr feature-x into main
raisepr() {
  if [[ $# -lt 1 ]]; then
    echo "usage: raisepr [head] [into] <base>" >&2
    return 1
  fi

  local head base
  if [[ $# -eq 1 ]]; then
    head="$(git branch --show-current)"
    base="$1"
  elif [[ $# -ge 3 && "$2" == "into" ]]; then
    head="$1"
    base="$3"
  else
    head="$1"
    base="$2"
  fi

  GH_EDITOR=true GH_PROMPT_DISABLED=1 gh pr create \
    --base "$base" \
    --head "$head" \
    --title "Merge $head into $base" \
    --body "" \
    --web
}

addPath() {
	echo "export PATH=$1:\$PATH\n" >> $ZSH/custom/path.zsh
}

t() {
	selected=$(find ~/ -maxdepth 4 \( -path '*/.local/*' -o -path '*/.cache/*' -o -path '*/.config/*' -o -path '*/node_modules/*' \) -prune -o -type d -print | fzf)

	if [[ -z $selected ]]; then
	    exit 0
	fi

	selected_name=$(basename "$selected" | tr . _)
	#Start a new session or attach to an existing session named $selected_name
	tmux new-session -A -c $selected -s $selected_name
	
	cd selected
}

# Simple navigation
f() {
	local cache_file="${XDG_CACHE_HOME:-$HOME/.cache}/f_history"
	local selected_directory

	selected_directory=$(
		{
			if [[ -f "$cache_file" ]]; then
				while IFS= read -r dir; do
					[[ -d "$dir" ]] && echo "$dir"
				done < "$cache_file"
			fi
			find ~/ -maxdepth 4 \( -path '*/.local/*' -o -path '*/.cache/*' -o -path '*/node_modules/*' -o -path '*/yazi/*' -o -path '*/rustup/*' -o -path '*/.rbenv/*' -o -path '*/.docker/*' -o -path '*/.gem/*' -o -path '*/snap/*' -o -path '*/tmp/*' \) -prune -o -type d -print
		} | awk '!seen[$0]++' | fzf
	)

	[[ -n "$selected_directory" ]] && {
		cd "$selected_directory"
		mkdir -p "$(dirname "$cache_file")"
		local tmp=$(mktemp)
		echo "$selected_directory" > "$tmp"
		[[ -f "$cache_file" ]] && grep -vxF "$selected_directory" "$cache_file" >> "$tmp"
		head -n 50 "$tmp" > "$cache_file"
		rm -f "$tmp"
	}
}

y() {
	local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
	yazi "$@" --cwd-file="$tmp"
	if cwd="$(command cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
		builtin cd -- "$cwd"
	fi
	rm -f -- "$tmp"
}

killport() {
	isNum='^[0-9]+$'

	if ! [[ $1 =~ $isNum ]] 
	then
		echo "Provide a valid port number" 
	else
		echo "Killing PID: $(lsof -ti :$1) on port $1"
		kill $(lsof -ti :$1)
	fi

}

mkcd() {
	mkdir $1
	cd $1
}


#not as root
update_homelab_repo() {
  scp rojet@192.168.0.169:/opt/stacks/pihole/etc-pihole/custom.list "$HOME/dev/homelab/pihole/custom.list"
  scp -r "rojet@192.168.0.5:/etc/nginx/sites-available/*" /home/rob/dev/homelab/nginx/sites-available
}

update_nginx() {
  rsync -avz --progress /home/rob/dev/homelab/nginx/sites-available/ root@192.168.0.5:/etc/nginx/sites-available/
  ssh root@192.168.0.5 \
    'ln -sf /etc/nginx/sites-available/* /etc/nginx/sites-enabled/ &&
     nginx -t &&
     systemctl reload nginx'
}

update_pihole() {
  scp /home/rob/dev/homelab/pihole/custom.list root@192.168.0.169:/opt/stacks/pihole/etc-pihole/custom.list
}

tvivi() {
  local base="/home/rob/dev/vivi-local-cloud"
  local p_backend="/home/rob/dev/vivi-local-cloud/vivi-backend"
  local p_portal="/home/rob/dev/vivi-local-cloud/vivi-portal"
  local p_client="/home/rob/dev/vivi-client"

  # 1) Prompt first
  echo "Pick a project:"
  select choice in "$p_backend" "$p_portal" "$p_client"; do
    [[ -n "${choice:-}" ]] && break
    echo "Invalid selection. Try again."
  done

  # 2) cd there, run docker compose up (wait to finish)
  cd "$base" || { echo "Could not cd to $base"; return 1; }
  if type dcu >/dev/null 2>&1; then
    dcu            # run your alias in the foreground
  else
    # Fallback if alias isn't available in this shell
    docker compose up -d
  fi

  # Work out order: chosen first, then the other two
  local dirs names
  case "$choice" in
    "$p_backend")
      dirs=("$p_backend" "$p_portal" "$p_client")
      names=("vivi-backend" "vivi-portal" "vivi-client")
      ;;
    "$p_portal")
      dirs=("$p_portal" "$p_backend" "$p_client")
      names=("vivi-portal" "vivi-backend" "vivi-client")
      ;;
    "$p_client")
      dirs=("$p_client" "$p_backend" "$p_portal")
      names=("vivi-client" "vivi-backend" "vivi-portal")
      ;;
  esac

  # 3) Create clean tmux session and windows
  local sess="vivi"
  tmux has-session -t "$sess" 2>/dev/null && tmux kill-session -t "$sess"

  tmux new-session -d -s "$sess" -n "${names[0]}" -c "${dirs[0]}"
  tmux new-window  -t "$sess":2 -n "${names[1]}" -c "${dirs[1]}"
  tmux new-window  -t "$sess":3 -n "${names[2]}" -c "${dirs[2]}"

  tmux select-window -t "$sess":1
  tmux attach -t "$sess"
}

alias tv='tvivi'

cb() {
  cliphist list | fzf | cliphist decode | xclip -selection clipboard
}

gc() {
  local branch="$1"
  if git show-ref --verify --quiet "refs/heads/$branch"; then
    git checkout "$branch"
  else
    git checkout -b "$branch"
  fi
}

#must run from receiver root
receive() {
  adb shell am force-stop io.vivi.receiver.supervisor
  adb shell am force-stop io.vivi.receiver

  ./gradlew :app-canvas:assembleGoldfingerDebug \
    && adb install -r app-canvas/build/outputs/apk/goldfinger/debug/app-canvas-goldfinger-armeabi-v7a-debug.apk \
    && adb shell monkey -p io.vivi.receiver.supervisor 1
}

# Show, grouped by tracked submodule (vivi-gstreamer, schemas, vivi-box), every
# place it appears across my repos with the repo, path and branch@hash - so it's
# easy to confirm all repos point at the same commit. Starts with a repo summary.
# No args -> my working repos. Pass repo paths to override.
#   submodule-branches
#   submodule-branches /path/to/repo ...
submodule-branches() {
  local repos
  if (( $# )); then
    repos=("$@")
  else
    repos=(
      /home/rob/dev/cloud_for_migrations/vivi-local-cloud/vivi-anywhere
      /home/rob/dev/vivi-receiver
      /home/rob/dev/vivi-box
      /home/rob/dev/cloud_for_migrations/vivi-local-cloud/vivi-service-box
    )
  fi
  local tokens=(vivi-gstreamer schemas vivi-box)
  local -a rows
  local repo reponame t line out rb rh

  print -- "### repos ###"
  for repo in "${repos[@]}"; do
    reponame=${repo:t}
    rb=$(git -C "$repo" symbolic-ref --short -q HEAD || echo "(detached)")
    rh=$(git -C "$repo" rev-parse --short HEAD 2>/dev/null)
    printf "  %-16s %s @ %s\n" "$reponame" "$rb" "$rh"
    out=$(SMB_FILTER="${tokens[*]}" git -C "$repo" submodule foreach --recursive --quiet '
      case "$displaypath" in receiver/*|*/receiver/*) exit 0 ;; esac  # skip the receiver nested in vivi-box
      name=${displaypath##*/}
      for tok in $SMB_FILTER; do
        case "$name" in
          *"$tok"*)
            branch=$(git symbolic-ref --short -q HEAD || echo "(detached)")
            printf "%s|%s|%s\n" "$tok" "$displaypath" "$branch @ $(git rev-parse --short HEAD)"
            break ;;
        esac
      done
    ')
    while IFS= read -r line; do
      [[ -z $line ]] && continue
      rows+=("${line%%|*}|$reponame|${line#*|}")
    done <<< "$out"
  done

  local tok rrepo rpath rbh found
  for t in $tokens; do
    print -- "\n### $t ###"
    found=0
    for line in "${rows[@]}"; do
      IFS='|' read -r tok rrepo rpath rbh <<< "$line"
      if [[ $tok == "$t" ]]; then
        printf "  %-16s %-46s %s\n" "$rrepo" "$rpath" "$rbh"
        found=1
      fi
    done
    (( found )) || print -- "  (none)"
  done
}

# Report every display output and flag the failure that silently breaks hotplug:
# a monitor that is connected but has no matching autorandr profile, so autorandr
# applies nothing and the screen stays dark. autorandr matches on (output -> EDID),
# so a brand-new panel -- or a known panel that the DP hub happened to enumerate
# on a different port -- matches nothing until it has been saved.
#   monitors              # report; names the fix when something is unmatched
#   monitors --save NAME  # put the unmatched monitor right of the laptop, save NAME
monitors() {
  command -v xrandr    >/dev/null || { print -u2 "monitors: xrandr not found"; return 1; }
  command -v autorandr >/dev/null || { print -u2 "monitors: autorandr not found"; return 1; }

  local INT=eDP-1 save_as=""
  case "${1:-}" in
    "")     ;;
    --save) save_as="${2:-}"
            [[ -n $save_as ]] || { print -u2 "monitors: --save needs a profile name"; return 1; } ;;
    *)      print -u2 "usage: monitors [--save NAME]"; return 1 ;;
  esac

  # Monitor model per output, decoded from the EDID display-name descriptor
  # (tag 000000fc, then 13 bytes of ASCII terminated by 0x0a).
  local -A model
  local out hex nm tag
  while read -r out hex; do
    [[ -z $out || -z $hex ]] && continue
    # Tag fc is the display-name descriptor; laptop panels often carry only the
    # fe (alphanumeric string) one instead.
    nm=""
    for tag in 000000fc00 000000fe00; do
      [[ $hex == *$tag* ]] || continue
      nm=$(print -r -- "${hex#*$tag}" | cut -c1-26 | sed 's/../\\x&/g')
      nm=$(printf '%b' "$nm" | head -1 | tr -c '[:print:]' ' ' | sed 's/[[:space:]]*$//')
      [[ -n $nm ]] && break
    done
    model[$out]="${nm:-unknown}"
  done < <(autorandr --fingerprint 2>/dev/null)

  local detected
  detected=$(autorandr --detected 2>/dev/null | head -1)
  local -a profiles
  profiles=(${(f)"$(autorandr 2>/dev/null | sed 's/ (.*//')"})

  # name|state|geometry|primary|preferred-mode
  local -a rows
  rows=(${(f)"$(xrandr --query | awk '
    function flush() { if (n != "") print n"|"s"|"g"|"p"|"pref }
    /^[A-Za-z0-9-]+ (connected|disconnected)/ {
      flush(); n=$1; s=$2; g="-"; p=""; pref="-"
      if ($3 == "primary") p="primary"
      for (i=3; i<=NF; i++) if ($i ~ /^[0-9]+x[0-9]+\+-?[0-9]+\+-?[0-9]+$/) { g=$i; break }
      next
    }
    /^[ \t]+[0-9]+x[0-9]+/ { if (pref == "-" && $0 ~ /\+/) pref=$1; next }
    END { flush() }')"})

  local -a dark
  local n s g p pref row
  print -- "profile  ${detected:-none detected  <- ${#profiles} saved, none match}"
  print --
  for row in "${rows[@]}"; do
    IFS='|' read -r n s g p pref <<< "$row"
    if [[ $s == disconnected ]]; then
      printf "  %-8s %-20s %s\n" "$n" "-" "disconnected"
    elif [[ $g == "-" ]]; then
      dark+=("$n")
      printf "  %-8s %-20s %-15s%s (prefers %s)\n" "$n" "-" "CONNECTED, OFF" "${model[$n]:-?}" "$pref"
    else
      printf "  %-8s %-20s %-14s %s\n" "$n" "$g" "active${p:+ *}" "${model[$n]:-?}"
    fi
  done

  (( ${#dark} )) || { print -- "\nAll connected outputs are active."; return 0; }

  local ext="${dark[1]}"

  # Two different faults land here, and they need opposite fixes. No profile
  # matched -> the panel is unknown and wants saving. A profile DID match but
  # the output is still dark -> the profile never got applied (systemd dropped
  # the hotplug event) or the mode-set silently failed cold, as 4K60 does here.
  if [[ -n $detected ]]; then
    print -- "\n$ext is connected but dark, though profile '$detected' matches it."
    print -- "So the profile was never applied, or its mode-set failed cold."
    local burst
    burst=$(systemctl show autorandr.service -p StartLimitBurst --value 2>/dev/null)
    if [[ $burst == 1 ]]; then
      print -- "\n  StartLimitBurst=1: a hotplug emits a burst of DRM events and"
      print -- "  systemd drops all but the first with 'start-limit-hit', so the"
      print -- "  settled event never lands. Reinstall the override:"
      print -- "      config/autorandr/install-system.sh"
    fi
    print -- "\nBring it up now with:"
    print -- "      autorandr --load $detected"
    print -- "      config/autorandr/postswitch   # warm-up, workspaces, polybar"
    return 1
  fi

  print -- "\n$ext is connected but dark: ${model[$ext]:-unknown} matches no saved profile."

  if [[ -z $save_as ]]; then
    local suggest="docked-${${ext:l}//-/}-${${model[$ext]:l}//[^a-z0-9]/}"
    print -- "Save one with:  monitors --save $suggest"
    return 1
  fi

  local mode
  mode=$(xrandr --query | awk -v o="$ext" '
    $1==o && $2=="connected" {f=1; next} f&&/^[^ \t]/{exit} f&&/\+/{print $1; exit}')
  [[ -n $mode ]] || { print -u2 "monitors: no preferred mode for $ext"; return 1; }

  # 8bpc before saving: these links terminate in HDMI and autorandr --save
  # captures whatever is live, so a 12bpc capture would outlive this run.
  print -- "\nSetting $ext to $mode right of $INT at 8bpc, saving as '$save_as'..."
  xrandr --output "$ext" --set "max bpc" 8 2>/dev/null
  xrandr --output "$INT" --auto --pos 0x0 \
         --output "$ext" --mode "$mode" --right-of "$INT" --primary || return 1
  sleep 1
  autorandr --save "$save_as" --force || return 1
  print -- "Saved. Re-run 'monitors' to confirm."
}
