class_name Invite
extends RefCounted
## Addresses for the "Invite friends" window.

static func private(ip: String) -> bool: var n := ip.split("."); return ip.begins_with("10.") or ip.begins_with("192.168.") or n[0] == "172" and int(n[1]) in range(16, 32) or n[0] == "100" and int(n[1]) in range(64, 128)
static func home_addresses() -> Array: return Array(IP.get_local_addresses()).filter(func(a): return a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254.") and not a.begins_with("172.17."))   # neither this computer, nor "no address", nor Docker
