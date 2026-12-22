alias a='vibe --model mistral-4-small --max-price 0.3'
alias myskills="cd ~/ai-skills"
alias agc-agents-combine="cat ~/AGENTS.md >> AGENTS.md.n 2>/dev/null && cat ./AGENTS.md >> AGENTS.md.n 2>/dev/null && mv AGENTS.md.n AGENTS.md"

alias vipl='vibe --model mistral-large --max-price 0.3 --trust --agent auto-approve -p'
alias vipltsk='vibe --model mistral-large --max-price 0.1 --trust --agent auto-approve --prompt-file .tsk'
alias ,l=vipltsk
alias viple='vipl "Fix error described in '"'./.error'"'
dditional guidance:
- Do not produce summary, just say '"'OK'"' when you are  done.
- Limit your chain of thoughts to consise and relevant facts and thoughts. Eliminate any decorative language.
"'
alias viplp='vibe --model mistral-large --max-price 0.1 --trust --agent auto-approve --prompt-file'
alias viplc='vibe -c -p'
alias viplgo='vibe --model mistral-large --max-price 0.3 --trust --agent auto-approve -p go'
alias viplfb='vibe --model mistral-large --max-price 0.3 --trust --agent auto-approve -p fb'

alias vip='vibe --model mistral-4-small --max-price 0.3 --trust --agent auto-approve -p'
alias viptsk='vibe --model mistral-4-small --max-price 0.1 --trust --agent auto-approve --prompt-file .tsk'
alias ,=viptsk
alias vipe='vip "Fix error described in '"'./.error'"' 
dditional guidance:
- Do not produce summary, just say '"'OK'"' when you are  done.
- Limit your chain of thoughts to consise and relevant facts and thoughts. Eliminate any decorative language.
'
alias vipp='vibe --model mistral-4-small --max-price 0.1 --trust --agent auto-approve --prompt-file'
alias vipc='vibe -c -p'
alias vipgo='vibe --model mistral-4-small --max-price 0.3 --trust --agent auto-approve -p go'
alias vipfb='vibe --model mistral-4-small --max-price 0.3 --trust --agent auto-approve -p fb'

alias agvip='agr; vibe -p'
alias agvigo='agr; vibe -p go'
alias agvifb='agr; vibe -p fb'
alias agb='ssh a@"$(fn_aws_get_ec2_public_ip_by_name agbox)"'
alias agup='ec2up $(fn_aws_get_ec2_instance_id_by_name agbox)'
alias agb-admin='ssh admin@"$(fn_aws_get_ec2_public_ip_by_name agbox)"'
alias agp-agbox-push=fn_agbox_push
alias agl-agbox-pull=fn_agbox_pull
alias caiaga='ssh a@$HOST_CAIAGM'
alias caiagal='sshl 8080:127.0.0.1:8000 a@$HOST_CAIAGM'
alias caiagsl='sshl 8080:127.0.0.1:8000 a@$HOST_CAIAGS'
alias caiaga-std='ssh a@$HOST_CAIAGS'
alias caiagb='ssh b@$HOST_CAIAGM'
alias caiagb-std='ssh b@$HOST_CAIAGS'
alias aiaga='(ssh a@$HOST_CAIAGM)'
alias aiaga-std='(ssh a@$HOST_CAIAGS)'
alias aiagb='(ssh b@$HOST_CAIAGM)'
alias aiagb-std='(ssh b@$HOST_CAIAGS)'

alias aiagupm='(cd $PTH_AIAG_MINI; vagrant up)'
alias aiagups='(cd $PTH_AIAG_STD; vagrant up)'
alias caiagboxup='fn_aws_start_and_add_ec2_to_hosts agbox-cloud; echo "now:\ncaiagip-push; caiagip-pull; srclocalrc"'
alias caiagupm='fn_aws_start_and_add_ec2_to_hosts aiag-mini-kkl-cloud aiag-mini-kkl-cloud; echo "now:\ncaiagip-push; caiagip-pull; srclocalrc"'
alias caiagups='fn_aws_start_and_add_ec2_to_hosts aiag-std-kkl-cloud aiag-std-kkl-cloud; echo "now:\ncaiagip-push; caiagip-pull; srclocalrc"'
alias caiagip-push='fn_aiag_ip_push'
alias caiagip-pull='fn_aiag_ip_pull'
alias caiagdownm='fn_aws_stop_ec2 aiag-mini-kkl-cloud'
alias caiagdowns='fn_aws_stop_ec2 aiag-std-kkl-cloud'
alias caiagboxdown='fn_aws_stop_ec2 agbox'

alias k='[[ -f .tsk ]] && (mkdir -p .scratch/.done 2>/dev/null) && ts=$(date +%Y%m%d%H%M%S) && cp .tsk .scratch/.done/$ts.tsk.md && (mv .cmt .scratch/.done/$ts.cmt.txt 2>/dev/null)'
alias kk='[[ -f .tsk ]] && (mkdir -p .scratch/.done 2>/dev/null) && ts=$(date +%Y%m%d%H%M%S) && cp .tsk .scratch/.done/$ts.tsk.md && (mv .cmt .scratch/.done/$ts.cmt.txt 2>/dev/null) && (cp .ctx .scratch/.done/$ts.ctx.txt 2>/dev/null)'
alias nxt="fn_next_task .scratch/.next .tsk; fn_next_task .scratch/.next .cmt"
alias takeskill=fn_takeskill
alias aikb-here=fn_aikb_here
alias cxe="codex e"
alias cxr="codex resume"
alias cg="codex e go"
alias et='vim .tsk'
alias ee='vim .error'
alias agb-link-info=fn_agb_link_info
