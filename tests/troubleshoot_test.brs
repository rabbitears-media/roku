function troubleSnapshot() as object
    return {
        decoder: { videoCodecs: [{ codec: "h264", maxHeight: 1080, maxFrameRate: 60, hdrFormats: [] }, { codec: "hevc", maxHeight: 2160, maxFrameRate: 30, hdrFormats: ["hdr10", "dolby_vision"] }] }
        display: { width: 3840, height: 2160, refreshRate: 60, hdrFormats: ["hdr10"] }
        audioRoute: { channels: 6, passthroughCodecs: ["ac3", "eac3"] }
        network: { discoveredLocally: true }
    }
end function

function troubleFacts() as object
    return { version: "1.0.250", server: "media.example.com", serverName: "Jo's server", serverVersion: "0.49.0", apiVersion: "0.49.0", deviceName: "Living Room", deviceId: uid(5), household: "Jo's household", profile: "Jo", pending: 0, home: true, connection: "Wi-Fi", snapshot: troubleSnapshot(), errors: [] }
end function

sub testBytesToTheNearestUnit()
    assertEqual([troubleBytes(0), troubleBytes(1023), troubleBytes(1024), troubleBytes(832000)], ["0 B", "1023 B", "1 KB", "812 KB"])
    assertEqual([troubleBytes(1048576), troubleBytes(1468006), troubleBytes(16 * 1048576)], ["1.0 MB", "1.4 MB", "16.0 MB"])
end sub

sub testTheLastTenErrorsAreKeptOldestFirst()
    list = []
    for i = 1 to 12
        list = troubleKeep(list, { context: "c" + i.ToStr(), message: "m" + i.ToStr() }, "2026-12-12T15:04:05Z")
    end for
    assertEqual(list.Count(), 10)
    assertEqual([list[0].context, list[9].message, list[9].at], ["c3", "m12", "2026-12-12T15:04:05Z"])
end sub

sub testTheDetailsNameTheDeviceServerAndCapabilities()
    rows = troubleDetails(troubleFacts())
    labels = []
    for each r in rows
        labels.Push(r.label)
    end for
    assertEqual(labels, ["App version", "Server", "Server version", "API version", "Device", "Household", "Profile", "Changes waiting for the server", "Network", "Video", "Display", "Audio", "Recent errors"])
    assertEqual([rows[1].verdict, rows[1].detail, rows[4].verdict, rows[4].detail], ["Jo's server", "media.example.com", "Living Room", uid(5)])
    assertEqual([rows[7].verdict, rows[8].verdict], ["None", "Home network, Wi-Fi"])
    assertEqual(rows[9].verdict, "h264 1080p60, hevc 2160p30 hdr10/dolby_vision")
    assertEqual(rows[10].verdict, "3840x2160 at 60 Hz, hdr10")
    assertEqual(rows[11].verdict, "6 channels, passes through ac3/eac3")
    assertEqual(rows[12].verdict, "None")
end sub

sub testWhatIsUnknownOrAbsentIsSaidOrLeftOut()
    d = troubleFacts()
    d.serverVersion = ""
    d.household = ""
    d.home = false
    d.connection = ""
    d.pending = 3
    rows = troubleDetails(d)
    assertEqual([rows[2].verdict, rows[5].label, rows[6].verdict, rows[7].verdict], ["Unknown", "Profile", "3 changes", "Away"])
end sub

sub testRecentErrorsListNewestFirstWithWhenAndWhere()
    d = troubleFacts()
    d.errors = troubleKeep(troubleKeep([], { context: "getItem", message: "first" }, "2026-12-12T15:04:05.000"), { context: "listItems", message: "second" }, "2026-12-12T16:30:00.000")
    rows = troubleDetails(d)
    assertEqual([rows[12].label, rows[12].verdict], ["Recent errors", "2"])
    assertEqual([rows[13].label, rows[13].detail, rows[14].label, rows[14].detail], ["second", "2026-12-12 16:30 UTC · listItems", "first", "2026-12-12 15:04 UTC · getItem"])
end sub

sub testTheTextHasEachRowThenTheWholeSnapshot()
    rows = troubleDetails(troubleFacts())
    text = troubleText(rows, troubleSnapshot())
    lines = text.Split(Chr(10))
    assertEqual([lines[0], lines[1], lines[4]], ["App version: 1.0.250", "Server: Jo's server (media.example.com)", "Device: Living Room (" + uid(5) + ")"])
    assertEqual(Left(lines.Peek(), 14), "Capabilities: ")
    assertTrue(Instr(1, lines.Peek(), Chr(34) + "audioRoute" + Chr(34)) > 0, "spelled as the spec spells it")
    assertTrue(Instr(1, lines.Peek(), Chr(34) + "dolby_vision" + Chr(34)) > 0, "every codec's formats")
end sub

sub testTheReportIsOneTroubleshootingEntryCutTo4000()
    r = troubleReport(string(5000, "x"))
    assertEqual([r.level, r.context, r.message, Len(r.detail)], ["troubleshooting", "troubleshooting", "Troubleshooting details", 4000])
end sub

