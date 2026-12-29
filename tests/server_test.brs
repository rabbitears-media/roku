function health(name as string) as object
    return apiResult(200, FormatJson({ status: "ok", version: "0.27.0", setupRequired: false, serverName: name }))
end function

sub testAnAddressIsAHostAndTheEnteredPort()
    assertEqual(serverAddress("media.example.com"), { host: "media.example.com", port: 0 })
    assertEqual(serverAddress("media.example.com:8443"), { host: "media.example.com", port: 8443 })
    assertEqual(serverAddress("192.168.1.20:8477"), { host: "192.168.1.20", port: 8477 }, "the server's own port, as entered")
    assertEqual(serverAddress("nas.local:80"), { host: "nas.local", port: 80 })
    assertEqual(serverAddress(" Media.Example.com:443 "), { host: "media.example.com", port: 0 }, "lowercased, trimmed, the https default unsaid")
    assertEqual(serverAddress("[FD12:3456::1]:9000"), { host: "[fd12:3456::1]", port: 9000 }, "IPv6")
    assertEqual(serverAddress("[fd12:3456::1]"), { host: "[fd12:3456::1]", port: 0 }, "IPv6 without a port")
end sub

sub testAnEnteredSchemeOrPathIsStripped()
    bare = { host: "media.example.com", port: 0 }
    assertEqual(serverAddress("https://media.example.com/"), bare, "scheme and slash")
    assertEqual(serverAddress("http://media.example.com"), bare, "a typed http is not a request for HTTP")
    assertEqual(serverAddress("https://media.example.com/join/7KQ4-MNP2"), bare, "a path")
    assertEqual(serverAddress("media.example.com/some/page?x=1"), bare, "a path and query")
    assertEqual(serverAddress("media.example.com?x=1"), bare, "a query alone")
    assertEqual(serverAddress("media.example.com#top"), bare, "a fragment")
    assertEqual(serverAddress("HTTP://Media.Example.com:8443/x/"), { host: "media.example.com", port: 8443 }, "the port survives")
end sub

sub testWhatIsNotAnAddressIsRefused()
    for each text in ["", "  ", "my server", "https://", ":8477", "media.example.com:0", "media.example.com:65536", "media.example.com:999999", "media.example.com:port", "admin@media.example.com", "fd12::1", "[fd12::1", "a:1:2", "-media.example.com", "media.example.com."]
        assertEqual(serverAddress(text), invalid, text)
    end for
end sub

sub testTheTextOfAnAddressIsWhatTheKeyboardReopensWith()
    assertEqual(serverText(serverAddress("https://Media.Example.com:443/x")), "media.example.com")
    assertEqual(serverText(serverAddress("192.168.1.20:8477")), "192.168.1.20:8477")
end sub

sub testABareHostIsAskedOverHttpsOn443()
    a = serverAddress("media.example.com")
    assertEqual(serverCheck(a, "", []), { probe: "https://media.example.com", trust: "" }, "first, with no port added")
    assertEqual(serverCheck(a, "", ["ok"]), { base: "https://media.example.com", warn: false, trust: "" })
    assertEqual(serverCheck(serverAddress("192.168.1.20"), "", ["ok"]), { base: "https://192.168.1.20", warn: false, trust: "" }, "a local host that answers https")
end sub

sub testAPublicHostIsNeverOfferedPlainHttpNorTrustedOnFirstUse()
    a = serverAddress("media.example.com")
    assertEqual(serverCheck(a, "", ["notfound"]), { fail: "notfound" })
    assertEqual(serverCheck(a, "", ["certificate"]), { fail: "certificate" }, "a certificate problem ends it")
    assertEqual(serverCheck(a, "", ["silent"]), { probe: "http://media.example.com:8477", trust: "" }, "asked only to say why")
    assertEqual(serverCheck(a, "", ["other"]), { probe: "http://media.example.com:8477", trust: "" })
    assertEqual(serverCheck(a, "", ["handshake"]), { probe: "http://media.example.com:8477", trust: "" })
    assertEqual(serverCheck(a, "", ["silent", "ok"]), { fail: "insecure" }, "it answers, with no way to continue")
    assertEqual(serverCheck(a, "", ["other", "ok"]), { fail: "insecure" })
    assertEqual(serverCheck(a, "", ["silent", "silent"]), { fail: "silent" }, "the https failure is the one named")
    assertEqual(serverCheck(a, "", ["other", "silent"]), { fail: "other" })
    assertEqual(serverCheck(a, "", ["handshake", "silent"]), { fail: "other" }, "a failed handshake is worded as another server")
    assertEqual(serverCheck(a, "http://media.example.com:8477", ["silent", "ok"]), { fail: "insecure" }, "even when kept from before")
