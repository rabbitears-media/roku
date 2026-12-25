#!/usr/bin/env bash
# Shoots the store screenshots into screenshots/tv/ on the developer-mode Roku
# at ROKU_HOST (IP in .env.roku.local): sideloads this checkout built with its
# own registry section, signs in to SCREENSHOTS_SERVER as SCREENSHOTS_EMAIL
# through a TV link, and drives the app over ECP. SCREENSHOTS_GUEST_EMAIL
# joins Watch Together through the API. Leaves the dev channel on Home with
# nothing playing, the Watch Together it opened ended, and Sprite Fright's
# position at 2:48. Exits 0 with a message when no Roku answers.
#
# Every shot fails the run when its expected labels are missing, an error
# shows, or artwork is still loading, so the run is also an end-to-end check.
set -euo pipefail
cd "$(dirname "$0")/.."

# shellcheck source=scripts/lib.sh
. scripts/lib.sh

for var in SCREENSHOTS_SERVER SCREENSHOTS_EMAIL SCREENSHOTS_PASSWORD SCREENSHOTS_GUEST_EMAIL SCREENSHOTS_GUEST_PASSWORD; do
    [ -n "${!var:-}" ] || die "$var is not set; see .envrc.local.sample"
done

# local_env <key>: a value from .env.roku.local, quotes removed.
local_env() {
    [ -f .env.roku.local ] || return 0
    sed -n "s/^$1=//p" .env.roku.local | tr -d "\"'" | head -n 1
}
ROKU_HOST="${ROKU_HOST:-$(local_env IP | tr -d '[:space:]')}"
ROKU_PASSWORD="${ROKU_PASSWORD:-$(local_env PW)}"
if [ -z "$ROKU_HOST" ] || ! curl --silent --max-time 3 --output /dev/null "http://$ROKU_HOST:8060/query/device-info"; then
    echo "skipping screenshots/tv: no Roku answers at ROKU_HOST (IP in .env.roku.local)"
    exit 0
fi
[ -n "$ROKU_PASSWORD" ] || die "ROKU_PASSWORD is not set (PW in .env.roku.local)"
for tool in jq ffmpeg ffprobe xmllint zip; do
    command -v "$tool" >/dev/null || die "$tool is not installed"
done

ECP="http://$ROKU_HOST:8060"
API="${SCREENSHOTS_SERVER%/}/api/v2"
OUT=screenshots/tv
SPRITE_MS=168000
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/rabbit-ears-roku/screenshots"
work="$(mktemp -d)"
chmod 700 "$work"

# device <curl args>: one request to the Roku's developer web server; the
# password goes through a pipe, never the command line.
device() {
    curl --silent --show-error --fail --digest --max-time 300 \
        --config <(printf 'user = %s\n' "$(quote "rokudev:$ROKU_PASSWORD")") "$@"
}

