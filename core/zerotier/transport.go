package zerotier

import "net"

func listenIPv6(port int) (*net.UDPConn, error) {
	return net.ListenUDP("udp6", &net.UDPAddr{IP: net.IPv6unspecified, Port: port})
}
