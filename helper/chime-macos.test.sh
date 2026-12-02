#!/bin/sh
#
# Behaviour test for helper/chime-macos.sh, runnable on any POSIX shell (CI uses
# ubuntu-latest). A fake `afplay` plays a short tone and logs the call, so the
# test covers what macOS would otherwise hide: tones are not lost when several
# commands land inside one playback window, two tones queue instead of
# overlapping, and the helper exits once the Host process is gone.
#
# Usage: sh helper/chime-macos.test.sh

set -u

here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)

fake="$work/afplay"
log="$work/play.log"
command_file="$work/command.json"

cat > "$fake" <<'EOF'
#!/bin/sh
echo "$1" >> "$FAKE_LOG"
sleep 1
EOF
chmod +x "$fake"

sleep 30 &
parent=$!

cleanup() {
  kill "$parent" 2>/dev/null
  kill "$helper" 2>/dev/null
  rm -rf "$work"
}
helper=
trap cleanup 0

FAKE_LOG="$log" sh "$here/chime-macos.sh" "$parent" "$command_file" "$work/done.wav" "$work/ask.wav" 0.1 "$fake" &
helper=$!

emit() {
  printf '{"seq":%s,"mode":"%s","tone":"%s"}' "$1" "$2" "$3" > "$command_file"
}

# Three tones inside one playback window: all of them must play, in order.
emit 2001 done done
sleep 0.2
emit 2002 ask ask
sleep 0.2
emit 2003 done done
sleep 4

# A tone with no sound ('') must not play anything.
emit 2004 none ''
sleep 0.6

failures=0
fail() {
  failures=$((failures + 1))
  echo "FAIL  $1"
}

if [ -f "$log" ]; then
  played=$(grep -c . "$log")
  tones=$(sed 's|.*/||' "$log" | tr '\n' ' ')
else
  played=0
  tones=''
fi

if [ "$played" -ne 3 ]; then
  fail "expected 3 tones, played $played ($tones)"
else
  echo "PASS  three tones played"
fi

if [ "$tones" = "done.wav ask.wav done.wav " ]; then
  echo "PASS  tones queued in order"
else
  fail "tone order: $tones"
fi

# The Host went away: the helper must notice and exit on its own.
kill "$parent" 2>/dev/null
sleep 0.8
if kill -0 "$helper" 2>/dev/null; then
  fail 'helper still running after the Host went away'
else
  echo "PASS  helper exits with the Host"
fi

if [ "$failures" -eq 0 ]; then
  echo 'chime helper test passed'
  exit 0
fi
echo "$failures check(s) failed"
exit 1
