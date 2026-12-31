' "signIn" for the one answer that carries the device token, whichever link
' it was for, since the server hands it over once. Otherwise an answer for a
' link other than shownId, the one on screen, is "stale"; "wait" while it is
' pending, or when the server was not reached or failed; "denied";
' "mismatch" when it answered with what this build can't use; and
' "expired" for anything else, such as the 404 of a link that expired or
' was handed over.
function linkOutcome(shownId as dynamic, polledId as dynamic, r as object) as string
    if r.ok and r.data.signIn <> invalid then return enumLinkOutcomes().signIn
    if shownId = invalid or shownId <> polledId then return enumLinkOutcomes().stale
    if r.code = enumAppErrors().mismatch then return enumLinkOutcomes().mismatch
    if r.code = enumAppErrors().network or r.status >= 500 then return enumLinkOutcomes().wait
    if r.ok and r.data.status = "pending" then return enumLinkOutcomes().wait
    if r.ok and r.data.status = "denied" then return enumLinkOutcomes().denied
    return enumLinkOutcomes().expired
end function

'' The seconds a poll waits after failures, the failed polls in a row: 5, as
' after an answer, then doubled for each failure past the first up to 150,
' as Apple's backoff stretches its interval.
function linkPollSeconds(failures as integer) as integer
    factor = 1
    for i = 2 to failures
        factor = factor * 2
        if factor > 30 then factor = 30
    end for
    return 5 * factor
end function

' The address a phone opens to link, as on screen: the server's https
' publicUrl, public, when it has one, since the server's QR names it too;
' else base. Its scheme's default port is dropped, and any other kept.
function linkHost(base as string, public as string) as string
    if public <> "" then base = public
    host = base.Mid(Instr(1, base, "://") + 2)
    port = ":443"
    if LCase(Left(base, 7)) = "http://" then port = ":80"
    if Right(host, Len(port)) = port then host = Left(host, Len(host) - Len(port))
    return host
end function
