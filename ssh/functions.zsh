function fn_ssh_keygen_quantum_safe_nopw() {
  outputpath=${1:-'sshkey_midsa44-ec25519'}
  ssh-keygen -f $outputpath -N "" -t mldsa44-ed25519 -a 32 -q
}
