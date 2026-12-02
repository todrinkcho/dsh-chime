# @todrink/dsh-chime

[![ci](https://github.com/todrinkcho/dsh-chime/actions/workflows/ci.yml/badge.svg)](https://github.com/todrinkcho/dsh-chime/actions/workflows/ci.yml)
[![npm](https://img.shields.io/npm/v/@todrink/dsh-chime.svg)](https://www.npmjs.com/package/@todrink/dsh-chime)

「跑完了叫我」 — a "tell me when it's done" for DeepSeek Harness: a chime when a turn finishes, plus a colored dot on the Windows taskbar button that stays until you read it. macOS gets the chime without the badge.

| Moment | Sound | Windows taskbar button | macOS |
| --- | --- | --- | --- |
| A turn finishes and nothing else is running | one "ding" | green dot | sound only |
| The agent asks you a question / waits for an approval | two-note "ding-dong" | amber dot | sound only |
| You focus the window (= you read it) | — | dot cleared; an unanswered question brings the amber dot back when you look away | — |

The dot is a Windows taskbar **overlay icon** (`ITaskbarList3::SetOverlayIcon`). Windows 11 paints it in the upper-right corner of the button, which is what makes it read as a little unread bubble; Explorer owns the exact position, the app cannot move it. There is no unread-count API on Windows, so this is a dot, not a number.

Turns started from an IM bot (WeChat, Feishu, DingTalk, ... through dsh-im) **do not** ring the desktop: otherwise a bot answering in a group chat would chime at you all day. Turns started in the desktop window, or woken by a goal round, a teammate message or a background job, still notify.

Platform support: **Windows desktop shell** gets the chime and the taskbar badge. **macOS** gets the chime only; there is no Dock badge. In a browser (`dsh web`) the chime still plays but there is nothing to badge.

## macOS

Verified on macOS 26.4 (Apple Silicon, arm64) with DSH 0.2.2-rc.5.

- Sound only: `assets/done.wav` and `assets/ask.wav` are played with `/usr/bin/afplay`.
- No Dock badge. This Host half does not receive Electron's `app` object, and setting a badge through `osascript` would not be the app's real Dock badge, so it is deliberately omitted instead of simulated.
- The macOS helper is `helper/chime-macos.sh`. It reads the same JSON command file as the Windows helper and exits with the Host process, so it cannot become an orphan. Playback runs in the background, so a 1.5 s chime never stalls the poll loop; two tones queue instead of overlapping or overwriting each other.
- `processName` is Windows-only and is ignored on macOS.

## Install

Requirements: Windows 10/11 or macOS with the DeepSeek Harness desktop app. Node 18+ (ships with DSH). No admin rights, no build step, no dependencies.

**From npm** — nothing to download. Open **Plugins** in the sidebar, click **Add plugin**, type `@todrink/dsh-chime` in the package field (a version is optional, e.g. `@todrink/dsh-chime@1.0.0`), then click **Install**. Or ask your agent to run `plugin_manager` with `install_bundle` and the same name. A freshly published version takes a few minutes to reach a mirror registry such as npmmirror; if the install says the package is missing, pick the official npm registry in the dialog's **Registry** selector and retry.

**From the release zip** — download `dsh-chime-1.0.4.zip` from [Releases](https://github.com/todrinkcho/dsh-chime/releases/latest), unzip it (the archive contains one top-level `@todrink/dsh-chime/` folder), then install that folder as a bundle:

- **GUI** — **Plugins** → **Add plugin**, and pick the folder; or
- **Agent** — ask your agent to run `plugin_manager` with `install_bundle` and the folder's absolute path.

**From git** — `git clone https://github.com/todrinkcho/dsh-chime.git`, then one of the two ways above.

Check that the row **Task chime and badge** is enabled in **Plugins**, then start a turn and switch to another window: Windows shows the green dot, macOS plays the chime. This is a Host-only bundle; there is no Client half (`dsh.bundle.patch` points at `cordis.patch.yml`).

## Configuration

Edit the `config` block in `cordis.patch.yml` (or the plugin's row in Plugin Manager):

| Key | Default | Meaning |
| --- | --- | --- |
| `enabled` | `true` | Master switch |
| `chimeOnDone` | `true` | Play the "ding" when a turn finishes |
| `chimeOnAsk` | `true` | Play the chime when the agent waits for you |
| `watchApprovals` | `true` | Count approval prompts as "waiting for you" too |
| `ignoreImTurns` | `true` | Skip the notification for turns started by an IM bot |
| `imRpcIdPrefixes` | see below | RPC id prefixes that mark a prompt as coming from an IM channel |
| `quietMs` | `900` | How long everything must stay idle before "finished" is announced (debounces back-to-back tool calls) |
| `processName` | `DeepSeek Harness` | Window process to badge (Windows only); only change it if you renamed the install |
| `helperPollMs` | `350` | Helper polling interval; lower reacts faster, costs more battery |
| `debug` | `true` | Write `plugin.log` / `helper.log` |

Default `imRpcIdPrefixes`: `feishu`, `weixin`, `dingtalk`, `wecomapp`, `wecom`, `qq`, `slack`, `telegram`, `discord`, `whatsapp`, `imessage`, `matrix`, `email`, `office`, `im`. Prompts typed in the desktop window carry a bare UUID with no channel prefix, so they never match.

## Logs

Logs live under `$DSH_HOME/cache/task-chime-badge/` (default: `%USERPROFILE%\.dsh\cache\task-chime-badge\` on Windows, `~/.dsh/cache/task-chime-badge/` on macOS) and are truncated when they pass 256 KB:

- `plugin.log` — the Host half's decisions (which agent started/finished, when "finished" was announced, command sequence numbers).
- `helper.log` — what the Windows helper actually did (which window it found, which overlay it painted, whether the WAV played, focus changes). The macOS helper is a small shell script and does not write a separate log.

Set `debug: false` to stop writing them.

## How it works

- `index.js` (Host half) listens to four seams:
  - `agent/status` keeps the set of running agents; when the last one turns idle and stays quiet for `quietMs`, the turn counts as finished.
  - `session/event` follows `turn/start` / `user/message` / `turn/end` and records the `source.rpcId` of every real prompt in the open turn, so a turn that came only from IM can be skipped. A turn with no prompt of its own (goal round, subagent, background job) still notifies.
  - `user-questions/request` and `approval/request` are wrapped around `next()`: Windows raises the amber dot while the user is being asked and clears it when the answer settles; macOS plays the ask chime.
- Every state change writes one small JSON file, `$DSH_HOME/cache/task-chime-badge/command.json` (default `~/.dsh/cache/...`), with a timestamp-based `seq` (written to a temp file, then renamed, so a reader never sees half a command).
- `helper/taskbar-helper.ps1` (Windows) is one long-lived, hidden PowerShell process. It polls the command file, paints the overlay through the COM interface `ITaskbarList3`, plays the WAV through `winmm!PlaySound`, watches the foreground window, and exits by itself once the Host process is gone. No sockets, no network, no admin rights, no changes to your system sounds.
- `helper/chime-macos.sh` (macOS) polls the same command file and plays the requested WAV with `/usr/bin/afplay`; it exits when the Host process is gone. No badge, no network, no system-sound changes.
- The two chimes are synthesized WAVs (`assets/done.wav`, `assets/ask.wav`), so the plugin neither depends on nor modifies your system sound scheme.

## Limitations

- Windows taskbar badge only. `ITaskbarList3` needs a real taskbar button; a browser tab has none.
- macOS is sound-only. There is no Dock badge; see the macOS section above.
- Overlay dot, not an unread count — Windows has no badge-count API for taskbar buttons.
- No dot while the window is focused (that counts as read), but the chime still plays. Switch to another window to see the dot.
- A full-screen app (F11 in a browser, games) covers the whole taskbar, so the dot is hidden until you leave full screen.
- The badge lives on the taskbar button: if the window is folded into the tray or the taskbar is hidden, there is no button to paint.
- Explorer restart is handled (the COM object is re-created on failure), but a restart of the harness itself is what replaces the helper.

## Troubleshooting

| Symptom | Check |
| --- | --- |
| No chime, no dot | `plugin.log` — was the turn announced? Is `enabled` true? Is the window actually going idle? |
| No chime on macOS | `plugin.log`; run `/usr/bin/afplay assets/done.wav` to check the audio path; confirm the helper is running with `pgrep -fl chime-macos` |
| Chime but never a dot (Windows) | `helper.log` for `no taskbar window` — the window may be minimized to tray, the taskbar hidden, or `processName` wrong |
| Two chimes for one turn | Another copy of the plugin is installed and running |
| Nothing at all, no logs | The plugin did not activate: check its row in **Plugins**, then restart the app |

## Uninstall

Disable or remove the bundle in **Plugins**. The helper exits together with the Host process; nothing is left behind except the logs under `$DSH_HOME/cache/task-chime-badge/` (default `~/.dsh/cache/...`), which you can delete.

## License

[MIT](LICENSE)