# api <who> <method> <path> [json]: the demo API as maya or theo; the token
# is read from a header file, never the command line.
api() {
    local who="$1" method="$2" path="$3"
    local args=(--silent --show-error --fail-with-body --max-time 60 -X "$method" -H "@$work/$who.auth")
    [ $# -lt 4 ] || args+=(-H 'Content-Type: application/json' --data-binary "$4")
    curl "${args[@]}" "$API$path"
}

# sign_in <who> <email> <password>: reuses the token a run before kept for
# this server and email while the server still takes it, since signing out
# revokes a token but leaves its device on the server.
sign_in() {
    local kept
    kept="$STATE/$(printf '%s %s' "$API" "$2" | shasum | cut -c 1-16).json"
    if [ -f "$kept" ]; then
        printf 'Authorization: Bearer %s\n' "$(jq -r .token "$kept")" > "$work/$1.auth"
        if api "$1" GET /me > "$work/me.json" 2>/dev/null; then
            jq --slurpfile me "$work/me.json" '.me = $me[0]' "$kept" > "$work/$1.json"
            return
        fi
    fi
    jq -n --arg e "$2" --arg p "$3" '{email: $e, password: $p, deviceName: "Screenshots", platform: "web"}' > "$work/body"
    curl --silent --show-error --fail-with-body --max-time 60 -H 'Content-Type: application/json' \
        --data-binary "@$work/body" "$API/auth/sign-in" > "$work/$1.json" || die "$1 cannot sign in to $API"
    rm -f "$work/body"
    printf 'Authorization: Bearer %s\n' "$(jq -r .token "$work/$1.json")" > "$work/$1.auth"
    (umask 077 && mkdir -p "$STATE" && cp "$work/$1.json" "$kept")
}

opened=""
cleanup() {
    set +e
    [ -z "$opened" ] || api theo DELETE "/watch-together/$opened?scope=everyone" >/dev/null 2>&1
    [ -z "${maya_profile:-}" ] || set_sprite >/dev/null 2>&1
    rm -rf "$work"
}
trap cleanup EXIT

key() {
    local k
    for k in "$@"; do
        curl --silent --max-time 5 -d '' "$ECP/keypress/$k" >/dev/null
        sleep "${KEY_GAP:-0.6}"
    done
}

ui() { curl --silent --show-error --max-time 30 "$ECP/query/app-ui" > "$work/ui.xml"; }

# xp <xpath>: the XPath's string value in the last ui().
xp() { xmllint --xpath "$1" "$work/ui.xml" 2>/dev/null || true; }

VISIBLE='not(ancestor-or-self::*[@visible="false"])'

# shown <text>: whether a visible Label reads text.
shown() { [ "$(xp "count(//Label[$VISIBLE][@text=\"$1\"])")" != 0 ]; }

# wait_for <seconds> <text>...: until every text is shown.
wait_for() {
    local seconds="$1" t ok
    shift
    for ((i = 0; i < seconds * 2; i++)); do
        ui
        ok=1
        for t in "$@"; do shown "$t" || { ok=0; break; }; done
        [ $ok = 1 ] && return 0
        sleep 0.5
    done
    die "waited ${seconds}s for: $*"
}

# wait_xp <seconds> <xpath>: until the xpath is true.
wait_xp() {
    for ((i = 0; i < $1 * 2; i++)); do
        ui
        [ "$(xp "boolean($2)")" = true ] && return 0
        sleep 0.5
    done
    die "waited $1s for $2"
}

# focus_until <key> <tries> <xpath>: presses key until the xpath is true.
focus_until() {
    local k="$1" tries="$2" test="$3"
    for ((i = 0; i <= tries; i++)); do
        ui
        [ "$(xp "boolean($test)")" = true ] && return 0
        [ $i = "$tries" ] || key "$k"
    done
    die "no focus on $test after $tries presses of $k"
}

# The node with focus: the end of the chain of focused nodes from the scene.
# Lists keep focused="true" on the item each would return to, off the chain.
FOCUSED='//MainScene//*[@focused="true"][not(ancestor::*[ancestor-or-self::MainScene][not(@focused="true")])][not(*[@focused="true"])]'

player_state() { curl --silent --max-time 5 "$ECP/query/media-player"; }

set_sprite() {
    api maya PUT "/profiles/$maya_profile/watch-state/$sprite" \
        "{\"watched\": false, \"positionMs\": $SPRITE_MS, \"editionId\": \"$sprite_edition\"}" >/dev/null
}

open_details() {
    curl --silent --max-time 5 -d '' "$ECP/input?contentId=$sprite&mediaType=series" >/dev/null
    wait_for 20 "Sprite Fright (2021)"
}

# restart: quits the app, launches it, and picks the first profile.
restart() {
    key Home
    sleep 2
    curl --silent --max-time 5 -d '' "$ECP/launch/dev" >/dev/null
    wait_for 30 "Who's watching?" Maya
    choose_maya
}

choose_maya() {
    [ "$(xp "boolean($FOCUSED/following-sibling::Label[1][@text='Maya'])")" = true ] ||
        die "Who's watching does not start on Maya"
    key Select
    wait_for 30 "Continue watching" "Sprite Fright"
}

# to_bar: Up until the tab bar has focus, which no page view keeps.
to_bar() { focus_until Up 8 "//TabsView/RenderableNode[2][@focused='true']"; }

# open_tab <xpath> <chip>: the tab whose page the xpath finds, on its chip
# (Albums, Stations), whichever chip the app last kept; focus ends on the
# chip, or on the first tile when the chip has any.
open_tab() {
    to_bar
    focus_until Right 6 "$1"
    key Down
    ui
    [ "$(xp "boolean(${FOCUSED}[self::Label])")" = true ] || key Up
    focus_until Left 6 "${FOCUSED}[self::Label][@text='Albums' or @text='Movies']"
    focus_until Right 6 "${FOCUSED}[self::Label][@text='$2']"
    key Select
    sleep 2
}

# shot <name> [frame.png] -- <text>...: checks the screen and writes
# screenshots/tv/<name>.png at 1920x1080, the size the Roku store takes, with
# frame.png under a video plane.
shot() {
    local name="$1" frame="" raw="$work/$1.jpg" path
    shift
    if [ "$1" != -- ]; then frame="$1"; shift; fi
    shift
    wait_for 20 "$@"
    # Others use the demo account at once; a Watch together one of them
    # opens shows a banner until it ends.
    wait_xp 120 "not(//Label[$VISIBLE][contains(@text, 'started a Watch Together')])"
    for ((i = 0; i < 40; i++)); do
        ui
        [ "$(xp "count(//Poster[$VISIBLE][starts-with(@uri,'http')][@loadStatus!='3'])")" = 0 ] && break
        sleep 0.5
    done
    [ "$(xp "count(//Poster[$VISIBLE][starts-with(@uri,'http')][@loadStatus!='3'])")" = 0 ] || die "$name: artwork still loading"
    for bad in "Something went wrong." "Try again" "Retry"; do
        ! shown "$bad" || die "$name shows \"$bad\""
    done
    [ "$(xp "count(//StandardKeyboardDialog|//StandardMessageDialog|//BusySpinner[$VISIBLE])")" = 0 ] ||
        die "$name shows a dialog or a spinner"
    path="$(device -F mysubmit=Screenshot -F archive= -F passwd= "http://$ROKU_HOST/plugin_inspect" |
        grep -oE 'pkgs/dev\.(jpg|png)\?time=[0-9]+' | head -n 1)" || true
    [ -n "$path" ] || die "$name: the Roku gave no screenshot"
    device --output "$raw" "http://$ROKU_HOST/$path"
    if [ -n "$frame" ]; then
        composite "$raw" "$frame" "$OUT/$name.png"
    else
        ffmpeg -loglevel error -y -i "$raw" -vf scale=1920:1080:flags=lanczos -frames:v 1 "$OUT/$name.png"
    fi
    [ "$(ffprobe -v error -select_streams v -show_entries stream=width,height -of csv=p=0 "$OUT/$name.png")" = 1920,1080 ] ||
        die "$OUT/$name.png is not 1920x1080"
    echo "wrote $OUT/$name.png"
}

# composite <shot> <frame> <out>: the Roku captures video as black, so the
# frame goes under the shot, dimmed by the controls' top scrim and bottom
# fade, and only where the shot is near black, which is no control.
composite() {
    local controls="//Poster[@uri='pkg:/images/fade.png'][@translation]/.." scrim fade sy sh sa fy fh
    ui
    scrim="$(xp "string($controls/Rectangle[1]/@bounds)")"
    sa="$(xp "string($controls/Rectangle[1]/@color)")"
    fade="$(xp "string($controls/Poster[@uri='pkg:/images/fade.png']/@bounds)")"
    [ -n "$scrim" ] && [ -n "$fade" ] || die "the player shows no controls"
    sy="$(echo "$scrim" | tr -d '{} ' | cut -d, -f2)"
    sh="$(echo "$scrim" | tr -d '{} ' | cut -d, -f4)"
    sa="$((16#${sa: -2}))"
    fy="$(echo "$fade" | tr -d '{} ' | cut -d, -f2)"
    fh="$(echo "$fade" | tr -d '{} ' | cut -d, -f4)"
    ffmpeg -loglevel error -y -i "$1" -i "$2" -i build/images/fade.png -filter_complex \
        "[1]scale=1920:-2,pad=1920:1080:0:(oh-ih)/2,format=gbrp[v];
         [2]format=rgba,scale=1920:${fh},format=rgba,extractplanes=a,negate,pad=1920:1080:0:${fy}:color=white,
            drawbox=x=0:y=${sy}:w=1920:h=${sh}:color=black@$(awk "BEGIN {print $sa / 255}"):t=fill,format=gbrp[keep];
         [v][keep]blend=all_mode=multiply[dimmed];
         [0]split[s0][s1];
         [s0]format=gray,lut=y='255*(1-clip((val-4)/30\,0\,1))',format=gbrp[under];
         [dimmed][under]blend=all_mode=multiply[video];
         [s1]format=gbrp[ui];
         [ui][video]blend=all_mode=addition,scale=1920:1080:flags=lanczos,format=rgb24" \
        -frames:v 1 "$3"
}

# frame_at <ms> <out>: the Sprite Fright frame at ms, from the server's stream.
frame_at() {
    local body session
    body="$(jq -n --arg p "$maya_profile" --arg i "$sprite" --argjson at "$1" '{profileId: $p, itemId: $i, positionMs: $at,
        snapshot: {decoder: {protocols: ["http", "hls"], containers: ["mp4", "mov", "mpegts"],
            videoCodecs: [{codec: "h264", hardware: true, maxWidth: 1920, maxHeight: 1080, maxFrameRate: 60, maxBitDepth: 8}],
            audioCodecs: ["aac"], subtitleFormats: []},
            display: {width: 1920, height: 1080, refreshRate: 60, hdrFormats: []},
            audioRoute: {channels: 2, passthroughCodecs: []},
            network: {discoveredLocally: false, metered: false, lowData: false, vpn: false, auto: true}}}')"
    session="$(api maya POST /playback/sessions "$body")"
    ffmpeg -loglevel error -y -headers "$(cat "$work/maya.auth")"$'\r\n' -ss "$(awk "BEGIN {print $1 / 1000}")" \
        -i "${SCREENSHOTS_SERVER%/}$(echo "$session" | jq -r .streamUrl)" -frames:v 1 "$2" </dev/null
    api maya DELETE "/playback/sessions/$(echo "$session" | jq -r .sessionId)" >/dev/null
}

sign_in maya "$SCREENSHOTS_EMAIL" "$SCREENSHOTS_PASSWORD"
sign_in theo "$SCREENSHOTS_GUEST_EMAIL" "$SCREENSHOTS_GUEST_PASSWORD"
maya_profile="$(jq -r .me.activeProfileId "$work/maya.json")"
sprite="$(api maya GET "/search?q=Sprite%20Fright" | jq -r '[.movies[] | select(.parsedTitle == "Sprite Fright")][0].id // empty')"
[ -n "$sprite" ] || die "no movie Sprite Fright on $API"
sprite_edition="$(api maya GET "/items/$sprite" | jq -r '[.editions[] | select(.isDefault)][0].id')"

make --no-print-directory build
rm -rf build/screenshots build/screenshots.zip
mkdir -p build/screenshots "$OUT"
cp build/rabbit-ears.zip build/screenshots.zip
{ cat build/manifest; echo registry_section=RabbitEarsScreenshots; } > build/screenshots/manifest
(cd build/screenshots && zip -q ../screenshots.zip manifest)
grep -qE 'Install Success|Identical to previous version' <<<"$(device -F mysubmit=Install -F "archive=@build/screenshots.zip" "http://$ROKU_HOST/plugin_install")" ||
    die "the Roku refused the package"
curl --silent --max-time 5 -d '' "$ECP/launch/dev" >/dev/null

# A first launch signs in by a TV link that the API approves.
for ((i = 0; i < 60; i++)); do
    ui
    shown "Who's watching?" && break
    if shown "Enter an address"; then
        focus_until Down 3 "$FOCUSED/Label[@text='Enter an address']"
        key Select
        sleep 1
        # shellcheck disable=SC2046 # one key per word
        KEY_GAP=0.08 key $(printf 'Backspace %.0s' {1..80})
        host="${SCREENSHOTS_SERVER#*://}"
        # shellcheck disable=SC2046 # one key per character
        KEY_GAP=0.1 key $(printf '%s' "${host%/}" | fold -w 1 | sed 's/^/Lit_/')
        focus_until Down 5 "//StdDlgButton[@focused='true']//Label[@text='OK']"
        key Select
        wait_for 30 "Enter this code"
        code="$(grep -oE 'text="[^"]*"' "$work/ui.xml" | sed 's/^text="//; s/"$//' | grep -A 3 -x 'Enter this code' | sed -n '2p;4p' | paste -sd - -)"
        api maya POST "/link/$code/approve" >/dev/null
        wait_for 30 "Who's watching?"
        break
    fi
    sleep 1
done
wait_for 30 "Who's watching?" Maya Theo Ivy Leo
shot 05-whos-watching -- "Who's watching?" Maya Theo Ivy Leo "This TV is in Maya’s household."

set_sprite
# The occasion row's headline rotates; Home shows the one the API gives.
occasion="$(api maya GET "/profiles/$maya_profile/home?date=$(date +%F)" | jq -r '[.rows[] | select(.kind == "occasion") | .occasion.headline // .occasion.name][0] // empty')"
[ -n "$occasion" ] || die "Maya's Home has no occasion row"
choose_maya
focus_until Down 8 "${FOCUSED}[self::RowListItem]/Label[@text=\"$occasion\"]"
shot 01-home -- "Continue watching" "Sprite Fright" "8m left" "$occasion"

# Resume starts at the keyframe before 2:48; pause once past it.
set_sprite
restart
open_details
focus_until Left 4 "${FOCUSED}[@name='play']"
key Select
at=0
for ((i = 0; i < 200; i++)); do
    state="$(player_state)"
    at="$(echo "$state" | sed -n 's/.*<position>\([0-9]*\) ms.*/\1/p')"
    if grep -q 'state="play"' <<<"$state" && [ "${at:-0}" -ge $((SPRITE_MS + 100)) ]; then
        key Play
        break
    fi
    sleep 0.2
done
sleep 1
at="$(player_state | sed -n 's/.*<position>\([0-9]*\) ms.*/\1/p')"
grep -q 'state="pause"' <<<"$(player_state)" || die "the player did not pause"
frame_at "$at" "$work/frame.png"
shot 03-player "$work/frame.png" -- "Sprite Fright" Paused 2:48

restart
open_tab "//TabsView/RenderableNode/MediaView[$VISIBLE]" Albums
key Down
focus_until Right 10 "${FOCUSED}[self::TileItem]//Label[@text='Best of 2014']"
key Select
wait_for 20 "Monkeys Spinning Monkeys"
focus_until Up 2 "${FOCUSED}[self::Button]/Label[@text='Play']"
key Select
sleep 3
focus_until Up 3 "${FOCUSED}[ancestor-or-self::NowChip]"
key Select
shot 04-now-playing -- "Monkeys Spinning Monkeys" "Kevin MacLeod" "Best of 2014"

restart
open_tab "//TabsView/RenderableNode/GridView[$VISIBLE]//Label[@text='Movies']" Stations
wait_xp 20 "//GridView[$VISIBLE]//Label[contains(@text, ' stations')]"
stations="$(xp "string(//GridView[$VISIBLE]//Label[contains(@text, ' stations')]/@text)")"
on_now="$(xp "count(//GridView[$VISIBLE]//Label[starts-with(@text, 'On now: ')])")"
[ -n "$stations" ] && [ "${stations%% *}" = "$on_now" ] || die "Stations: $stations, $on_now on now"
shot 06-stations -- "$stations"

set_sprite
open_details
focus_until Right 4 "${FOCUSED}[@name='more']"
key Select
focus_until Down 8 "${FOCUSED}[ancestor::OptionMenu]/Label[@text='Watch Together']"
key Select
wait_for 20 "Watch Together · 1 here"
opened="$(api theo GET "/watch-together?itemId=$sprite" | jq -r --arg m "$maya_profile" \
    '[.items[] | select(.status == "waiting" and any(.members[]; .accountId == $m and .platform == "roku"))] | max_by(.id) | .id // empty')"
[ -n "$opened" ] || die "Theo finds no Watch Together from this Roku"
api theo POST "/watch-together/$opened/join" >/dev/null
focus_until Left 4 "${FOCUSED}[@name='play']"
shot 07-watch-together -- "Watch Together · 2 here" You Theo "Play together"
api theo DELETE "/watch-together/$opened?scope=everyone" >/dev/null
opened=""

set_sprite
restart
grep -q 'state="close"' <<<"$(player_state)" || die "something still plays"
