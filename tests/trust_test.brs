function me(key as dynamic) as object
    x = { device: {}, account: {}, activeProfileId: uid(1), profiles: [] }
    if key <> invalid then x.serverKey = key
    return x
end function

function pem() as string
    return "-----BEGIN CERTIFICATE-----" + Chr(10) + "MIIB" + Chr(10) + "-----END CERTIFICATE-----" + Chr(10)
end function

sub testTheKeyComesFromMe()
    key = { serverId: uid(9), spkiSha256: string(64, "a"), certificate: pem() }
    assertEqual(trustKey(me(key)), { serverId: uid(9), certificate: pem() })
    assertEqual(trustKey(me(invalid)), invalid, "an older server's Me")
    assertEqual(trustKey(me({ serverId: uid(9) })), invalid, "no certificate")
    assertEqual(trustKey(me({ serverId: "nine", certificate: pem() })), invalid, "not an id")
    assertEqual(trustKey(me({ serverId: uid(9), certificate: "x" })), invalid, "not a certificate")
    assertEqual(trustKey(invalid), invalid, "no Me")
end sub

' Each records the calls a transfer was set up with.
function fakeTransfer() as object
    return {
        calls: []
        SetCertificatesFile: function(f) : m.calls.Push("file " + f) : return true : end function
        EnablePeerVerification: function(on) : m.calls.Push("peer " + on.ToStr()) : end function
        EnableHostVerification: function(on) : m.calls.Push("host " + on.ToStr()) : end function
    }
end function

sub testEachModeSetsUpATransfer()
    x = fakeTransfer()
    trustSetup(x, "pin")
    assertEqual(x.calls, ["file tmp:/server.pem", "peer true", "host false"], "only the server's certificate, no host name")
    x = fakeTransfer()
    trustSetup(x, "first")
    assertEqual(x.calls, ["peer false", "host false"], "any certificate")
    x = fakeTransfer()
    trustSetup(x, "")
    assertEqual(x.calls, ["file common:/certs/ca-bundle.crt"], "the stock bundle alone, as a public server always was")
end sub

sub testOnlyAUsableAnswerIsTakenWithoutAsking()
    assertTrue(trustUsable(200, "application/json; charset=utf-8"), "the server's JSON")
    assertTrue(trustUsable(200, "Application/JSON"), "in any case")
    assertTrue(trustUsable(204, ""), "no type named")
    assertTrue(not trustUsable(200, "text/html"), "a captive portal's page")
    assertTrue(not trustUsable(530, "text/plain"), "a dead tunnel")
    assertTrue(not trustUsable(404, "application/json"), "an error, the server's or not")
    assertTrue(not trustUsable(-28, ""), "no answer")
end sub

' The public address answers first and a found local one answers 200;
' Health at the public address proves the server when proved, and a
' search finds it when found. GetGlobalAA().calls records each step.
function deliveryFixture(first as object, proved as boolean, found as boolean) as object
    g = GetGlobalAA()
    g.calls = []
    g.proofs = {}
    g.server = "https://media.example.com"
    g.replies = { "https://media.example.com": first, "https://192.168.1.20:8477": deliveryReply(200, "application/json", "{}") }
    g.proved = proved
    g.found = found
    g.cert = pem()
    g.keptReads = 0
    return deliveryContext(1000)
end function

' One request's context at second now, on the server and proofs so far.
function deliveryContext(now as integer) as object
    g = GetGlobalAA()
    return { base: g.server, since: 0, now: now, token: "t0k", asked: false, attempt: fakeAttempt, kept: fakeKept, health: fakeHealth, rediscover: fakeRediscover }
end function

function fakeKept() as object
    g = GetGlobalAA()
    g.keptReads = g.keptReads + 1
    return { cert: g.cert, proofs: g.proofs }
end function

function deliveryReply(code as integer, kind = "" as string, text = "" as string) as object
    return { code: code, text: text, type: kind, retryAfter: "" }
end function

function fakeAttempt(req as object) as object
    g = GetGlobalAA()
    g.calls.Push(req.method + " " + g.server)
    return g.replies[g.server]
end function

function fakeHealth(base as string) as boolean
    g = GetGlobalAA()
    g.calls.Push("health " + base)
    return g.proved
end function

function fakeRediscover(since as integer) as boolean
    g = GetGlobalAA()
    g.calls.Push("search")
    if g.found then g.server = "https://192.168.1.20:8477"
    return g.found
