package zerotier

import (
	"net"
	"testing"
	"time"
)

func TestDualStackWirePort(t *testing.T) {
	c4, err := net.ListenUDP("udp4", &net.UDPAddr{IP: net.IPv4zero})
	if err != nil {
		t.Fatal(err)
	}
	defer c4.Close()
	port := c4.LocalAddr().(*net.UDPAddr).Port
	c6, err := listenIPv6(port)
	if err != nil {
		t.Fatal(err)
	}
	defer c6.Close()
	for _, tc := range []struct {
		net    string
		ip     net.IP
		socket *net.UDPConn
	}{
		{"udp4", net.IPv4(127, 0, 0, 1), c4}, {"udp6", net.IPv6loopback, c6},
	} {
		dst := &net.UDPAddr{IP: tc.ip, Port: port}
		client, err := net.DialUDP(tc.net, nil, dst)
		if err != nil {
			t.Fatal(err)
		}
		defer client.Close()
		deadline := time.Now().Add(2 * time.Second)
		client.SetDeadline(deadline)
		tc.socket.SetDeadline(deadline)
		if _, err := client.Write([]byte(tc.net)); err != nil {
			t.Fatal(err)
		}
		buf := make([]byte, 32)
		n, from, err := tc.socket.ReadFromUDP(buf)
		if err != nil || !from.IP.Equal(tc.ip) || string(buf[:n]) != tc.net {
			t.Fatalf("%s recv: %v %v", tc.net, from, err)
		}
		if _, err := tc.socket.WriteToUDP(buf[:n], from); err != nil {
			t.Fatal(err)
		}
		if n, err = client.Read(buf); err != nil || string(buf[:n]) != tc.net {
			t.Fatalf("%s reply: %v", tc.net, err)
		}
	}
}
