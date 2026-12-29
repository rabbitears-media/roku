' A launch, sign-in or link against a server of another release than this
' build's: a server that answers is never called unreachable, and its Health
' version says which is behind.

function mismatchJo() as object
    return { id: uid(2), kind: "adult", name: "Jo", isAdmin: true, hasPin: false, pinLocked: false, pending: false, filterMode: "ratings" }
end function

function mismatchMe() as object
    return { device: { id: uid(1), name: "Living room", platform: "roku" }, account: mismatchJo(), activeProfileId: uid(2), profiles: [mismatchJo()], requests: false, gravatar: false, skipSegments: false }
end function

function mismatchHealth(version as string) as object
    return apiResult(200, FormatJson({ status: "ok", version: version, setupRequired: false, passwordReset: false }))
end function

function mismatchOwn(status as integer, code as string) as object
    return apiResult(status, FormatJson({ code: code, message: "No." }))
end function

' Me as server 0.59.1 sends it, before skipSegments.
function mismatchMe0591() as object
    me = mismatchMe()
    me.Delete("skipSegments")
    return me
end function

sub testAnOlderServerNeedsAnUpdate()
    me = mismatchMe()
    me.Delete("account")
    r = apiResult(200, FormatJson(me))
    assertTrue(mismatchAsks("me", r), "a Me the launch can't use asks Health")
    out = mismatchFrom(r, mismatchHealth("0.59.1"), "media.example.test:8477")
    assertEqual(out.ok, false)
    assertEqual(out.code, enumAppErrors().mismatch)
    assertEqual(out.title, "This server needs an update")
    assertEqual(out.detail, "media.example.test:8477 runs Rabbit Ears 0.59.1. This app needs " + queueReplayVersion() + " or later.")
    assertEqual(out.message, "This server needs an update. media.example.test:8477 runs Rabbit Ears 0.59.1. This app needs " + queueReplayVersion() + " or later.")
    assertEqual(queueReplayVersion(), "0.60.0", "the floor")
end sub

sub testAnOlderServersOwnRefusalOfMeNeedsAnUpdate()
    r = mismatchOwn(404, "not_found")
    assertTrue(mismatchAsks("me", r))
    assertEqual(mismatchFrom(r, mismatchHealth("0.40.2"), "nas.local").title, "This server needs an update")
end sub

sub testAServerAtTheFloorWhoseMeDoesNotReadDoesNotMatch()
    r = apiResult(200, FormatJson({ device: "living room" }))
    assertTrue(mismatchAsks("me", r))
    out = mismatchFrom(r, mismatchHealth(queueReplayVersion()), "media.example.test:8477")
    assertEqual(out.code, enumAppErrors().mismatch)
    assertEqual(out.title, "This app and the server don't match")
    assertEqual(out.detail, "media.example.test:8477 runs Rabbit Ears " + queueReplayVersion() + "; this app was built for " + queueApiVersion() + ". Update whichever is older.")
end sub

sub testANewerServerWhoseMeDoesNotReadDoesNotMatch()
    me = mismatchMe()
    me.activeProfileId = 7
    out = mismatchFrom(apiResult(200, FormatJson(me)), mismatchHealth("0.70.0"), "nas.local")
    assertEqual(out.title, "This app and the server don't match")
    assertEqual(out.detail, "nas.local runs Rabbit Ears 0.70.0; this app was built for " + queueApiVersion() + ". Update whichever is older.")
end sub

sub testAServersOwnRefusalOtherThanUnauthorizedDoesNotMatch()
    for each own in [mismatchOwn(400, "bad_request"), mismatchOwn(403, "forbidden"), mismatchOwn(409, "conflict")]
        assertTrue(mismatchAsks("me", own), own.code)
        assertEqual(mismatchFrom(own, mismatchHealth("0.62.0"), "nas.local").code, enumAppErrors().mismatch, own.code)
    end for
end sub