sub testSendToServerLogSendsThePageAsOneTroubleshootingEntry()
    rows = troubleDetails(troubleFacts())
    body = troubleBody(rows, troubleSnapshot(), "1.0.250", { major: "14", minor: "1", revision: "4", build: "4129" }, "2026-12-12T15:04:05Z")
    assertEqual([body.appVersion, body.osVersion, body.entries.Count()], ["1.0.250", "Roku OS 14.1.4", 1])
    e = body.entries[0]
    assertEqual([e.at, e.level, e.context, e.message], ["2026-12-12T15:04:05Z", "troubleshooting", "troubleshooting", "Troubleshooting details"])
    assertEqual(e.detail, troubleText(rows, troubleSnapshot()), "the page as text")
end sub

sub testResetTellsTheServerOnlyOnceItAnswered()
    assertEqual(troubleSignsOut(true), true)
    assertEqual(troubleSignsOut(false), false, "unreachable")
    assertEqual(troubleSignsOut(invalid), false, "not yet answered")
end sub

sub testCachedDataCanBeClearedOnlyWithTheServerReachable()
    d = { online: true, library: 832000, art: 1468006, notes: {} }
    rows = troubleActions(d)
    assertEqual([rows[0].key, rows[1].key, rows[2].key], ["send", "cache", "reset"])
    assertEqual([rows[1].disabled, rows[1].detail], [false, "Library 812 KB and artwork 1.4 MB"])
    d.online = false
    rows = troubleActions(d)
    assertEqual([rows[1].disabled, rows[1].detail], [true, "Needs a connection to your server"])
    assertEqual(rows[2].disabled, false, "Reset works offline")
    d.online = invalid
    assertEqual(troubleActions(d)[1].disabled, true, "not before the server answers")
end sub

sub testTheBytesKeptReadMeasuringUntilMeasured()
    rows = troubleActions({ online: true, library: invalid, art: invalid, notes: {} })
    assertEqual([rows[1].disabled, rows[1].detail], [false, "Measuring"])
    assertEqual(rows[2].detail, "Everything kept and every preference, then signs out")
    assertEqual(troubleActions({ online: false, notes: {} })[1].detail, "Needs a connection to your server", "the server's reach first")
end sub

sub testResetIsCalledOutAsTheFactoryReset()
    rows = troubleActions({ online: true, library: 0, art: 0, notes: { reset: { text: "Failed.", error: true } } })
    assertEqual([rows[2].callout, rows[2].detail], ["Nuke everything; the factory reset button.", "Failed."])
    assertEqual(rows[1].callout, invalid, "only Reset")
end sub

sub testAnActionsNoteTakesThePlaceOfItsDetail()
    d = { online: true, library: 0, art: 0, notes: { send: { text: "Sent to your server", error: false } } }
    row = troubleActions(d)[0]
    assertEqual([row.detail, row.DoesExist("detailTone")], ["Sent to your server", false])
    d.notes = { send: { text: "Too many attempts. Try again in 7 minutes.", error: true }, cache: { text: "Can't reach the server.", error: true } }
    rows = troubleActions(d)
    assertEqual([rows[0].detail, rows[0].detailTone, rows[1].detail, rows[2].detail], ["Too many attempts. Try again in 7 minutes.", "accent", "Can't reach the server.", "Library 0 B and artwork 0 B and every preference, then signs out"])
end sub

sub testTheConnectionIsNamedForThePerson()
    assertEqual([troubleConnection("WiFiConnection"), troubleConnection("WiredConnection"), troubleConnection("")], ["Wi-Fi", "Ethernet", ""])
end sub

sub testTheRowsPutActionsAndDangerUnderTheirCaptions()
    rows = troubleRows(troubleDetails(troubleFacts()), troubleActions({ online: true, library: 0, art: 0, notes: {} }))
    captions = []
    for each r in rows
        if r.under <> invalid then captions.Push(r.label + ">" + r.under)
    end for
    assertEqual(captions, ["Recent errors>Actions", "Send to server log>Danger"])
end sub

sub testTheDangersAreRedAndSitBelowARule()
    rows = troubleActions({ online: true, library: 0, art: 0, notes: {} })
    assertEqual([rows[0].labelTone, rows[1].labelTone, rows[2].labelTone], [invalid, "bad", "bad"], "only Clear cached data and Reset are red")
    assertEqual([rows[0].rule, rows[1].rule, rows[2].rule], [true, invalid, invalid], "a rule closes the safe rows, above the Danger caption")
    assertEqual(rows[0].under, "Danger")
end sub

sub testEachDangerConfirmsAndNamesWhatItWouldDrop()
    c = troubleConfirm("cache", 0)
    assertEqual([c.title, c.button, c.message.Count()], ["Clear cached data?", "Clear", 1])
    c = troubleConfirm("reset", 1)
    assertEqual([c.title, c.button], ["Reset this Roku?", "Reset"])
    assertEqual(c.message[1], "1 change made here hasn't reached your server and will be lost.")
    assertEqual(troubleConfirm("cache", 3).message[1], "3 changes made here haven't reached your server and will be lost.")
end sub

sub testAKidsTroubleshootingHasNoDangers()
    rows = troubleActions({ online: true, library: 0, art: 0, notes: {}, kid: true })
    assertEqual(rows.Count(), 1, "neither Clear cached data nor Reset")
    assertEqual([rows[0].key, rows[0].rule, rows[0].under], ["send", invalid, invalid], "no rule or Danger caption under Send")
end sub
