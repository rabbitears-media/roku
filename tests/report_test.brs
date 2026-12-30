sub testAReportIsSentAsWritten()
    ' Every kind of text the server scrubs, truncates or dedupes by itself.
    e = { context: string(150, "c"), message: "No account for a@b.io at https://u:p@media.example.com/api?token=abc " + string(1500, "m"), detail: "Bearer q0Lh8bW-3Zr_1nV5cXk9dYp2sTf6gJm4aHe7uNo0iRw " + string(5000, "d") }
    body = reportBody(string(80, "1"), { major: "14", minor: "1", revision: "4", build: "4129" }, e, "2026-11-28T15:04:05Z")
    assertEqual(body, { appVersion: string(80, "1"), osVersion: "Roku OS 14.1.4", entries: [{ at: "2026-11-28T15:04:05Z", message: e.message, context: e.context, detail: e.detail }] })
    req = apiRequest("reportClientErrors", {}, {}, body)
    assertEqual([req.method, req.path], ["POST", "/api/v2/client-errors"])
    for each key in ["appVersion", "osVersion", "entries", "at", "message", "context", "detail"]
        assertTrue(Instr(1, req.body, Chr(34) + key + Chr(34)) > 0, key)
    end for
    assertTrue(Instr(1, req.body, "Bearer q0Lh8bW-3Zr_1nV5cXk9dYp2sTf6gJm4aHe7uNo0iRw") > 0, "the token-like text goes as written")
end sub

function answer(status as integer, code = "" as string) as object
    if status >= 200 and status < 300 then return { ok: false, status: status, data: invalid, code: "http", message: "The server's answer could not be read." }
    return { ok: false, status: status, data: invalid, code: code, message: "m" }
end function

sub testReportsUnreadableAndUnexpected4xxAnswers()
    assertTrue(reportWorth("getItem", answer(200)), "unreadable")
    assertTrue(reportWorth("getItem", answer(404, "not_found")), "404")
    assertTrue(reportWorth("listItems", answer(400, "bad_request")), "400")
    assertTrue(reportWorth("reportPlaybackEvent", answer(409, "conflict")), "no plan entry left")
    assertTrue(reportWorth("setProfilePreferences", answer(403, "forbidden")), "a save the app offered")
    assertTrue(reportWorth("getMe", answer(403, "forbidden")), "403 not locked")
end sub

sub testLeavesOutWhatIsExpected()
    assertEqual(reportWorth("getItem", { ok: true, status: 200, data: {}, code: "", message: "" }), false, "success")
    assertEqual(reportWorth("getItem", answer(0, "network")), false, "network")
    assertEqual(reportWorth("getItem", answer(-28, "network")), false, "timeout")
    assertEqual(reportWorth("getItem", answer(500)), false, "500")
    assertEqual(reportWorth("getItem", answer(503)), false, "503")
    assertEqual(reportWorth("getMe", answer(401, "unauthorized")), false, "401")
    assertEqual(reportWorth("listItems", answer(403, "device_locked")), false, "locked")
    assertEqual(reportWorth("createDeviceLink", answer(429, "too_many_requests")), false, "429")
    assertEqual(reportWorth("unlockProfile", answer(403, "pin_required")), false, "PIN asked")
    assertEqual(reportWorth("unlockProfile", answer(403, "pin_locked")), false, "PIN locked")
    assertEqual(reportWorth("unlockProfile", answer(403, "forbidden")), false, "wrong PIN")
    assertEqual(reportWorth("getWatchState", answer(404, "not_found")), false, "no watch state yet")
    assertEqual(reportWorth("getFavorite", answer(404, "not_found")), false, "not a favorite")
    assertEqual(reportWorth("getWatchTogether", answer(404, "not_found")), false, "ended")
    assertEqual(reportWorth("getShowProgress", answer(404, "not_found")), false, "a server older than 0.59.0")
    for each op in ["reportPlaybackPosition", "reportPlaybackThroughput", "reportPlaybackEvent", "getPlaybackSession", "endPlayback"]
        assertEqual(reportWorth(op, answer(404, "not_found")), false, op + " for a session the server reaped")
    end for
    assertEqual(reportWorth("startStationPlayback", answer(409, "off_air")), false, "off the air")
    assertEqual(reportWorth("signIn", answer(400, "bad_request")), false, "sign-in")
    assertEqual(reportWorth("pollDeviceLink", answer(404, "not_found")), false, "sign-in by code")
    assertEqual(reportWorth("reportClientErrors", answer(400, "bad_request")), false, "its own report")
end sub

sub testTraceNamesWhereItFailed()
    e = { number: 236, message: "Member function not found", backtrace: [{ filename: "pkg:/components/tasks/ApiTask.brs", function: "work", line_number: 20 }, { filename: "pkg:/components/tasks/ApiTask.brs", function: "loaddetails", line_number: 523 }] }
    assertEqual(reportTrace(e), "error 236 at loaddetails (pkg:/components/tasks/ApiTask.brs:523) < work (pkg:/components/tasks/ApiTask.brs:20)")
    assertEqual(reportTrace({ number: 1, message: "x" }), "error 1")
end sub

sub testATroubleshootingReportCarriesItsLevelAndAnErrorCarriesNone()
    os = { major: "14", minor: "1", revision: "4", build: "4129" }
    sent = reportBody("1.2.3", os, troubleReport(string(5000, "d")), "2026-12-12T15:04:05Z")
    e = sent.entries[0]
    assertEqual([e.level, e.context, e.message, Len(e.detail)], ["troubleshooting", "troubleshooting", "Troubleshooting details", 4000])
    req = apiRequest("reportClientErrors", {}, {}, sent)
    assertTrue(Instr(1, req.body, Chr(34) + "level" + Chr(34) + ":" + Chr(34) + "troubleshooting" + Chr(34)) > 0, "level in the body")
    plain = reportBody("1.2.3", os, { context: "c", message: "m", detail: "d" }, "2026-12-12T15:04:05Z")
    assertEqual(plain.entries[0].DoesExist("level"), false, "an error sends no level")
end sub

sub testAnErrorThatRecursIsReportedOnce()
    sent = {}
    e = { context: "getHome", message: "The server's answer could not be read.", detail: "getHome 200 http" }
    assertTrue(reportFresh(sent, e), "first")
    assertTrue(not reportFresh(sent, { context: "getHome", message: e.message, detail: e.detail }), "again")
    assertTrue(reportFresh(sent, { context: "getItem", message: e.message, detail: e.detail }), "another context")
    assertTrue(reportFresh(sent, { context: "getHome", message: e.message, detail: "error 236" }), "another detail")
    assertTrue(reportFresh(sent, { context: "getHome", message: invalid, detail: "" }), "no message")
end sub