end sub

sub testALocalHostIsTrustedOnFirstUseAtItsOwnPort()
    a = serverAddress("192.168.1.20")
    assertEqual(serverCheck(serverAddress("nas.local"), "", ["notfound"]), { fail: "notfound" }, "a name that does not resolve is asked no further")
    for each kind in ["silent", "certificate", "other", "handshake"]
        assertEqual(serverCheck(a, "", [kind]), { probe: "https://192.168.1.20:8477", trust: "first" }, kind + ": TLS, any certificate")
        assertEqual(serverCheck(a, "", [kind, "ok"]), { base: "https://192.168.1.20:8477", warn: false, trust: "first" }, kind + ": no warning")
        for each tls in ["silent", "certificate", "other", "notfound"]
            assertEqual(serverCheck(a, "", [kind, tls]), { fail: serverKind(kind) }, kind + " then " + tls + ": TLS answered, so no plain HTTP")
        end for
    end for
end sub

sub testPlainHttpOnlyWhenTheHandshakeFails()
    a = serverAddress("192.168.1.20")
    for each kind in ["silent", "certificate", "other"]
        assertEqual(serverCheck(a, "", [kind, "handshake"]), { probe: "http://192.168.1.20:8477", trust: "" }, kind)
        assertEqual(serverCheck(a, "", [kind, "handshake", "ok"]), { base: "http://192.168.1.20:8477", warn: true, trust: "" }, kind)
        assertEqual(serverCheck(a, "", [kind, "handshake", "silent"]), { fail: kind }, kind + " then nothing")
        assertEqual(serverCheck(a, "", [kind, "handshake", "other"]), { fail: kind }, kind + " then another server")
    end for
end sub

sub testAnEnteredPortIsAskedOverEveryStep()
    a = serverAddress("nas.local:9000")
    assertEqual(serverCheck(a, "", []), { probe: "https://nas.local:9000", trust: "" })
    assertEqual(serverCheck(a, "", ["ok"]), { base: "https://nas.local:9000", warn: false, trust: "" })
    assertEqual(serverCheck(a, "", ["certificate"]), { probe: "https://nas.local:9000", trust: "first" }, "the same base, any certificate")
    assertEqual(serverCheck(a, "", ["silent", "handshake"]), { probe: "http://nas.local:9000", trust: "" }, "not 8477")
    assertEqual(serverCheck(a, "", ["silent", "handshake", "ok"]), { base: "http://nas.local:9000", warn: true, trust: "" })
    assertEqual(serverCheck(serverAddress("nas.local:80"), "", ["silent", "handshake"]), { probe: "http://nas.local:80", trust: "" }, "port 80 when entered")
    assertEqual(serverCheck(serverAddress("media.example.com:8477"), "", ["other", "ok"]), { fail: "insecure" }, "a public host on its own port")
end sub

sub testAFoundServerIsCheckedLikeATypedOne()
    a = serverAddress(discoveryReply("RABBIT-EARS SERVER 1 8477 Den", "192.168.1.31").address)
    assertEqual(serverCheck(a, "", []), { probe: "https://192.168.1.31:8477", trust: "" })
    assertEqual(serverCheck(a, "", ["certificate"]), { probe: "https://192.168.1.31:8477", trust: "first" })
    assertEqual(serverCheck(a, "", ["certificate", "ok"]), { base: "https://192.168.1.31:8477", warn: false, trust: "first" })
    assertEqual(serverCheck(a, "", ["other", "handshake", "ok"]), { base: "http://192.168.1.31:8477", warn: true, trust: "" }, "an older server")
end sub