end function

function getItems() as object
    return { method: "GET", path: "/api/v2/items" }
end function

sub testAnythingButTheServerAtThePublicAddressSendsAReadToWhereTheServerIsFound()
    for each first in [deliveryReply(530, "text/plain", "error code: 1033"), deliveryReply(200, "text/html", "<html></html>"), deliveryReply(404, "text/html", "<html></html>"), deliveryReply(403, ""), deliveryReply(-60), deliveryReply(-35), deliveryReply(-28)]
        label = first.code.ToStr() + " " + first.type
        r = trustDeliver(getItems(), deliveryFixture(first, false, true))
        assertEqual([r.code, r.text], [200, "{}"], label)
        assertEqual(GetGlobalAA().calls, ["GET https://media.example.com", "health https://media.example.com", "search", "GET https://192.168.1.20:8477"], label)
    end for
end sub

' A request the server refuses, as a title never played, stands as it came.
sub testTheServersRefusalInJsonStandsUnchecked()
    for each code in [400, 403, 404, 409, 429]
        first = deliveryReply(code, "application/json; charset=utf-8", "{""code"": ""x"", ""message"": ""y""}")
        r = trustDeliver(getItems(), deliveryFixture(first, false, true))
        assertEqual(r, first, code.ToStr())
        assertEqual(GetGlobalAA().calls, ["GET https://media.example.com"], code.ToStr() + ": no proof")
    end for
end sub

' A 401 signs the device out, and a proxy in front of the server may send one.
sub testTheServersOwnErrorStandsOnceHealthProvesIt()
    for each code in [401, 500, 503]
        first = deliveryReply(code, "application/json", "{""code"": ""x"", ""message"": ""y""}")
        r = trustDeliver(getItems(), deliveryFixture(first, true, true))
        assertEqual(r, first, code.ToStr())
        assertEqual(GetGlobalAA().calls, ["GET https://media.example.com", "health https://media.example.com"], code.ToStr() + ": no search")
    end for
    r = trustDeliver(getItems(), deliveryFixture(deliveryReply(-28), true, true))
    assertEqual(r.code, -28, "a timeout at the proved server stands too")
end sub

sub testAProofStandsFifteenSecondsForAnswersOnly()
    ctx = deliveryFixture(deliveryReply(500, "application/json", "{}"), true, true)
    trustDeliver(getItems(), ctx)
    assertTrue(ctx.asked, "Health was asked, so the proof is kept")
    ctx = deliveryContext(1014)
    trustDeliver(getItems(), ctx)
    assertEqual(GetGlobalAA().calls, ["GET https://media.example.com", "health https://media.example.com", "GET https://media.example.com"], "a second failing answer within 15 seconds")
    assertTrue(not ctx.asked, "nothing new to keep")
    trustDeliver(getItems(), deliveryContext(1015))
    assertEqual(GetGlobalAA().calls.Peek(), "health https://media.example.com", "15 seconds on, Health is asked again")
    GetGlobalAA().replies["https://media.example.com"] = deliveryReply(-28)
    trustDeliver(getItems(), deliveryContext(1016))
    assertEqual(GetGlobalAA().calls.Peek(), "health https://media.example.com", "no answer at all asks again after a proof")
end sub

sub testAFailedProofStandsFifteenSecondsForEveryCall()
    trustDeliver(getItems(), deliveryFixture(deliveryReply(530, "text/plain"), false, false))
    GetGlobalAA().replies["https://media.example.com"] = deliveryReply(-28)
    trustDeliver(getItems(), deliveryContext(1014))
    assertEqual(GetGlobalAA().calls, ["GET https://media.example.com", "health https://media.example.com", "search", "GET https://media.example.com", "search"])
end sub

sub testAWriteSomethingElseAnsweredIsNotSentAgainButTheNextReadGoesLocal()
    for each method in ["POST", "PUT", "DELETE"]
        r = trustDeliver({ method: method, path: "/api/v2/x" }, deliveryFixture(deliveryReply(530, "text/plain"), false, true))
        assertEqual(apiResult(r.code, r.text).code, "network", method + " fails as unanswered")
        assertEqual(GetGlobalAA().calls, [method + " https://media.example.com", "health https://media.example.com", "search"], method + " is not sent again")
        r = trustDeliver(getItems(), deliveryContext(1001))
        assertEqual([r.code, GetGlobalAA().calls.Peek()], [200, "GET https://192.168.1.20:8477"], "then a read goes where the server was found")
    end for
