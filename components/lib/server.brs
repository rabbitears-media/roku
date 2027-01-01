' The server address a person gives at sign-in: what was entered as a host
' and port, the health probes that choose its base, and how a base is shown.

' What was typed or pasted as { host, port }, any scheme, path, query or
' fragment dropped. port is 0 when none was entered or the https default
' was. invalid for what is not an address.
function serverAddress(text as string) as dynamic
    host = LCase(text.Trim())
    scheme = Instr(1, host, "://")
    if scheme > 0 then host = host.Mid(scheme + 2)
    for each c in ["/", "?", "#"]
        i = Instr(1, host, c)
        if i > 0 then host = Left(host, i - 1)
    end for
    port = 0
    tail = CreateObject("roRegex", ":[0-9]{1,5}$", "").Match(host)
    if tail.Count() > 0
        port = Val(tail[0].Mid(1), 10)
        if port < 1 or port > 65535 then return invalid
        if port = 443 then port = 0
        host = Left(host, Len(host) - Len(tail[0]))
    end if
    if not CreateObject("roRegex", "^([a-z0-9]([a-z0-9.-]*[a-z0-9])?|\[[0-9a-f:]+\])$", "").IsMatch(host) then return invalid
    return { host: host, port: port }
end function

' An address as text serverAddress reads back to the same one.
function serverText(a as object) as string
    if a.port = 0 then return a.host
    return a.host + ":" + a.port.ToStr()
end function

' The next step in choosing the base of address a, from the kinds
' serverReply gave the probes made so far. { probe, trust } is the base
' whose health to ask next, trust "first" when any certificate is taken;
' { base, warn, trust } the base to use, warn when it is plain HTTP the
' person has yet to accept, trust "first" when it is a server on this
' network reached by TLS whose certificate its sign-in then gives; { fail }
' a kind serverSentence words. First https as entered with the stock
' certificates; then, for a host apiLocal names, TLS at the server's own
' port taking any certificate; and only when that handshake fails, plain
' HTTP there. The server's port is 8477 unless one was entered. Plain HTTP
' is asked of a host apiLocal does not name only to say why it fails.
' stored is the base kept from before: plain HTTP accepted for it is not
' asked about again, and an https one is never asked over HTTP.
function serverCheck(a as object, stored as string, replies as object) as object
    stored = LCase(stored)
    secure = "https://" + serverText(a)
    port = a.port
    if port = 0 then port = limitPort()
    plain = "http://" + a.host + ":" + port.ToStr()
    first = "https://" + a.host + ":" + port.ToStr()
    if replies.Count() = 0 then return { probe: secure, trust: enumTrustModes().stock }
    if replies[0] = "ok" then return { base: secure, warn: false, trust: enumTrustModes().stock }
    local = apiLocal(plain)
    if replies[0] = "notfound" or stored = secure or (replies[0] = "certificate" and not local) then return { fail: serverKind(replies[0]) }
    if local
        if replies.Count() = 1 then return { probe: first, trust: enumTrustModes().first }
        if replies[1] = "ok" then return { base: first, warn: false, trust: enumTrustModes().first }
        if replies[1] <> "handshake" or stored = first then return { fail: serverKind(replies[0]) }
        ' What follows is as for any host, the TLS probe left out.
        rest = [replies[0]]
        for i = 2 to replies.Count() - 1
            rest.Push(replies[i])
        end for
        replies = rest
    end if
    if replies.Count() = 1 then return { probe: plain, trust: enumTrustModes().stock }
    if replies[1] <> "ok" then return { fail: serverKind(replies[0]) }
    if not local then return { fail: "insecure" }
    return { base: plain, warn: stored <> plain, trust: enumTrustModes().stock }
end function

' A handshake that failed is worded as anything else that is not a Rabbit
' Ears server.
function serverKind(reply as string) as string
    if reply = "handshake" then return "other"
    return reply
end function

' The base of the https publicUrl a Health answer gives, "" for none or
' for any other scheme.
function serverPublic(health as object) as string
    url = serverString(health.publicUrl)
    if LCase(Left(url, 8)) <> "https://" then return ""
    a = serverAddress(url)
    if a = invalid then return ""
    return "https://" + serverText(a)
end function

