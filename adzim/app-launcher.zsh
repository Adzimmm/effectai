#!/bin/zsh
# EffectAI.app's main executable: sets up the Agent panel's folder and EffectCraft's own settings folder, then becomes
# the app (exec, so the Dock, the menu bar and Quit belong to it). The Agent panel starts the brain itself and it
# inherits this environment: `effectcraft-cli mcp` finds the open window by the connection file in
# EFFECTCRAFT_CONFIG_DIR, and ADZIM_DIR is the panel's consent. As on Windows, the Agent may open from and save to the
# whole disk (agents.json). Installed by adzim/make_app.sh as Contents/MacOS/EffectAI.
CONTENTS=${0:A:h:h}
export EFFECTCRAFT_CONFIG_DIR="$HOME/Library/Application Support/EffectAI"
DIR="$EFFECTCRAFT_CONFIG_DIR/adzim"
OUTDIR="$HOME/Adzim/EffectAI"
export ADZIM_DIR="$DIR" ADZIM_APP=EffectAI ADZIM_CLI="$CONTENTS/MacOS/effectcraft-cli"

# Apps opened from Finder or Spotlight get a bare PATH: add the places claude, codex, python3 and ffmpeg live
path=($HOME/.local/bin /opt/homebrew/bin /usr/local/bin $HOME/.npm-global/bin $HOME/.bun/bin $path)
export PATH

mkdir -p "$DIR/inbox" "$OUTDIR"; chmod 700 "$DIR"
print -r -- '{
  "allowAgentControl": true,
  "controlPort": 0,
  "readRoot": "/",
  "writeRoot": "/",
  "whenAppClosed": "launch"
}' > "$EFFECTCRAFT_CONFIG_DIR/agents.json"
# EffectAI is open already: hand the files over to it
if pgrep -f "$CONTENTS/MacOS/effectai-engine" >/dev/null 2>&1; then
  exec "$CONTENTS/MacOS/effectai-engine" "$@"
fi
# this app's own brain left from a crash (its pid file, written by the panel)
if [[ -s "$DIR/brain.pid" ]]; then
  BPID=$(<"$DIR/brain.pid")
  [[ $BPID == <-> ]] && ps -p $BPID -o command= 2>/dev/null | grep -qE '(agent_boot|kraf_otak)\.py' && kill $BPID 2>/dev/null
  rm -f "$DIR/brain.pid"
fi
# A fresh start begins with an empty chat (the brain clears it when the app quits, too); a job cut off by the app
# closing stays in unfinished.json, for "continue"
print -r -- '{"lines": [], "busy": false, "status": ""}' > "$DIR/state.json"; print -r -- '{}' > "$DIR/sessions.json"
rm -f "$DIR"/inbox/*.json(N) "$DIR"/{clear,stop,login,login_cancel,logout,login.json}
exec "$CONTENTS/MacOS/effectai-engine" "$@" 2>> "$DIR/app.log"
