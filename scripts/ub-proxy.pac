// ub-proxy.pac — scoped proxy for Universitas Brawijaya services.
//
// Only UB traffic goes through the alpine-arun SOCKS5 tunnel (127.0.0.1:1080);
// everything else stays direct. Load this as the browser PAC (or via
// org.gnome.system.proxy, which `ub-tunnel.sh on` sets) while the tunnel runs.
function FindProxyForURL(url, host) {
    var proxy = "SOCKS5 127.0.0.1:1080; SOCKS 127.0.0.1:1080; DIRECT";
    host = host.toLowerCase();

    // UB-owned domains (apex + every subdomain).
    var domains = ["ub.ac.id", "brawijaya.ac.id"];
    for (var i = 0; i < domains.length; i++) {
        if (host === domains[i] || dnsDomainIs(host, "." + domains[i])) {
            return proxy;
        }
    }

    // UB public address space 175.45.184.0/21, for literal-IP requests.
    if (isInNet(host, "175.45.184.0", "255.255.248.0")) {
        return proxy;
    }

    return "DIRECT";
}
