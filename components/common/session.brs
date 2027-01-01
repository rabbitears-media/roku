' The server, its name, its version and the device token, kept in this app's
' registry section. The token is a secret: it is never printed or logged. That
' the server answered discovery is kept with them: a later launch may play
' before its search ends, or lose the reply. A server kept under http:// is
' one the person chose to reach unencrypted, and is not asked about again. So
' is the server's id and certificate once a Me gives them, and whether the
' address kept, its hint, is reached with that certificate (pinned).

function sessionRead() as object
    r = registryOpen()
    return { server: r.Read("server"), serverName: r.Read("serverName"), serverVersion: r.Read("serverVersion"), token: r.Read("token"), discovered: registryFlag(r.Read("discovered")), serverId: r.Read("serverId"), serverCert: r.Read("serverCert"), pinned: registryFlag(r.Read("pinned")) }
end function

sub sessionSave(server as string, token as string)
    sessionUse(server, token)
    sessionStore()
end sub

' Keeps the server in use as the hint, with all that goes with it.
sub sessionStore()
    m.global.hint = m.global.server
    r = registryOpen()
    r.Write("server", m.global.server)
    r.Write("serverName", m.global.serverName)
    r.Write("serverVersion", m.global.serverVersion)
    r.Write("token", m.global.token)
    registryWriteFlag(r, "discovered", m.global.discovered)
    r.Write("serverId", m.global.serverId)
    r.Write("serverCert", m.global.serverCert)
    registryWriteFlag(r, "pinned", m.global.trust = enumTrustModes().pin)
    r.Flush()
end sub

sub sessionDiscovered()
    m.global.discovered = true
    r = registryOpen()
    registryWriteFlag(r, "discovered", true)
    r.Flush()
end sub

' Keeps version, as a Health of the server in use gives it, for
' Troubleshooting to show when the server doesn't answer. Nothing gates on
' it: m.global.health holds what the server says now.
sub sessionVersion(version as dynamic)
    version = serverString(version)
    if version = "" then return
    m.global.serverVersion = version
    r = registryOpen()
    if trustIdentity(r.Read("server"), r.Read("serverId")) <> trustIdentity(m.global.server, m.global.serverId) or r.Read("serverVersion") = version then return
    r.Write("serverVersion", version)
    r.Flush()
end sub

' The same server, signed in as it was, now reached at base in mode.
sub sessionMove(base as string, mode as string)
    m.global.trust = mode
    m.global.server = base
end sub

' The server's key from a Me, kept with the session from the next store;
' none leaves what was kept.
sub sessionKeep(key as dynamic)
    if key = invalid then return
    m.global.serverId = key.serverId
    m.global.serverCert = key.certificate
end sub

' A Me just read, with its active profile the one in use.
sub sessionMe(me as object)
    m.global.me = me
    m.global.profileId = me.activeProfileId
end sub

' Saves a sign-in's answer, data { token, me }, at base, keeping the key
' its Me carries. A base reached on first use, or over plain HTTP, moves
' to https with that key, which the load named "trust" checks first,
' answering handler; sessionTrusted then saves. Returns "saved", or
' "checking" while that check runs, or "refused" when a base reached on
' first use gave no key: nothing is kept.
function sessionSignedIn(base as string, data as object, handler as string) as string
    key = trustKey(data.me)
    m.signedIn = { base: base, target: base, token: data.token, key: key }
    if trustChecks(key, m.global.trust, base)
        if serverPlain(base) then m.signedIn.target = trustUpgrade(base, key)
        netLoad("trust", { base: m.signedIn.target, key: key }, handler)
        return "checking"
    end if
    if not trustKeepsUnchecked(m.global.trust) then return "refused"
    sessionKeep(key)
    sessionSave(base, data.token)
    return "saved"
end function

