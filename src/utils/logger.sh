#!/usr/bin/env bash

# Text color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

# Log levels (used by log_with_level / log_with_verbose_check)
DEBUG="debug"
INFO="info"
WARNING="warning"
ERROR="error"

# Numeric log-level thresholds and active LOG_LEVEL
_LOG_NUM_DEBUG=0
_LOG_NUM_INFO=1
_LOG_NUM_WARN=2
_LOG_NUM_ERROR=3

if [[ "${debug:-false}" == "true" ]]; then
  LOG_LEVEL="${LOG_LEVEL:-debug}"
else
  LOG_LEVEL="${LOG_LEVEL:-info}"
fi

#------------------------------------------------------------------------------
# Internal helpers: level normalization, numeric mapping, threshold check
#------------------------------------------------------------------------------
_normalize_log_level() {
  local raw="${1,,}"
  case "$raw" in
    debug|0)        printf '%s' "$DEBUG" ;;
    info|1)         printf '%s' "$INFO" ;;
    warn|warning|2) printf '%s' "$WARNING" ;;
    error|3)        printf '%s' "$ERROR" ;;
    *)              printf '%s' "$raw" ;;
  esac
}

_log_level_to_num() {
  case "$(_normalize_log_level "$1")" in
    "$DEBUG")   printf '%s' "$_LOG_NUM_DEBUG" ;;
    "$INFO")    printf '%s' "$_LOG_NUM_INFO" ;;
    "$WARNING") printf '%s' "$_LOG_NUM_WARN" ;;
    "$ERROR")   printf '%s' "$_LOG_NUM_ERROR" ;;
    *)          printf '%s' "$_LOG_NUM_INFO" ;;
  esac
}

_should_log() {
  local msg_num active_num
  msg_num=$(_log_level_to_num "$1")
  if [[ "${debug:-false}" == "true" ]]; then
    active_num=$_LOG_NUM_DEBUG
  else
    active_num=$(_log_level_to_num "${LOG_LEVEL:-info}")
  fi
  (( msg_num >= active_num ))
}

#------------------------------------------------------------------------------
# Set the active log level (debug | info | warn | warning | error)
#------------------------------------------------------------------------------
set_log_level() {
  local normalized
  normalized=$(_normalize_log_level "${1:-}")
  case "$normalized" in
    "$DEBUG"|"$INFO"|"$WARNING"|"$ERROR")
      LOG_LEVEL="$normalized"
      export LOG_LEVEL
      ;;
    *)
      echo -e "${YELLOW}[ WARN ]${RESET}  Invalid log level '${1:-}'. Keeping '$LOG_LEVEL'." >&2
      return 1
      ;;
  esac
}

#------------------------------------------------------------------------------
# Low-level levelled logger — used internally and by log_with_verbose_check
#------------------------------------------------------------------------------
log_with_level() {
  local rawLevel=${1:-}
  shift || true

  if [ -z "$rawLevel" ] || [ -z "${1:-}" ]; then
    echo "Usage: log_with_level <log_level> <log_message>"
    return 1
  fi

  local logLevel
  logLevel=$(_normalize_log_level "$rawLevel")
  local logMessage="$*"

  case "$logLevel" in
    "$DEBUG")
        echo -e "${CYAN}DEBUG${RESET}  $logMessage"
        ;;
    "$INFO")
        echo -e "${BLUE}INFO${RESET}   $logMessage"
        ;;
    "$WARNING")
        echo -e "${YELLOW}WARN${RESET}   $logMessage"
        ;;
    "$ERROR")
        echo -e "${RED}ERROR${RESET}  $logMessage"
        ;;
    *)
        echo "$logMessage"
        ;;
  esac
}

#------------------------------------------------------------------------------
# Verbose-gated logger — only prints when isVerbose=true
#------------------------------------------------------------------------------
log_with_verbose_check() {
  local isVerbose=${1:-}
  local logLevel=${2:-}
  shift && shift || true

  if [ -z "$isVerbose" ] || [ -z "$logLevel" ] || [ -z "${1:-}" ]; then
    echo "Usage: log_with_verbose_check <verbose_flag> <log_level> <log_message>"
    return 1
  fi

  if [ "$isVerbose" = true ]; then
    log_with_level "$logLevel" "$*"
  fi
}

#------------------------------------------------------------------------------
# Levelled shorthand wrappers — respect LOG_LEVEL / debug=true
#------------------------------------------------------------------------------
log_info() {
  _should_log "$INFO" && log_with_level "$INFO" "$*"
  return 0
}

log_debug() {
  _should_log "$DEBUG" && log_with_level "$DEBUG" "$*"
  return 0
}

# Writes timestamped plain text directly to $GAZELLE_LOG when logging is active,
# without cluttering stdout unless debug=true (or LOG_LEVEL=debug).
log_trace() {
  if _should_log "$DEBUG"; then
    log_with_level "$DEBUG" "$*"
  elif [[ -n "${GAZELLE_LOG:-}" ]]; then
    printf '[%s] TRACE  %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$GAZELLE_LOG"
  fi
}

# Lightweight function entry/exit tracing using ${FUNCNAME[1]}
log_func_start() {
  local fn="${FUNCNAME[1]:-main}"
  if [[ $# -gt 0 ]]; then
    log_trace "ENTER ${fn} ($*)"
  else
    log_trace "ENTER ${fn}"
  fi
}

log_func_end() {
  local rc="${1:-$?}"
  local fn="${FUNCNAME[1]:-main}"
  log_trace "EXIT ${fn} (rc=${rc})"
  return "$rc"
}

#------------------------------------------------------------------------------
# Structured output helpers — use these in deployer scripts
#------------------------------------------------------------------------------

# Major section header: ==> Title
log_section() {
  echo -e "\n${BLUE}${BOLD}==> $*${RESET}"
}

# Step in progress (no newline — caller must follow with log_ok or log_failed)
# Pads to column 55 so status tags align regardless of message length.
log_step() {
  printf "%-60s" "    $*"
}

# Success status — appended on same line as log_step
log_ok() {
  echo -e "${GREEN}[  ok  ]${RESET}"
}

# Skipped status — appended on same line as log_step
log_skipped() {
  echo -e "${YELLOW}[skipping]${RESET}"
}

# Failure status — appended on same line as log_step, optional detail on next line
log_failed() {
  echo -e "${RED}[FAILED]${RESET}"
  if [ -n "$1" ]; then
    echo -e "         ${RED}$*${RESET}"
  fi
}

# Warning message (non-fatal)
log_warn() {
  _should_log "$WARNING" || return 0
  echo -e "${YELLOW}[ WARN ]${RESET}  $*"
}

# Error message (fatal — caller should exit after)
log_error() {
  _should_log "$ERROR" || return 0
  echo -e "${RED}ERROR${RESET}  $*"
}

# Success banner — green box with fixed 34-char rule
log_banner() {
  echo -e "\n${GREEN}==================================${RESET}"
  echo -e "${GREEN} $*${RESET}"
  echo -e "${GREEN}==================================${RESET}"
}
