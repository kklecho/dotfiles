fn_ssh_keygen_passwordless() {
  ssh-keygen -f $1 -N "" -t mldsa44-ed25519 -a 32 -q
}
