function fn_rg_replace() {
  from=$1
  to=$2
  pth=$3
  rg "${from}" --files-with-matches | xargs sed -i 's/'"${from}"'/'"${to}"'/g'
}
