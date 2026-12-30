sub init()
    m.top.functionName = "work"
end sub

' Broadcasts the probe to the server's default HTTP port, on the global
' broadcast address and each interface's /24 one, and collects replies for
' two seconds. Given serverId, found is instead the https base of the first
' reply that presents the pinned certificate and whose health names
' serverId, as soon as one does; "" when none does within two seconds of
' listening, which the probes' own time does not count against.
sub work()
    port = CreateObject("roMessagePort")
    socket = CreateObject("roDatagramSocket")
    socket.SetMessagePort(port)
    socket.SetBroadcast(true)
    socket.NotifyReadable(true)
    targets = ["255.255.255.255"]
    ips = CreateObject("roDeviceInfo").GetIPAddrs()
    for each name in ips
        parts = ips[name].Split(".")
        if parts.Count() = 4 then targets.Push(parts[0] + "." + parts[1] + "." + parts[2] + ".255")
    end for
    for each host in targets
        target = CreateObject("roSocketAddress")
        target.SetAddress(host + ":" + limitPort().ToStr())
        socket.SetSendToAddress(target)
        socket.SendStr(discoveryProbe())
    end for
    lost = m.top.serverId
    ' A server kept by a public address has its certificate written here first.
    if lost <> "" then WriteAsciiFile(trustFile(), m.global.serverCert)
    found = []
    seen = {}
    listen = limitWaitMs("discovery")
    deadline = CreateObject("roTimespan")
    while true
        left = listen - deadline.TotalMilliseconds()
        if left <= 0 then exit while
        msg = Wait(left, port)
        if Type(msg) = "roSocketEvent" and socket.IsReadable()
            reply = discoveryReply(socket.ReceiveStr(512), socket.GetReceivedFromAddress().GetHostName())
            if reply <> invalid and seen[reply.address] = invalid
                seen[reply.address] = true
                found.Push(reply)
                if lost <> ""
                    base = "https://" + reply.address
                    probe = CreateObject("roTimespan")
                    if trustSame(trustHealth(base, enumTrustModes().pin, limitWaitMs("discovered")), lost)
                        socket.Close()
                        m.top.found = base
                        return
                    end if
                    listen = listen + probe.TotalMilliseconds()
                end if
            end if
        end if
    end while
    socket.Close()
    if lost = ""
        m.top.servers = found
    else
        m.top.found = ""
    end if
end sub
