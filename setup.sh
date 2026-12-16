#!/bin/sh
# Sets up UNIXish configurations.
# Helper to determine if a required program is available. Returns 0 for
# executables on PATH and anything the shell can run directly (an alias,
# builtin, keyword, or function). More POSIX compliant than "which" or
# "type" in shell scripts.
has() {
  # If the shell itself provides the name (alias, builtin, keyword, or
  # function), it is available even without a PATH executable.
  case "$(type "$1" 2>&1)" in
  *alias* | *builtin* | *keyword* | *function*) return 0 ;;
  *) ;;
  esac
  # use a name unlikely to collide with caller variables: POSIX sh has no
  # local scope, and clobbering e.g. the requires-loop's "$cmd" made the
  # "requires X but it is not installed" message print a blank.
  has_cmd="$(command -v "$1" 2>/dev/null)" || return 1
  [ -x "$has_cmd" ]
}
# Other setups exist in their own folders. This script checks for
# existence of the program to be installed before calling the
# appropriate scripts.
setup() {
  if [ "$1" != profile ]; then
    if has "$1"; then
      :
    elif [ -f "$dir/$1/requires_any" ]; then
      found_any=0
      while IFS= read -r cmd; do
        if has "$cmd"; then
          found_any=1
          break
        fi
      done <"$dir/$1/requires_any"
      if [ "$found_any" -eq 0 ]; then
        printf "%s requires at least one of these programs to be installed: " "$1"
        tr '\n' ' ' <"$dir/$1/requires_any"
        printf "\nQuitting.\n"
        return 1
      fi
    elif [ -f "$dir/$1/app" ]; then
      found_app=0
      while IFS= read -r app_name; do
        if [ -d "/Applications/${app_name}.app" ] ||
          [ -d "$HOME/Applications/${app_name}.app" ]; then
          found_app=1
          break
        fi
      done <"$dir/$1/app"
      if [ "$found_app" -eq 0 ]; then
        printf "%s requires one of these apps: " "$1"
        tr '\n' ' ' <"$dir/$1/app"
        printf "\nQuitting.\n"
        return 1
      fi
    else
      printf "%s is not installed in your system, quitting.\n" "$1"
      return 1
    fi
    if [ -f "$dir/$1/requires" ]; then
      while IFS= read -r cmd; do
        if ! has "$cmd"; then
          printf "%s requires %s but it is not installed, quitting.\n" "$1" "$cmd"
          return 1
        fi
      done <"$dir/$1/requires"
    fi
    if [ -f "$dir/$1/depends" ]; then
      while IFS= read -r dep; do
        setup "$dep" "$2"
      done <"$dir/$1/depends"
    fi
    printf "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~\n"
    printf "Initializing %s setup.\n" "$1"
  fi
  cd "$1" && ./setup.sh "$2" && printf "%s setup complete.\n" "$1" || printf "%s setup failed.\n" "$1"
  cd "$dir" || return 1
}
init_user() {
  printf "Script detected that you are running as root.\n"
  printf "This script will set your user as an administrator.\n"
  printf "and help you setup password.\n"
  name="you"
  printf "Preferred User Name (%s): \n" "${name}"
  printf "Please use alphanumerical characters and no whitespace.\n"
  while true; do
    read -r val
    case "$val" in
    *\ *) printf "Username cannot contain space, try again.\n" ;;
    "") printf "No input was given, please try again.\n" ;;
    **) break ;;
    esac
  done
  test -n "${val}" && name="${val}"
  unset val
  shell="/bin/sh"
  printf "Installed shells are:\n\n"
  cat /etc/shells
  printf "Please enter your preferred interactive shell: \n"
  while true; do
    read -r val
    found=0
    while IFS= read -r line; do
      if [ "$val" = "$line" ]; then
        found=1
        break
      fi
    done <"/etc/shells"
    if [ "$found" -eq 1 ]; then
      shell="$val"
      break
    fi
    printf "%s is not an available shell. Please type shell's full path.\n" "$val"
  done
  test -n "${val}" && shell="${val}"
  unset val
  # dirty way to set admin priviledge to user. Don't like it, but will
  # have to optimize later.
  adduser -G wheel "$name" -s "$shell" >/dev/null 2>&1 || adduser -G sudo "$name" -s "$shell" >/dev/null 2>&1
  # Endlessly prompt for password until password matches. Could use
  # cracklib to enforce/recommend better password, but at this year this
  # should be common knowledge.
  until passwd "$name"; do :; done
  # make user's home dir
  test -d "/home/$name" || mkdir "/home/$name"
  # CAREFUL! This is for WSL only.
  # Make sure you know what you are doing, and your install contains SYSTEMD
  # and your WSL version supports systemd!!!
  case "$(uname -r)" in
  *microsoft*)
    printf "\n[user]\ndefault = %s\n" "$name" >>/etc/wsl.conf
    has systemctl && printf "\n[boot]\nsystemd=true\n" | tee -a /etc/wsl.conf
    ;;
  esac
  # change home folder's ownership so default user can have rwx access
  # to it.
  chown -R "${name}:wheel" "/home/$name" >/dev/null 2>&1 || chown -R "${name}:sudo" "/home/$name" >/dev/null 2>&1
}
print_help() {
  printf "Usage: ./setup [options] [programs to set up]\n"
  printf "Available options:\n"
  printf "  -h: prints this help document\n"
  printf "  -d: default/docker mode. Do not prompt user for input.\n"
  printf "      Useful for default or non-interactive setup.\n"
  printf "Available programs to set up:\n"
  printf "if no argument given, all programs will be set up.\n"
  printf "  bash: Basic customization for Bash interactive shell\n"
  printf "  profile: basic shell startup\n"
  printf "  vim: Command Line Interface Editor\n"
  printf "  git: Modern VCS Tool for Programmers\n"
  printf "  tmux: Terminal/CLI Multiplexer\n"
  return 0
}
main() {
  # handles options/getopts. Currently supports -h for print help and -d
  # for default/docker install mode.
  while getopts "hd" opt; do
    case "$opt" in
    h)
      print_help
      return 0
      ;;
    d) default=1 ;;
    *)
      print_help
      return 1
      ;;
    esac
  done
  shift $((OPTIND - 1))
  # Default variable has value no matter what.
  default=${default-0}
  # Safe way to ensure we have current working directory correctly.
  dir=$(cd -- "$(dirname -- "$0")" >>/dev/null 2>&1 && pwd)
  cd "$dir" || return 0
  # non-default mode logic.
  if [ "$default" -eq 0 ]; then
    # in non-default mode, if user is running as root, help user set up
    if [ "$(id -u)" -eq 0 ]; then
      if (has useradd || has adduser) && has passwd; then
        init_user
        # after successfully setting up the user, re-execute this script
        # under the user's new credential.
        exec su - "$name" -c "$dir/setup.sh"
      else
        printf "You are running as root but your setup doesn't have useradd/adduser or passwd.\n"
        printf "Configs will be set to /root directory for now.\n"
      fi
    fi
  fi
  # default mode and non-default, root user.
  name=${name-${USER-$(whoami)}}
  if [ $# -eq 0 ]; then
    for i in "$dir"/*; do
      i="${i%*/}"
      i="${i##*/}"
      if [ -d "$i" ] && case "$i" in misc*) false ;; install*) false ;; config) false ;; *) true ;; esac then
        setup "$i" "$default"
      fi
    done
  else
    while [ $# -gt 0 ]; do
      case "$1" in
      *)
        if [ -d "$dir"/"$1" ]; then
          setup "$1" "$default"
        else
          printf "%s cannot be configured using this script." "$1"
          return 1
        fi
        ;;
      esac
      shift
    done
  fi
  printf "Setup complete, thank you for using this script.\n"
  if [ "$default" -eq 1 ] && [ "$name" != "$USER" ]; then
    exec su - "${name}"
  else
    . "$HOME"/.profile
  fi
  return 0
}
main "$@"
