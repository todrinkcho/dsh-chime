#!/bin/sh
#
# macOS helper for @todrink/dsh-chime.
#
# Reads the same JSON command file as the Windows helper and plays the
# requested WAV with /usr/bin/afplay. Playback runs in the background, so a
# 1.5 s chime never stalls the poll loop; two tones never overlap, they queue.
# There is deliberately no Dock badge here: this Host half has no Electron app
# object, and osascript cannot set the real app badge. The helper owns no
# persistent state beyond the last seen seq, and exits as soon as the Host
# process is gone, so it cannot become an orphan.
#
# Usage:
#   chime-macos.sh <parent-pid> <command-file> <done-wav> <ask-wav> <poll-seconds> [afplay]

set -u

parent_pid=${1:?parent pid required}
command_file=${2:?command file required}
done_wav=${3:?done wav required}
ask_wav=${4:?ask wav required}
poll_seconds=${5:-0.35}
afplay_bin=${6:-/usr/bin/afplay}

last_seq=0
play_pid=

stop_play() {
  if [ -n "$play_pid" ]; then
    kill "$play_pid" 2>/dev/null
    wait "$play_pid" 2>/dev/null
    play_pid=
  fi
}

trap 'stop_play; exit 0' TERM INT HUP

if [ ! -x "$afplay_bin" ]; then
  exit 0
fi

play() {
  # Wait for the previous tone to finish before starting the next one, so the
  # two chimes queue instead of overlapping; the poll loop keeps running in
  # between because playback is a background child.
  if [ -n "$play_pid" ]; then
    wait "$play_pid" 2>/dev/null || true
    play_pid=
  fi
  "$afplay_bin" "$1" >/dev/null 2>&1 &
  play_pid=$!
}

while kill -0 "$parent_pid" 2>/dev/null; do
  payload=$(cat "$command_file" 2>/dev/null || true)
  if [ -n "$payload" ]; then
    seq=$(printf '%s\n' "$payload" | sed -n 's/.*"seq":\([0-9][0-9]*\).*/\1/p')
    tone=$(printf '%s\n' "$payload" | sed -n 's/.*"tone":"\([a-z]*\)".*/\1/p')
    case "$seq" in
      ''|*[!0-9]*) seq=0 ;;
    esac
    if [ "$seq" -gt "$last_seq" ]; then
      last_seq=$seq
      case "$tone" in
        done) play "$done_wav" ;;
        ask) play "$ask_wav" ;;
      esac
    fi
  fi
  sleep "$poll_seconds"
done

stop_play
exit 0
