sub init()
    m.top.functionName = "work"
end sub

' Broadcasts the probe to the server's default HTTP port, on the global
' broadcast address and each interface's /24 one, and collects replies for
' two seconds. Given serverId, found is then the first reply's https base
' that presents the pinned certificate and whose health names serverId,
' "" for none.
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
    found = []
    seen = {}
    deadline = CreateObject("roTimespan")
    while true
        left = limitWaitMs("discovery") - deadline.TotalMilliseconds()
        if left <= 0 then exit while
        msg = Wait(left, port)
        if Type(msg) = "roSocketEvent" and socket.IsReadable()
            reply = discoveryReply(socket.ReceiveStr(512), socket.GetReceivedFromAddress().GetHostName())
            if reply <> invalid and seen[reply.address] = invalid
                seen[reply.address] = true
                found.Push(reply)
            end if
        end if
    end while
    socket.Close()
    if m.top.serverId = ""
        m.top.servers = found
        return
    end if
    ' A server kept by a public address has its certificate written here first.
    WriteAsciiFile(trustFile(), m.global.serverCert)
    for each s in found
        base = "https://" + s.address
        if trustSame(trustHealth(base, enumTrustModes().pin, limitWaitMs("discovered")), m.top.serverId)
            m.top.found = base
            return
        end if
    end for
    m.top.found = ""
end sub