sub testTheOptInIsKeptWithTheStoredBase()
    a = serverAddress("192.168.1.20")
    assertEqual(serverCheck(a, "http://192.168.1.20:8477", ["silent", "handshake", "ok"]), { base: "http://192.168.1.20:8477", warn: false, trust: "" }, "accepted before")
    assertEqual(serverCheck(a, "http://192.168.1.9:8477", ["silent", "handshake", "ok"]), { base: "http://192.168.1.20:8477", warn: true, trust: "" }, "another server was")
    assertEqual(serverCheck(a, "http://192.168.1.20:9000", ["silent", "handshake", "ok"]), { base: "http://192.168.1.20:8477", warn: true, trust: "" }, "another port was")
    assertEqual(serverCheck(a, "http://192.168.1.20:8477", ["ok"]), { base: "https://192.168.1.20", warn: false, trust: "" }, "https is still asked first")
    assertEqual(serverCheck(a, "http://192.168.1.20:8477", ["silent", "ok"]), { base: "https://192.168.1.20:8477", warn: false, trust: "first" }, "then TLS")
    assertEqual(serverCheck(serverAddress("den-mac.local"), "http://Den-Mac.local:8477", ["silent", "handshake", "ok"]), { base: "http://den-mac.local:8477", warn: false, trust: "" }, "kept in another case")
end sub

sub testAStoredHttpsBaseIsNeverAskedOverHttp()
    a = serverAddress("nas.local")
    for each kind in ["silent", "certificate", "other"]
        assertEqual(serverCheck(a, "https://nas.local", [kind]), { fail: kind }, kind)
    end for
    assertEqual(serverCheck(a, "https://nas.local:8477", ["silent", "handshake"]), { fail: "silent" }, "nor one kept with its pin")
    assertEqual(serverCheck(serverAddress("nas.local:8443"), "https://nas.local", ["silent"]), { probe: "https://nas.local:8443", trust: "first" }, "another port is another server")
end sub

sub testAProbesAnswerIsOneOfFiveKinds()
    assertEqual(serverReply(health("Den")), "ok")
    assertEqual(serverReply(apiResult(-6, "")), "notfound", "the name did not resolve")
    assertEqual(serverReply(apiResult(-7, "")), "silent", "refused")
    assertEqual(serverReply(apiResult(-28, "")), "silent", "timed out")
    assertEqual(serverReply(apiResult(0, "")), "silent", "no code at all")
    assertEqual(serverReply(apiResult(-51, "")), "certificate", "the wrong name")
    assertEqual(serverReply(apiResult(-60, "")), "certificate", "an unknown issuer, or expired")
    assertEqual(serverReply(apiResult(-35, "")), "handshake", "the port does not speak TLS")
    assertEqual(serverReply(apiResult(404, "")), "other")
    assertEqual(serverReply(apiResult(401, FormatJson({ code: "unauthorized", message: "no" }))), "other")
    assertEqual(serverReply(apiResult(200, "<html></html>")), "other", "another site")
    assertEqual(serverReply(apiResult(200, "")), "other", "an empty answer")
    assertEqual(serverReply(apiResult(200, "[1]")), "other", "JSON that is not an object")
    assertEqual(serverReply(apiResult(200, "{}")), "other", "an object that is not Health")
    assertEqual(serverReply(apiResult(200, FormatJson({ status: 7 }))), "other", "a status that is not text")
    assertEqual(serverReply(apiResult(200, FormatJson({ status: "starting" }))), "other")
end sub

sub testTheServersNameComesFromItsHealth()
    assertEqual(serverTitle(health(" Home Media ").data), "Home Media")
    assertEqual(serverTitle({ status: "ok" }), "", "none set")
    assertEqual(serverTitle({ status: "ok", serverName: 7 }), "", "not text")
end sub

sub testABaseIsShownAsItsHostAndAnyOddPort()
    assertEqual(serverShown("https://media.example.com"), "media.example.com")
    assertEqual(serverShown("https://media.example.com:443"), "media.example.com")
    assertEqual(serverShown("https://media.example.com:8443"), "media.example.com:8443")
    assertEqual(serverShown("https://192.168.1.20:8477"), "192.168.1.20:8477", "8477 is not the https default")
    assertEqual(serverShown("http://192.168.1.20:8477"), "192.168.1.20")
    assertEqual(serverShown("http://192.168.1.20:9000"), "192.168.1.20:9000")
    assertEqual(serverShown("http://nas.local:443"), "nas.local:443", "443 is not the http default")
    assertEqual(serverShown("http://[fd12:3456::1]:8477"), "[fd12:3456::1]")
    assertEqual(serverShown("https://[fd12:3456::443]"), "[fd12:3456::443]", "an address that ends like a port")
    assertEqual(serverShown(""), "", "no server")