end sub

' Not yet held to the rule: a write with no answer at all may have reached
' the server, and is sent again where it was found.
sub testAWriteWithNoAnswerIsSentAgainWhereTheServerIsFound()
    r = trustDeliver({ method: "POST", path: "/api/v2/x" }, deliveryFixture(deliveryReply(-28), false, true))
    assertEqual(r.code, 200)
    assertEqual(GetGlobalAA().calls.Peek(), "POST https://192.168.1.20:8477")
end sub

sub testWithTheServerFoundNowhereAnAnswerNotItsIsNoAnswer()
    r = trustDeliver(getItems(), deliveryFixture(deliveryReply(530, "text/plain", "error code: 1033"), false, false))
    assertEqual(apiResult(r.code, r.text), { ok: false, status: -7, data: invalid, code: "network", message: "Can't reach the server." })
    assertEqual(GetGlobalAA().calls, ["GET https://media.example.com", "health https://media.example.com", "search"])
    r = trustDeliver(getItems(), deliveryFixture(deliveryReply(-28), false, false))
    assertEqual(r.code, -28, "no answer stays as it was")
end sub

sub testBeforeTheServersKeyIsKeptEveryReplyStands()
    for each cert in ["", pem()]
        ctx = deliveryFixture(deliveryReply(530, "text/plain"), false, true)
        GetGlobalAA().cert = cert
        if cert <> "" then ctx.token = ""
        assertEqual(trustDeliver(getItems(), ctx).code, 530)
        assertEqual(GetGlobalAA().calls, ["GET https://media.example.com"])
    end for
end sub

sub testAUsableAnswerIsNeverChecked()
    r = trustDeliver(getItems(), deliveryFixture(deliveryReply(200, "application/json", "[]"), false, true))
    assertEqual([r.text, GetGlobalAA().calls], ["[]", ["GET https://media.example.com"]])
end sub

' The certificate, a whole PEM, and the proofs are shared by the scene, so
' reading them waits on it.
sub testWhatIsKeptIsReadOnlyForAReplyTheAppCannotUse()
    for each first in [deliveryReply(200, "application/json", "[]"), deliveryReply(404, "application/json", "{}")]
        trustDeliver(getItems(), deliveryFixture(first, true, true))
        assertEqual(GetGlobalAA().keptReads, 0, first.code.ToStr())
    end for
    trustDeliver(getItems(), deliveryFixture(deliveryReply(530, "text/plain"), true, true))
    assertEqual(GetGlobalAA().keptReads, 1, "once for a reply that is not the server's")
end sub

sub testACandidateMustNameTheStoredServer()
    ok = apiResult(200, FormatJson({ status: "ok", serverId: uid(9) }))
    assertTrue(trustSame(ok, uid(9)), "the stored id")
    assertTrue(not trustSame(ok, uid(8)), "another server")
    assertTrue(not trustSame(apiResult(200, FormatJson({ status: "ok" })), uid(9)), "an older server, no id")
    assertTrue(not trustSame(apiResult(-60, ""), uid(9)), "another certificate")
    assertTrue(not trustSame(ok, ""), "no id stored")
end sub

sub testAPlainSessionMovesToHttpsAtTheSamePort()
    key = trustKey(me({ serverId: uid(9), certificate: pem() }))
    assertEqual(trustUpgrade("http://192.168.1.20:8477", key), "https://192.168.1.20:8477")
    assertEqual(trustUpgrade("http://192.168.1.20:9000", key), "https://192.168.1.20:9000")
    assertEqual(trustUpgrade("http://192.168.1.20:8477", invalid), "", "an older server stays")
    assertEqual(trustUpgrade("https://192.168.1.20:8477", key), "", "already https")
    assertEqual(trustUpgrade("https://media.example.com", key), "", "a public server")
end sub

sub testOnlyALanHintIsReplacedDurably()
    assertTrue(trustPublic("https://media.example.com", false), "public: the address stays stored")
    assertTrue(not trustPublic("https://192.168.1.20:8477", true), "kept with the pin: replaced")
    assertTrue(not trustPublic("http://192.168.1.20:8477", false), "plain HTTP: replaced")
