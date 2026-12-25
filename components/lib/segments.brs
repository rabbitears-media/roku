' Skip Intro and Skip Credits: what the player does while the playhead is in
' a file's MediaSegment, by the profile's introSkip and creditsSkip, as
' MediaSegment's description has every player do it.

' The Skip control's text for a segment's kind.
function segmentsLabel(kind as string) as string
    if kind = "credits" then return "Skip Credits"
    return "Skip Intro"
end function

' The profile's mode for kind, button, auto or off: button for a profile
' that never chose, as a server before Skip Intro answers, or none.
function segmentsMode(profile as dynamic, kind as string) as string
    mode = invalid
    if profile <> invalid and kind = "intro" then mode = profile.introSkip
    if profile <> invalid and kind = "credits" then mode = profile.creditsSkip
    if mode = invalid then return "button"
    return mode
end function

' The segment at ms: at or past its start and before its end, or the file's
' durationMs when that comes first; durationMs is 0 while unknown. invalid
' in none.
function segmentsAt(segments as object, ms as dynamic, durationMs = 0 as dynamic) as dynamic
    for each s in segments
        ends = s.endMs
        if durationMs > 0 and durationMs < ends then ends = durationMs
        if ms >= s.startMs and ms < ends then return s
    end for
    return invalid
end function

' Where skipping s seeks, in ms: its end, except credits that end within 5 s
' of the file's end, which seek to the end so playback ends and Up next
' follows; in a Watch together 1 s short of it, since a seek to the very end
' ends this player before the others follow. durationMs is 0 while unknown.
function segmentsSkipTo(s as object, durationMs as dynamic, together as boolean) as dynamic
    if s.kind <> "credits" or durationMs <= 0 or durationMs - s.endMs > 5000 then return s.endMs
    if together then return durationMs - 1000
    return durationMs
end function

' One playback's skips: the file's segments, none for a station, and done,
' the ids of those auto has skipped or a seek of the viewer's landed in,
' which auto leaves to the viewer.
function segmentsPlayback(segments as dynamic) as object
    if segments = invalid then segments = []
    return { segments: segments, done: {} }
end function

' The viewer moved the playhead to ms.
sub segmentsSeeked(p as object, ms as dynamic)
    s = segmentsAt(p.segments, ms)
    if s <> invalid then p.done[s.id] = true
end sub

' At ms as it plays, by profile's modes: { show }, the segment whose Skip
' control shows, { skip }, the one to skip now, or neither. Auto skips each
' segment once, and in a Watch together shows its control instead, since
' one member's setting must not move everyone unasked.
function segmentsStep(p as object, ms as dynamic, durationMs as dynamic, profile as dynamic, together as boolean) as object
    s = segmentsAt(p.segments, ms, durationMs)
    if s = invalid then return {}
    mode = segmentsMode(profile, s.kind)
    if mode = "off" then return {}
    if mode = "auto" and p.done[s.id] = invalid
        p.done[s.id] = true
        if not together then return { skip: s }
    end if
    return { show: s }
end function

' The Intros or Credits setting's list for kind: its Skip control, Skip
' automatically and Off, each with the mode it saves, the profile's checked.
function segmentsOptions(kind as string, profile as dynamic) as object
    mode = segmentsMode(profile, kind)
    rows = []
    for each o in [["button", "Show " + segmentsLabel(kind)], ["auto", "Skip automatically"], ["off", "Off"]]
        rows.Push({ label: o[1], mode: o[0], checked: o[0] = mode, disabled: false })
    end for
    return rows
end function