end sub

sub testWhetherABaseIsPlainHttp()
    assertTrue(serverPlain("http://192.168.1.20:8477"), "http")
    assertTrue(not serverPlain("https://media.example.com"), "https")
    assertTrue(not serverPlain(""), "no server")
end sub

sub testEachFailureHasItsOwnSentence()
    assertEqual(serverSentence("notfound", "medja.example.com"), "Can't find medja.example.com. Check the spelling.")
    assertEqual(serverSentence("silent", "media.example.com"), "media.example.com isn't answering. Check that the server is running and that this TV is online.")
    assertEqual(serverSentence("certificate", "media.example.com"), "The security certificate for media.example.com isn't valid, so this connection can't be trusted. Nothing was sent.")
    assertEqual(serverSentence("other", "media.example.com"), "Something answered at media.example.com, but it isn't a Rabbit Ears server.")
    assertEqual(serverSentence("insecure", "media.example.com"), "media.example.com has no secure connection. Rabbit Ears won't send a password across the internet unencrypted. Ask whoever runs the server to turn on HTTPS.")
    assertEqual(serverSentence("invalid", ""), "Enter a server address, such as media.example.com.")
end sub

sub testOnlyASilentServerIsWorthAskingAgain()
    assertEqual(serverRetries("silent"), true, "nothing in the address is wrong")
    for each kind in ["notfound", "certificate", "other", "insecure", "invalid"]
        assertEqual(serverRetries(kind), false, kind)
    end for
end sub

sub testAPublicUrlIsAnHttpsBase()
    assertEqual(serverPublic({ status: "ok", publicUrl: "https://media.example.com" }), "https://media.example.com")
    assertEqual(serverPublic({ status: "ok", publicUrl: "HTTPS://Media.Example.com:443/" }), "https://media.example.com", "lowercased, the default port and slash unsaid")
    assertEqual(serverPublic({ status: "ok", publicUrl: "https://media.example.com:8443" }), "https://media.example.com:8443", "its own port kept")
end sub

sub testAnythingButAnHttpsPublicUrlIsNone()
    assertEqual(serverPublic({ status: "ok" }), "", "unset")
    assertEqual(serverPublic({ status: "ok", publicUrl: "http://media.example.com" }), "", "plain HTTP")
    assertEqual(serverPublic({ status: "ok", publicUrl: "media.example.com" }), "", "no scheme")
    assertEqual(serverPublic({ status: "ok", publicUrl: 7 }), "", "not text")
    assertEqual(serverPublic({ status: "ok", publicUrl: "https://admin@media.example.com" }), "", "not an address")
end sub

' Answers health as GetGlobalAA().health holds it by base, else as a
' server that is not there, and notes each base asked.
function probeFake(base as string) as object
    g = GetGlobalAA()
    g.asked.Push(base)
    r = g.health[base]
    if r = invalid then return apiResult(-28, "")
    return r
end function

function publicHealth(url as dynamic) as object
    return apiResult(200, FormatJson({ status: "ok", version: "0.27.0", setupRequired: false, serverName: "Den", publicUrl: url }))
end function

sub testAFoundServersPublicAddressIsKeptOnlyOnceItAnswers()
    g = GetGlobalAA()
    g.asked = []
    g.health = {}
    g.health["http://192.168.1.20:8477"] = publicHealth("https://media.example.com")
    g.health["https://media.example.com"] = health("Den")
    g.health["http://192.168.1.21:8477"] = publicHealth("https://gone.example.com")
    publics = serverPublics(["192.168.1.20:8477", "192.168.1.21:8477"], probeFake)
    assertEqual(publics, { "192.168.1.20:8477": "https://media.example.com" }, "one that answers, not one that is silent")
    assertEqual(g.asked, ["http://192.168.1.20:8477", "https://media.example.com", "http://192.168.1.21:8477", "https://gone.example.com"], "each one's health, then its public one's")
end sub

