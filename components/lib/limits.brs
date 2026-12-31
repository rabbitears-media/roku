' The numbers the app's requests agree on, by name.

' The port a server listens on when its address names none.
function limitPort() as integer
    return 8477
end function

' roUrlTransfer's failure codes, cURL's own negated: noHost, no such host;
' refused, refused or no route; handshake, the port answers but not with
' TLS; peerCert and caCert, a certificate not trusted; noCertFile, the
' certificate file to trust is missing.
function limitCode(name as string) as integer
    return {
        noHost: -6
        refused: -7
        timeout: -28
        handshake: -35
        peerCert: -51
        caCert: -60
        noCertFile: -77
    }[name]
end function

' How long a wait on an answer lasts before it counts as none: a request;
' a poll, which the server holds up to 25 seconds; the check for the title
' playing on another device, which gives up so it plays unasked; a health
' probe before an address is chosen, and at one discovery found; the
' discovery broadcast's and the local check's replies; the scene's search
' for a lost server; the write queue keeping a write, sending what it
' holds, and the server answering one of its batches.
function limitWaitMs(name as string) as integer
    return {
        request: 20000
        poll: 35000
        sessions: 3000
        probe: 5000
        discovered: 3000
        discovery: 2000
        localCheck: 2000
        rediscover: 20000
        queueWrite: 10000
        queueSettle: 30000
        replay: 60000
    }[name]
end function

' How often what repeats repeats: a local check stands 10 minutes,
' whatever it found, as the server forgets a confirmation after 15; a
' player reports its position or throughput every 10 seconds, and asks
' first on a resume after a pause of a minute or more; a list that follows
' watch changes reads again at most once a minute; whether an address's
' Health answered the server's id stands 15 seconds, and a search for a
' lost server that found nothing 30; the server's event naming what this
' device wrote is taken for its echo for 10 seconds, the queue's second
' before it sends included; a later one is told again.
function limitSeconds(name as string) as integer
    return {
        proof: 15
        search: 30
        localCheck: 600
        report: 10
        pauseAsk: 60
        watchRead: 60
        echo: 10
    }[name]
end function

' How many rows a read loads before the rest page in: the first batch, or
' more when a reload keeps focus on a later row, at, to reach it; invalid
' for a fresh load.
function limitRowsTo(first as integer, at as dynamic) as integer
    if at <> invalid and at >= first then return at + 1
    return first
end function

' How long a retry waits after a failure, from the wait before: a second
' to begin, doubled for each failure in a row, up to 30 seconds.
function limitBackoffMs(waitMs as integer) as integer
    if waitMs < 1000 then return 1000
    if waitMs >= 15000 then return 30000
    return waitMs * 2
end function