' For each found server's address in addresses whose health gives an
' https publicUrl that answers health itself, that base by the address.
' probe(base) answers a base's health as an apiResult, and is all that is
' asked.
function serverPublics(addresses as object, probe as function) as object
    publics = {}
    for each address in addresses
        r = probe(apiServerBase(address))
        public = ""
        if serverReply(r) = "ok" then public = serverPublic(r.data)
        if public <> "" and serverReply(probe(public)) = "ok" then publics[address] = public
    end for
    return publics
end function

' The next step once serverCheck chose move.base for a server found on this
' network whose health gave public, serverPublic's: { probe } of public's own
' health, then public itself when reply, that probe's kind, is ok. Otherwise
' move stands, unless public is stored, the base kept from before, which is
' never left for plain HTTP.
function serverMove(move as object, public as string, stored as string, reply as string) as object
    if public = "" or move.base = public then return move
    if reply = "" then return { probe: public }
    if reply = "ok" then return { base: public, warn: false, trust: enumTrustModes().stock }
    if LCase(stored) = public and serverPlain(move.base) then return { fail: reply }
    return move
end function

' What a health probe's answer, an apiResult, says of the base asked: ok
' for a Rabbit Ears server, else notfound, silent, certificate or other. A
' failure's status is roUrlTransfer's, a cURL code below zero. A handshake
' that fails, -35, is handshake: the port answers, but not with TLS.
function serverReply(r as object) as string
    if r.ok
        if Type(r.data) = "roAssociativeArray" and serverString(r.data.status) = "ok" then return "ok"
        return "other"
    end if
    if r.status = limitCode("noHost") then return "notfound"
    if r.status = limitCode("peerCert") or r.status = limitCode("caCert") then return "certificate"
    if r.status = limitCode("handshake") then return "handshake"
    if r.status > 0 then return "other"
    return "silent"
end function

function serverTitle(health as object) as string
    return serverString(health.serverName).Trim()
end function

function serverString(value as dynamic) as string
    if Type(value) = "roString" or Type(value) = "String" then return value
    return ""
end function

' A base as shown: its host, and its port unless that is its scheme's
' default, 443 for https and 8477 for plain HTTP.
function serverShown(base as string) as string
    scheme = Instr(1, base, "://")
    if scheme = 0 then return ""
    shown = base.Mid(scheme + 2)
    port = ":443"
    if serverPlain(base) then port = ":" + limitPort().ToStr()
    if Right(shown, Len(port)) = port then shown = Left(shown, Len(shown) - Len(port))
    return shown
end function

function serverPlain(base as string) as boolean
    return LCase(Left(base, 7)) = "http://"
end function

' What the person reads when a check fails as kind, naming host as entered.
function serverSentence(kind as string, host as string) as string
    return {
        notfound: "Can't find " + host + ". Check the spelling."
        silent: host + " isn't answering. Check that the server is running and that this TV is online."
        certificate: "The security certificate for " + host + " isn't valid, so this connection can't be trusted. Nothing was sent."
        other: "Something answered at " + host + ", but it isn't a Rabbit Ears server."
        insecure: host + " has no secure connection. Rabbit Ears won't send a password across the internet unencrypted. Ask whoever runs the server to turn on HTTPS."
        invalid: "Enter a server address, such as media.example.com."
    }[kind]
end function

' Whether asking again can help after a failure of kind: only when nothing
' in the address is wrong.
function serverRetries(kind as string) as boolean
    return kind = "silent"
end function

' What sign-in says of a server address nothing answered at.
function serverUnreachable(server as string) as string
    return "Can't reach " + server + "."
end function

' Every feature this build gates on, by its name in Health.features, which
' lists the endpoints, parameters and behaviors added after the oldest
' server this build supports, with the server release that introduced it.
' A feature that depends on one turns on only where serverHas finds it.
' tests/server_test.brs fails on one introduced by queueReplayVersion(),
' which every server has.
function serverFeatures() as object
    return { "favorites-filter": "0.63.0", "list-order": "0.63.0", "request-withdraw": "0.64.0", "watch-state-filters": "0.63.0" }
end function

' Whether health, a Health, lists name; no list means none.
function serverHas(health as dynamic, name as string) as boolean
    if Type(health) <> "roAssociativeArray" or Type(health.features) <> "roArray" then return false
    for each f in health.features
        if f = name then return true
    end for
    return false
end function