sub testNoPublicAddressIsAskedOfAServerThatGivesNone()
    g = GetGlobalAA()
    g.asked = []
    g.health = {}
    g.health["http://192.168.1.20:8477"] = health("Den")
    g.health["http://192.168.1.21:8477"] = publicHealth("http://media.example.com")
    g.health["http://192.168.1.22:8477"] = apiResult(200, FormatJson({ status: "starting", publicUrl: "https://media.example.com" }))
    assertEqual(serverPublics(["192.168.1.20:8477", "192.168.1.21:8477", "192.168.1.22:8477", "192.168.1.23:8477"], probeFake), {})
    assertEqual(g.asked, ["http://192.168.1.20:8477", "http://192.168.1.21:8477", "http://192.168.1.22:8477", "http://192.168.1.23:8477"], "none but plain HTTP, not a server, silent")
end sub

sub testAFoundServerMovesToItsPublicAddressOnceThatAnswers()
    found = { base: "http://192.168.1.31:8477", warn: true }
    public = "https://media.example.com"
    assertEqual(serverMove(found, public, "", ""), { probe: public }, "its health first")
    assertEqual(serverMove(found, public, "", "ok"), { base: public, warn: false, trust: "" }, "no warning")
    assertEqual(serverMove({ base: "https://192.168.1.31:8477", warn: false }, public, "", "ok"), { base: public, warn: false, trust: "" }, "from https at home too")
    assertEqual(serverMove({ base: public, warn: false }, public, "", ""), { base: public, warn: false }, "found there already")
end sub

sub testAFoundServerWithoutAPublicAddressIsAsBefore()
    found = { base: "http://192.168.1.31:8477", warn: true }
    assertEqual(serverMove(found, "", "", ""), found, "none")
    assertEqual(serverMove({ base: "http://192.168.1.31:8477", warn: false }, "", "", ""), { base: "http://192.168.1.31:8477", warn: false }, "accepted before")
end sub

sub testAPublicAddressThatFailsFallsBackToTheFoundOne()
    found = { base: "http://192.168.1.31:8477", warn: true }
    for each kind in ["notfound", "silent", "certificate", "other"]
        assertEqual(serverMove(found, "https://media.example.com", "", kind), found, kind)
    end for
    assertEqual(serverMove(found, "https://media.example.com", "http://192.168.1.31:8477", "silent"), found, "a plain base kept from before stays as it was")
end sub

sub testAStoredPublicAddressIsNeverLeftForPlainHttp()
    found = { base: "http://192.168.1.31:8477", warn: true }
    for each kind in ["notfound", "silent", "certificate", "other"]
        assertEqual(serverMove(found, "https://media.example.com", "https://Media.Example.com", kind), { fail: kind }, kind)
    end for
    secure = { base: "https://192.168.1.31:8477", warn: false }
    assertEqual(serverMove(secure, "https://media.example.com", "https://media.example.com", "silent"), secure, "https at home is no downgrade")
end sub

sub testAnAddressOutOfReachIsNamed()
    assertEqual(serverUnreachable("192.168.1.20"), "Can't reach 192.168.1.20.")
end sub

' The names in releases, as serverFeatures() gives them, introduced by
' queueReplayVersion() or before, which every supported server has.
function serverDeadGates(releases as object) as object
    dead = []
    for each name in releases
        if not queueNewer(releases[name], queueReplayVersion()) then dead.Push(name)
    end for
    return dead
end function

sub testNoGateIsDeadCode()
    for each name in serverDeadGates(serverFeatures())
        print "FAIL " + GetGlobalAA().test + " " + name + ": introduced by " + serverFeatures()[name] + ", at or below queueReplayVersion() " + queueReplayVersion() + ", which every supported server has; the gate is dead code, remove it"
    end for
end sub

sub testAGateAtOrBelowTheFloorIsDead()
    releases = { "at-floor": queueReplayVersion(), "below-floor": "0.1.0", "above-floor": "999.0.0" }
    dead = serverDeadGates(releases)
    dead.Sort()
    assertEqual(dead, ["at-floor", "below-floor"])
end sub

sub testAFeatureIsOnOnlyWhereHealthListsIt()
    h = { status: "ok", version: "0.62.0", features: ["diagnostic-report", "from-a-later-server"] }
    assertTrue(serverHas(h, "diagnostic-report"))
    assertTrue(not serverHas(h, "another"), "not listed")
    assertTrue(not serverHas({ status: "ok", version: "0.60.0" }, "diagnostic-report"), "no list is none")
    assertTrue(not serverHas({ features: "diagnostic-report" }, "diagnostic-report"), "a list that does not read is none")
    assertTrue(not serverHas(invalid, "diagnostic-report"), "no Health")
end sub