' The trust check's answer r: whether the session is saved, with the key
' when the server presented it; a plain HTTP base whose check failed stays
' as it was.
function sessionTrusted(r as object) as boolean
    s = m.signedIn
    if r.ok
        sessionMove(s.target, enumTrustModes().pin)
        sessionKeep(s.key)
        sessionUse(s.target, s.token)
        sessionStore()
        return true
    end if
    if not trustKeepsUnchecked(m.global.trust) then return false
    sessionKeep(s.key)
    sessionSave(s.base, s.token)
    return true
end function

' The writes still queued are the signed-out device's, and go with it.
sub sessionClear()
    m.global.queue.command = { op: "drop" }
    r = registryOpen()
    r.Delete("token")
    r.Flush()
    sessionUse(m.global.server, "")
    netLoad("cacheClear", {}, "onSessionCleared")
end sub

' A clear runs to its end with no one waiting on it.
sub onSessionCleared()
end sub

' Signs out and forgets everything the app keeps on this device, as at
' its first launch: the registry's every key, the server's certificate and
' what the screens hold of the session.
sub sessionReset()
    sessionClear()
    registry = CreateObject("roRegistry")
    registry.Delete(registrySection())
    registry.Flush()
    DeleteFile(trustFile())
    sessionUse("", "")
    m.global.hint = ""
    m.global.me = {}
    m.global.profileId = ""
    m.global.locked = false
    m.global.recentErrors = []
end sub

' The signOut call's answer, in a view: whatever it was, this device signs in
' anew.
sub onSignedOut()
    sessionClear()
    m.global.me = {}
    m.global.locked = false
    m.top.navigate = { to: "SignInView" }
end sub

' Posters share the scene's HTTP agent, so artwork requests carry the token
' and the client headers. Another server has yet to answer discovery, say
' its name, or give its key, and is reached with the stock certificates.
sub sessionUse(server as string, token as string)
    if server <> m.global.server
        m.global.discovered = false
        m.global.serverName = ""
        m.global.serverVersion = ""
        m.global.home = { url: "", at: 0 }
        m.global.trust = enumTrustModes().stock
        m.global.serverId = ""
        m.global.serverCert = ""
        m.global.health = {}
    end if
    m.global.server = server
    m.global.token = token
    agent = m.top.getScene().getHttpAgent()
    agent.SetCertificatesFile("common:/certs/ca-bundle.crt")
    headers = apiClientHeaders(CreateObject("roAppInfo"), CreateObject("roDeviceInfo"))
    if token <> "" then headers["Authorization"] = "Bearer " + token
    agent.SetHeaders(headers)
end sub

' The kinds of library this server last said it has, or invalid before it has
' said; kept so a launch does not show tabs it then removes.
function sectionsRead() as dynamic
    r = registryOpen()
    key = registrySectionsKey(trustIdentity(m.global.server, m.global.serverId))
    if not r.Exists(key) then return invalid
    kinds = []
    for each k in r.Read(key).Split(",")
        if k <> "" then kinds.Push(k)
    end for
    return kinds
end function

sub sectionsSave(kinds as object)
    r = registryOpen()
    joined = ""
    for each k in kinds
        if joined <> "" then joined = joined + ","
        joined = joined + k
    end for
    key = registrySectionsKey(trustIdentity(m.global.server, m.global.serverId))
    if r.Exists(key) and r.Read(key) = joined then return
    r.Write(key, joined)
    r.Flush()
end sub

' Forgets the kinds of library kept for the server in use.
sub sectionsForget()
    r = registryOpen()
    r.Delete(registrySectionsKey(trustIdentity(m.global.server, m.global.serverId)))
    r.Flush()
end sub

' Remember profile and Skip PIN for the adult signed in on this device, off
' until set.
function rememberRead(me as object) as object
    r = registryOpen()
    id = me.account.id.ToStr()
    return { remember: registryFlag(r.Read(registryAccountKey("remember", id))), skipPin: registryFlag(r.Read(registryAccountKey("skipPin", id))) }
end function

sub rememberSave(me as object, settings as object)
    r = registryOpen()
    id = me.account.id.ToStr()
    for each k in ["remember", "skipPin"]
        registryWriteFlag(r, registryAccountKey(k, id), settings[k])
    end for
    r.Flush()
end sub
