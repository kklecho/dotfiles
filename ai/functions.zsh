function fn_aiag_ip_push() {
    ip_mini=$(fn_aws_get_ec2_public_ip_by_name aiag-mini-kkl-cloud)
    ip_std=$(fn_aws_get_ec2_public_ip_by_name aiag-std-kkl-cloud)
    ssh kshishkin@kei 'rm .aiags 2>/dev/null'
    ssh kshishkin@kei 'rm .aiagsrc 2>/dev/null'
    ssh kshishkin@kei "echo ${ip_mini} aiag-mini-kkl-cloud >> .aiags"
    ssh kshishkin@kei "echo ${ip_std} aiag-std-kkl-cloud >> .aiags"
    ssh kshishkin@kei "echo export HOST_CAIAGM=${ip_mini} >> .aiagsrc"
    ssh kshishkin@kei "echo export HOST_CAIAGS=${ip_std} >> .aiagsrc"
}

function fn_aiag_ip_pull() {
    scp kshishkin@${HOST_KEI:-kei}:~/.aiags ~/
    scp kshishkin@${HOST_KEI:-kei}:~/.aiagsrc ~/
    cat ~/.aiagsrc >> ~/.localrc
}

function fn_agbox_push() {
  src_path=$1
  agbox_path=$2
  rsync -av \
    --cvs-exclude \
    --exclude .git \
    --exclude .ssh \
    --exclude .env \
    "$src_path" "$AGBOX_USERHOST":"$agbox_path"
}

function fn_agbox_pull() {
  agbox_path=$1
  dst_path=$2
  rsync -av \
    --cvs-exclude \
    --exclude .git \
    --exclude .ssh \
    --exclude .env \
    "$AGBOX_USERHOST":"$agbox_path" "$dst_path"
}

# function fn_agr_mini() {
#   fn_rebuild_agent_files
#   ( 
#     cd ~/prj/prjnow
#     rsync -av --copy-links .aiag-profiles/agents-andy.md a@aiag-std-kkl:~/repos/hopcar/AGENTS.md
#     rsync -av --copy-links .aiag-profiles/agents-bobby.md b@aiag-std-kkl:~/repos/hopcar/AGENTS.md
#   ) 
# }

# function fn_agr_std() {
#   fn_rebuild_agent_files
#   ( 
#     cd ~/prj/prjnow
#     rsync -av --copy-links .aiag-profiles/agents-andy.md a@aiag-std-kkl:~/repos/hopcar/AGENTS.md
#     rsync -av --copy-links .aiag-profiles/agents-bobby.md b@aiag-std-kkl:~/repos/hopcar/AGENTS.md
#   ) 
# }


function fcl-feedback-copy-to-local(){
  cur_hsh=$(git rev-parse --short HEAD)
  hsh=${1:-"$cur_hsh"}
  cp -r /tmp/reviewer-feedback-*${hsh}* ~/
}

function vibe-apply-feedback() {
  cur_hsh=$(git rev-parse --short HEAD)
  hsh=${1:-"$cur_hsh"}
  folder=$(ls -d $HOME/* | grep 'reviewer-feedback-' | grep "${hsh}" | tail -1)
  if [[ -d "$folder" && -z "$(ls -A "$folder")" ]]; then
    echo "Folder is empty"
    exit 1
  fi

  mv $(ls $folder/*-feedback.txt | head -1) .feedback.txt
  mv $(ls $folder/*-commit.txt | head -1) .commit.txt

  vibe -p "Apply review feedback provided in @./.feedback.txt"
}

function fn_takeskill() { 
  mkdir -p .vibe/skills 2>/dev/null; 
  mkdir -p .codex 2>/dev/null; 
  mkdir -p .claude 2>/dev/null; 
  mkdir -p .gemini 2>/dev/null; 
  ln -s ../.vibe/skills .codex/skills
  ln -s ../.vibe/skills .claude/skills
  ln -s ../.vibe/skills .gemini/skills
  [[ -d "$1" ]] && echo "$1" && rsync -av "$1" .vibe/skills 
}

function fn_aikb_here() {
  cwd_name=$(basename -- "$PWD")
  mkdir -p "$HOME/aikb/$cwd_name/llm_facts" 2>/dev/null
  mkdir -p "$HOME/aikb/$cwd_name/human_facts" 2>/dev/null
  mkdir -p "$HOME/aikb/$cwd_name/tool_facts" 2>/dev/null
  ln -s "$HOME/aikb/$cwd_name" ./.aikb
}

fn_next_task() {
    local source_file="$1"
    local target_file="$2"

    # Check if source file exists
    if [[ ! -f "$source_file" ]]; then
        echo "Error: Source file '$source_file' does not exist." >&2
        return 1
    fi

    # Check if source file is readable
    if [[ ! -r "$source_file" ]]; then
        echo "Error: Source file '$source_file' is not readable." >&2
        return 1
    fi

    # Extract first line and write to target file
    head -n 1 "$source_file" > "$target_file"

    # Remove first line from source file
    tail -n +2 "$source_file" > "$source_file.tmp" && mv "$source_file.tmp" "$source_file"

    echo "First line moved from '$source_file' to '$target_file'."
}

function fn_agb_link_info() {
  echo 'echo "export AGBOX_USERHOST='"${AGBOX_USERHOST}"'" >> ~/.agboxrc'
  echo 'echo '"'"'
function fn_agbox_push() {
  src_path=$1
  agbox_path=$2
  rsync -av \
    --cvs-exclude \
    --exclude .git \
    --exclude .ssh \
    --exclude .env \
    "$src_path" "$AGBOX_USERHOST":"$agbox_path"
}
'"'"' >> ~/.agboxrc
  '
  echo 'echo '"'"'
function fn_agbox_pull() {
  agbox_path=$1
  dst_path=$2
  rsync -av \
    --cvs-exclude \
    --exclude .git \
    --exclude .ssh \
    --exclude .env \
    "$AGBOX_USERHOST":"$agbox_path" "$dst_path"
}
'"'"' >> ~/.agboxrc
  '
  echo 'export agl-agbox-pull="source ~/.agboxrc;fn_agbox_pull" >> ~/.agboxrc'
  echo 'export agp-agbox-push="source ~/.agboxrc;fn_agbox_push" >> ~/.agboxrc'

  echo 'echo '"'"' if [ -f $HOME/.agboxrc ]; then
        source $HOME/.agboxrc
  fi
  '"'"' >> ~/.bashrc
  '
}