end sub

sub testRediscoveryRunsOnceForTheRequestsAWaitFailed()
    assertTrue(trustRuns(3, 3, false), "nothing ran since the request began")
    assertTrue(not trustRuns(3, 3, true), "one is running: never two at once")
    assertTrue(not trustRuns(3, 4, false), "one ran since: its answer stands, no loop")
end sub

' A server gone stays gone a while, and every search holds the requests
' that wait on it, so one that found nothing stands 30 seconds.
sub testARequestAsksForASearchUnlessOneRanOrLatelyFoundNothing()
    assertTrue(trustAsks(3, { gen: 3, found: false }, 1000), "none ran yet")
    assertTrue(not trustAsks(3, { gen: 4, found: true, at: 990 }, 1000), "one ran since the request began: its answer stands")
    assertTrue(trustAsks(3, { gen: 3, found: true, at: 990 }, 1000), "the last found the server, which is lost again")
    assertTrue(not trustAsks(3, { gen: 3, found: false, at: 971 }, 1000), "the last found nothing 29 seconds ago")
    assertTrue(trustAsks(3, { gen: 3, found: false, at: 970 }, 1000), "30 seconds on, a search runs again")
end sub

sub testQueuedWritesFollowTheServerNotItsAddress()
    assertEqual(trustIdentity("https://192.168.1.20:8477", uid(9)), uid(9))
    assertEqual(trustIdentity("https://media.example.com", ""), "https://media.example.com", "before its id is known")
end sub

function fakeApp() as object
    return { GetVersion: function() as string : return "1.4.312" : end function }
end function

function fakeDevice() as object
    return { GetModelDisplayName: function() as string : return "Roku Ultra" : end function }
end function

' Nothing reached on first use, before the certificate is known, gets the token.
sub testEveryRequestCarriesTheClientAndTheTokenOnlyOnceTrusted()
    h = trustHeaders(fakeApp(), fakeDevice(), "t0k", "pin")
    assertEqual([h["X-Client-Version"], h["X-Device-Model"], h["X-Client-Name"], h["X-Client-Api-Version"], h["Authorization"]], ["1.4.312", "Roku Ultra", "roku", queueApiVersion(), "Bearer t0k"])
    assertEqual(trustHeaders(fakeApp(), fakeDevice(), "t0k", "")["Authorization"], "Bearer t0k", "a public server")
    assertEqual(trustHeaders(fakeApp(), fakeDevice(), "t0k", "first")["Authorization"], invalid, "first use")
    assertEqual(trustHeaders(fakeApp(), fakeDevice(), "", "pin").Count(), 4, "signed out")
end sub

sub testOnlyASignedInServerWithAKeptCertificateIsLookedFor()
    assertTrue(trustRediscovers(pem(), "t0k"))
    assertTrue(not trustRediscovers("", "t0k"), "no certificate names it")
    assertTrue(not trustRediscovers(pem(), ""), "signed out")
end sub

' Sign-in on first use keeps nothing until the server's key checks out.
sub testSignInOnFirstUseKeepsNothingUntilTheKeyChecksOut()
    key = { serverId: uid(9), certificate: pem() }
    assertTrue(trustChecks(key, "first", "https://192.168.1.20:8477"), "first use checks the key")
    assertTrue(not trustChecks(invalid, "first", "https://192.168.1.20:8477"), "no key to check")
    assertTrue(not trustKeepsUnchecked("first"), "so first use keeps nothing, and neither does a failed check")
    assertTrue(trustChecks(key, "", "http://192.168.1.20:8477"), "a plain base checks before it moves to https")
    assertTrue(not trustChecks(key, "", "https://media.example.com"), "a public server")
    assertTrue(not trustChecks(key, "pin", "https://192.168.1.20:8477"), "one already pinned")
    assertTrue(trustKeepsUnchecked(""), "a plain base whose check failed stays as it was")
    assertTrue(trustKeepsUnchecked("pin"))
end sub

sub testTheTwoWaysAnIdentityFailsSayWhatToDo()
    assertEqual(trustRefusedNotice(), "This server didn't confirm its identity, so nothing was kept. Update the server, then try again.")
    r = trustUnconfirmed(200)
    assertEqual([r.ok, r.status, r.code, r.message], [false, 200, "trust", "This server's identity couldn't be confirmed, so nothing was kept. Try again."])
end sub
