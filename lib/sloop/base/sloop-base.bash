sloop-base() {
  if command sloop-base "$@"; then
    if [[ $# -eq 2 && $1 == new ]]; then
      builtin cd -- "./$2" || return
    fi
  else
    return $?
  fi
}
