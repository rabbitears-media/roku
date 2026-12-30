' Preferences' Troubleshooting page: what this Roku can say of itself, as
' rows of OptionMenu, and the three ways to start over.

' Bytes as 0 B, 812 KB or 1.4 MB, to a tenth of a megabyte.
function troubleBytes(n as dynamic) as string
    if n < 1024 then return n.ToStr() + " B"
    if n < 1048576 then return Int(n / 1024).ToStr() + " KB"
    tenths = Int(n * 10 / 1048576)
    return (tenths \ 10).ToStr() + "." + (tenths mod 10).ToStr() + " MB"
end function

' An RFC 3339 time as 2026-12-12 15:04 UTC.
function troubleWhen(at as string) as string
    return Left(at, 10) + " " + Mid(at, 12, 5) + " UTC"
end function

' The last 10 errors this device reported, kept in memory: list with e,
' { context, message }, on the end.
function troubleKeep(list as object, e as object, at as string) as object
    out = []
    out.Append(list)
    out.Push({ at: at, context: e.context, message: e.message })
    while out.Count() > 10
        out.Shift()
    end while
    return out
end function

' Each codec the decoder takes, with its ceiling and HDR formats.
function troubleVideo(snapshot as object) as string
    parts = []
    for each v in snapshot.decoder.videoCodecs
        text = v.codec + " " + v.maxHeight.ToStr() + "p" + v.maxFrameRate.ToStr()
        if v.hdrFormats.Count() > 0 then text = text + " " + v.hdrFormats.Join("/")
        parts.Push(text)
    end for
    if parts.Count() = 0 then return "None"
    return parts.Join(", ")
end function

function troubleDisplay(snapshot as object) as string
    d = snapshot.display
    text = d.width.ToStr() + "x" + d.height.ToStr() + " at " + d.refreshRate.ToStr() + " Hz"
    if d.hdrFormats.Count() > 0 then text = text + ", " + d.hdrFormats.Join("/")
    return text
end function

function troubleAudio(snapshot as object) as string
    audio = snapshot.audioRoute
    text = audio.channels.ToStr() + " channels"
    if audio.passthroughCodecs.Count() > 0 then text = text + ", passes through " + audio.passthroughCodecs.Join("/")
    return text
end function

function troubleRow(label as string, value as string, detail = "" as string) as object
    row = { key: "detail", label: label, tone: "sub", checked: false, disabled: false }
    if value <> "" then row.verdict = value
    if detail <> "" then row.detail = detail
    return row
end function

' The read-only rows. d is { version, server, serverName, serverVersion,
' apiVersion, deviceName, deviceId, household, profile, pending, home,
' connection, snapshot, errors }; a blank one leaves its row out or says
' Unknown.
function troubleDetails(d as object) as object
    serverVersion = d.serverVersion
    if serverVersion = "" then serverVersion = "Unknown"
    rows = [
        troubleRow("App version", d.version)
        troubleRow("Server", d.serverName, d.server)
        troubleRow("Server version", serverVersion)
        troubleRow("API version", d.apiVersion)
        troubleRow("Device", d.deviceName, d.deviceId)
    ]
    if d.household <> "" then rows.Push(troubleRow("Household", d.household))
    rows.Push(troubleRow("Profile", d.profile))
    pending = "None"
    if d.pending > 0 then pending = formatCountOf(d.pending, "change")
    rows.Push(troubleRow("Changes waiting for the server", pending))
    network = "Away"
    if d.home then network = "Home network"
    if d.connection <> "" then network = network + ", " + d.connection
    rows.Push(troubleRow("Network", network))
    rows.Push(troubleRow("Video", troubleVideo(d.snapshot)))
    rows.Push(troubleRow("Display", troubleDisplay(d.snapshot)))
    rows.Push(troubleRow("Audio", troubleAudio(d.snapshot)))
    if d.errors.Count() = 0
        rows.Push(troubleRow("Recent errors", "None"))
    else
        rows.Push(troubleRow("Recent errors", d.errors.Count().ToStr()))
        for i = d.errors.Count() - 1 to 0 step -1
            e = d.errors[i]
            rows.Push(troubleRow(Left(apiText(e.message), 100), "", troubleWhen(e.at) + " · " + e.context))
        end for
    end if
    return rows