sub testAHealthThatDoesNotReadEitherStillDoesNotMatch()
    r = apiResult(200, "{}")
    for each h in [apiResult(200, FormatJson({ status: "ok" })), apiResult(200, "<html>"), apiResult(200, FormatJson({ version: 61 }))]
        out = mismatchFrom(r, h, "nas.local")
        assertEqual(out.title, "This app and the server don't match")
        assertEqual(out.detail, "nas.local runs a Rabbit Ears this app can't read; this app was built for " + queueApiVersion() + ". Update whichever is older.")
    end for
end sub

sub testNoAnswerIsStillUnreachable()
    assertTrue(not mismatchAsks("me", apiResult(0, "")), "no answer")
    assertTrue(not mismatchAsks("me", apiResult(-28, "")), "timed out")
    assertTrue(not mismatchAsks("signIn", apiResult(0, "")))
    assertTrue(not mismatchAsks("link", apiResult(0, "")))
end sub

' A proxy before a stopped server answers with its own pages, and a server
' failing answers 5xx: no server to match.
sub testAFailingServerOrAProxyIsStillUnreachable()
    assertTrue(not mismatchAsks("me", mismatchOwn(500, "internal")), "5xx")
    assertTrue(not mismatchAsks("me", mismatchOwn(503, "unavailable")), "5xx with a code of its own")
    assertTrue(not mismatchAsks("me", apiResult(502, "<html>Bad gateway</html>")), "a proxy's 502")
    assertTrue(not mismatchAsks("me", apiResult(401, "<html>Unauthorized</html>")), "a proxy's 401")
    assertTrue(not mismatchAsks("me", apiResult(404, "")), "a proxy's empty 404")
    assertTrue(not mismatchAsks("me", mismatchOwn(422, "internal")), "the server's internal below 500")
end sub

sub testAHealthWithNoAnswerOrAnErrorIsStillUnreachable()
    r = apiResult(200, FormatJson({ device: "living room" }))
    for each h in [apiResult(-28, ""), apiResult(0, ""), apiResult(502, "<html>"), mismatchOwn(503, "internal"), mismatchOwn(404, "not_found")]
        out = mismatchFrom(r, h, "nas.local")
        assertEqual(out.ok, false, "a Me the launch can't use never goes on")
        assertTrue(out.code <> enumAppErrors().mismatch, "Health " + h.status.ToStr())
        assertTrue(not apiSignedOut(out), "keeps the sign-in")
    end for
    own = mismatchOwn(403, "forbidden")
    assertEqual(mismatchFrom(own, apiResult(0, ""), "nas.local"), own, "a refusal stays as it was")
end sub

sub testTheServersOwnUnauthorizedStillSignsOut()
    r = mismatchOwn(401, "unauthorized")
    assertTrue(not mismatchAsks("me", r))
    assertTrue(apiSignedOut(r))
end sub

sub testASignInsOwnRefusalKeepsItsWords()
    assertTrue(not mismatchAsks("signIn", mismatchOwn(401, "unauthorized")), "a wrong password is still a wrong password")
    assertTrue(not mismatchAsks("signIn", mismatchOwn(429, "rate_limited")))
    assertTrue(not mismatchAsks("signIn", mismatchOwn(400, "bad_request")))
    assertTrue(not mismatchAsks("link", mismatchOwn(404, "not_found")), "an expired link")
end sub

sub testASignInWhoseMeDoesNotReadAsksHealth()
    good = apiResult(201, FormatJson({ token: "t", me: mismatchMe() }))
    assertTrue(not mismatchAsks("signIn", good))
    assertTrue(mismatchAsks("signIn", apiResult(201, FormatJson({ token: "t", me: { device: {} } }))))
    assertTrue(mismatchAsks("signIn", apiResult(201, FormatJson({ me: mismatchMe() }))), "no token")
    assertTrue(mismatchAsks("signIn", apiResult(201, "<html>")), "not JSON")
    out = mismatchFrom(apiResult(201, FormatJson({ me: mismatchMe() })), mismatchHealth("0.59.1"), "rabbit.local")
    assertEqual(out.message, "This server needs an update. rabbit.local runs Rabbit Ears 0.59.1. This app needs " + queueReplayVersion() + " or later.")
