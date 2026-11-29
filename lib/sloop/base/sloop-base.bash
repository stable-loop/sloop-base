sloop-base() {
  if command sloop-base "$@"; then
    if [[ $# -eq 2 && $1 == init ]]; then
      builtin cd -- "./$2" || return
    fi
  else
    return $?
  fi
}