end function

' The page as plain text: each row on a line, then the capability snapshot
' whole.
function troubleText(rows as object, snapshot as object) as string
    lines = []
    for each r in rows
        line = r.label
        if r.verdict <> invalid then line = line + ": " + r.verdict
        if r.detail <> invalid then line = line + " (" + r.detail + ")"
        lines.Push(line)
    end for
    lines.Push("Capabilities: " + FormatJson(apiSpelled(snapshot)))
    return lines.Join(Chr(10))
end function

' What the server's log takes of the page: one error entry at level
' troubleshooting, the text cut to the 4000 characters the server keeps.
function troubleReport(text as string) as object
    return { context: "troubleshooting", message: "Troubleshooting details", detail: Left(text, 4000), level: "troubleshooting" }
end function

' Send to server log's reportClientErrors body: the page's text, as
' troubleText gives it, in troubleReport's entry; app, os and at as
' reportBody takes them.
function troubleBody(rows as object, snapshot as object, app as string, os as object, at as string) as object
    return reportBody(app, os, troubleReport(troubleText(rows, snapshot)), at)
end function

' Whether Reset tells the server before the device forgets itself: only
' once its health answered; online is invalid until then.
function troubleSignsOut(online as dynamic) as boolean
    return online = true
end function

' The action and danger rows. d is { online, library, art, notes, kid }:
' online is invalid until the server has answered, library and art are
' bytes kept, invalid until measured, notes says, by row key, what its
' action last did as { text, error }, in place of the row's detail, and a
' kid gets no danger.
function troubleActions(d as object) as object
    kept = "Measuring"
    wiped = "Everything kept"
    if d.library <> invalid
        kept = "Library " + troubleBytes(d.library) + " and artwork " + troubleBytes(d.art)
        wiped = kept
    end if
    clear = { key: "cache", label: "Clear cached data", labelTone: "bad", detail: kept, checked: false, disabled: false }
    if d.online = invalid
        clear.detail = "Checking your server"
        clear.disabled = true
    else if not d.online
        clear.detail = "Needs a connection to your server"
        clear.disabled = true
    end if
    rows = [
        { key: "send", label: "Send to server log", detail: "Sends this page to your server's log for an admin to read.", checked: false, disabled: false, rule: true, under: "Danger" }
        clear
        { key: "reset", label: "Reset", labelTone: "bad", callout: "Nuke everything; the factory reset button.", detail: wiped + " and every preference, then signs out", checked: false, disabled: false }
    ]
    if d.kid = true
        rows = [rows[0]]
        rows[0].Delete("rule")
        rows[0].Delete("under")
    end if
    for each row in rows
        note = d.notes[row.key]
        if note <> invalid
            row.detail = note.text
            if note.error then row.detailTone = "accent"
        end if
    end for
    return rows
end function

' What roDeviceInfo's connection type says, as Wi-Fi or Ethernet.
function troubleConnection(kind as string) as string
    kind = LCase(kind)
    if Instr(1, kind, "wifi") > 0 then return "Wi-Fi"
    if Instr(1, kind, "wired") > 0 then return "Ethernet"
    return ""
end function

' The page's rows: the details, then the actions and dangers under their
' captions.
function troubleRows(details as object, actions as object) as object
    rows = []
    rows.Append(details)
    rows.Peek().under = "Actions"
    rows.Append(actions)
    return rows
end function

' A danger row's confirmation: { title, message, button }; pending is the
' queue's count, whose loss the message names.
function troubleConfirm(key as string, pending as integer) as object
    if key = "cache"
        c = { title: "Clear cached data?", message: ["This removes what this Roku kept from your server and loads it again. You stay signed in, and your preferences stay."], button: "Clear" }
    else
        c = { title: "Reset this Roku?", message: ["This removes everything Rabbit Ears keeps on this Roku, preferences included, and signs out."], button: "Reset" }
    end if
    if pending = 1 then c.message.Push("1 change made here hasn't reached your server and will be lost.")
    if pending > 1 then c.message.Push(pending.ToStr() + " changes made here haven't reached your server and will be lost.")
    return c
end function