end sub

sub testALinkWhoseSignInDoesNotReadDoesNotMatch()
    pending = apiResult(200, FormatJson({ status: "pending", expiresAt: "2026-01-01T00:10:00Z" }))
    assertTrue(not mismatchAsks("link", pending))
    approved = apiResult(200, FormatJson({ status: "approved", expiresAt: "2026-01-01T00:10:00Z", signIn: { token: "t", me: mismatchMe() } }))
    assertTrue(not mismatchAsks("link", approved))
    me = mismatchMe()
    me.Delete("profiles")
    bad = apiResult(200, FormatJson({ status: "approved", expiresAt: "2026-01-01T00:10:00Z", signIn: { token: "t", me: me } }))
    assertTrue(mismatchAsks("link", bad))
    assertTrue(mismatchAsks("link", apiResult(200, FormatJson({ expiresAt: "2026-01-01T00:10:00Z" }))), "no status")
    out = mismatchFrom(bad, mismatchHealth("0.70.0"), "rabbit.local")
    assertEqual(linkOutcome(5, 5, out), enumLinkOutcomes().mismatch)
end sub

sub testAMeWhoseAccountHasNoNameDoesNotRead()
    me = mismatchMe()
    me.account.Delete("name")
    assertTrue(mismatchAsks("me", apiResult(200, FormatJson(me))), "Who's watching reads it")
    me.account.name = 7
    assertTrue(mismatchAsks("me", apiResult(200, FormatJson(me))), "not text")
end sub

sub testAMeWithoutSkipSegmentsLaunchesWithIntrosAndCreditsHidden()
    me = mismatchMe0591()
    assertTrue(not mismatchAsks("me", apiResult(200, FormatJson(me))))
    assertEqual(me.skipSegments = true, false, "absent means off")
end sub

' A newer server's values this build doesn't list, and fields it doesn't
' know, don't stop a launch.
sub testANewerServersUnknownValuesAndFieldsStillLaunch()
    me = mismatchMe()
    me.device.platform = "visionos"
    me.account.filterMode = "curated"
    teen = { id: uid(3), kind: "teen", name: "Sam", isAdmin: false, hasPin: false, pinLocked: false, pending: false, filterMode: "curated" }
    me.profiles.Push(teen)
    me.seasonPasses = { on: true }
    r = apiResult(200, FormatJson(me))
    assertTrue(not mismatchAsks("me", r))
    assertEqual(rememberLaunch({ remember: false, skipPin: false }, r.data).go, "who")
end sub

' A server whose floor for this client is above the version it was built
' for refuses it with 426 client_too_old, whatever Health says.
sub testAServerThatNoLongerSupportsThisAppNeedsAnAppUpdate()
    r = mismatchOwn(426, "client_too_old")
    for each reads in ["me", "signIn", "link"]
        assertTrue(mismatchAsks(reads, r), reads)
    end for
    for each h in [mismatchHealth("0.70.0"), apiResult(0, ""), apiResult(502, "<html>")]
        out = mismatchFrom(r, h, "nas.local")
        assertEqual(out.code, enumAppErrors().mismatch, "Health " + h.status.ToStr())
        assertEqual(out.title, "This app needs an update")
        assertEqual(out.detail, "nas.local no longer supports this version. Update Rabbit Ears to continue.")
        assertEqual(out.message, "This app needs an update. nas.local no longer supports this version. Update Rabbit Ears to continue.")
        assertTrue(not apiSignedOut(out), "keeps the sign-in")
    end for
    assertEqual(linkOutcome("l", "l", mismatchFrom(r, apiResult(0, ""), "nas.local")), enumLinkOutcomes().mismatch)
end sub
