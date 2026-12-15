package zerotier

import (
	"bytes"
	"net/netip"
	"testing"
)

func ipv6PseudoSum(src, dst netip.Addr, next byte, l4 []byte) uint32 {
	var sum uint32
	sb, db := src.As16(), dst.As16()
	sum = checksumAdd(sum, sb[:])
	sum = checksumAdd(sum, db[:])
	l := uint32(len(l4))
	sum = checksumAdd(sum, []byte{byte(l >> 24), byte(l >> 16), byte(l >> 8), byte(l)})
	sum = checksumAdd(sum, []byte{0, 0, 0, next})
	sum = checksumAdd(sum, l4)
	for sum>>16 != 0 {
		sum = sum&0xffff + sum>>16
	}
	return sum
}

func ipv6ChecksumFor(src, dst netip.Addr, next byte, l4 []byte) uint16 {
	return ^uint16(ipv6PseudoSum(src, dst, next, l4))
}

func buildIPv6Packet(src, dst string, next byte, l4 []byte) []byte {
	s, d := mustAddr(src), mustAddr(dst)
	pkt := make([]byte, 40+len(l4))
	pkt[0] = 0x60
	pkt[4], pkt[5] = byte(len(l4)>>8), byte(len(l4))
	pkt[6] = next
	pkt[7] = 64
	sb, db := s.As16(), d.As16()
	copy(pkt[8:24], sb[:])
	copy(pkt[24:40], db[:])
	copy(pkt[40:], l4)
	return pkt
}

func fakeIPv6TCP(src, dst string) []byte {
	tcp := make([]byte, 28)
	tcp[0], tcp[1] = 0x30, 0x39
	tcp[2], tcp[3] = 0x00, 0x50
	tcp[4], tcp[5], tcp[6], tcp[7] = 0xde, 0xad, 0xbe, 0xef
	tcp[12] = 0x50
	tcp[13] = 0x02
	tcp[14], tcp[15] = 0x10, 0x00
	cs := ipv6ChecksumFor(mustAddr(src), mustAddr(dst), 6, tcp)
	tcp[16], tcp[17] = byte(cs>>8), byte(cs&0xff)
	return buildIPv6Packet(src, dst, 6, tcp)
}

func fakeIPv6UDP(src, dst string) []byte {
	udp := make([]byte, 12)
	udp[0], udp[1] = 0x04, 0x00
	udp[2], udp[3] = 0x00, 0x35
	udp[4], udp[5] = 0, byte(len(udp))
	copy(udp[8:], []byte{0x01, 0x02, 0x03, 0x04})
	cs := ipv6ChecksumFor(mustAddr(src), mustAddr(dst), 17, udp)
	udp[6], udp[7] = byte(cs>>8), byte(cs&0xff)
	return buildIPv6Packet(src, dst, 17, udp)
}

func fakeIPv6ICMPEcho(src, dst string) []byte {
	icmp := make([]byte, 8)
	icmp[0] = 128
	icmp[1] = 0
	icmp[4], icmp[5] = 0x00, 0x01
	icmp[6], icmp[7] = 0x00, 0x01
	cs := ipv6ChecksumFor(mustAddr(src), mustAddr(dst), 58, icmp)
	icmp[2], icmp[3] = byte(cs>>8), byte(cs&0xff)
	return buildIPv6Packet(src, dst, 58, icmp)
}

func verifyIPv6TCPChecksum(pkt []byte) bool {
	src, ok1 := IPv6Src(pkt)
	dst, ok2 := IPv6Dst(pkt)
	if !ok1 || !ok2 || len(pkt) < 60 || pkt[6] != 6 {
		return false
	}
	return ipv6PseudoSum(src, dst, 6, pkt[40:]) == 0xffff
}

func TestAdapterIPv6SNATOutbound(t *testing.T) {
	localMAC := uint64(0x0a0000000001)
	peerMAC := uint64(0x123456789abc)
	fs := newFakeSender(localMAC, []AssignedAddr{{Addr: mustAddr("fd00::120"), Bits: 64}},
		[]Route{{Prefix: mustPrefix("fd00::/64")}})
	a := NewAdapter(fs)
	a.SetTUNIPv6Address(mustAddr("fd42:1::1"))
	a.ndp.Learn(mustAddr("fd00::81"), peerMAC)

	pkt := fakeIPv6TCP("fd42:1::1", "fd00::81")
	if err := a.SendIP(mustAddr("fd00::81"), pkt); err != nil {
		t.Fatal(err)
	}
	if len(fs.frames) != 1 {
		t.Fatalf("frames=%d want 1", len(fs.frames))
	}
	fr := fs.frames[0]
	src, ok := IPv6Src(fr.Data)
	if !ok || src != mustAddr("fd00::120") {
		t.Fatalf("SNAT source = %v, want fd00::120", src)
	}
	dst, _ := IPv6Dst(fr.Data)
	if dst != mustAddr("fd00::81") {
		t.Fatalf("SNAT destination = %v, want fd00::81", dst)
	}
	if !verifyIPv6TCPChecksum(fr.Data) {
		t.Fatal("IPv6 TCP checksum invalid after SNAT")
	}
	if src, _ := IPv6Src(pkt); src != mustAddr("fd42:1::1") {
		t.Fatal("SNAT mutated the caller packet")
	}
}

func TestAdapterIPv6NoSNATWhenUnset(t *testing.T) {
	localMAC := uint64(0x0a0000000001)
	peerMAC := uint64(0x123456789abc)
	fs := newFakeSender(localMAC, []AssignedAddr{{Addr: mustAddr("fd00::120"), Bits: 64}},
		[]Route{{Prefix: mustPrefix("fd00::/64")}})
	a := NewAdapter(fs)
	a.ndp.Learn(mustAddr("fd00::81"), peerMAC)

	pkt := fakeIPv6TCP("fd42:1::1", "fd00::81")
	if err := a.SendIP(mustAddr("fd00::81"), pkt); err != nil {
		t.Fatal(err)
	}
	if len(fs.frames) != 1 {
		t.Fatalf("frames=%d want 1", len(fs.frames))
	}
	src, _ := IPv6Src(fs.frames[0].Data)
	if src != mustAddr("fd42:1::1") {
		t.Fatalf("source rewritten without TUN IPv6: %v", src)
	}
	if !verifyIPv6TCPChecksum(fs.frames[0].Data) {
		t.Fatal("IPv6 TCP checksum invalid")
	}
}

func TestAdapterIPv6NoSNATWhenNetworkHasNoIPv6(t *testing.T) {
	localMAC := uint64(0x0a0000000001)
	peerMAC := uint64(0x123456789abc)
	fs := newFakeSender(localMAC, []AssignedAddr{{Addr: mustAddr("192.168.196.120"), Bits: 24}},
		[]Route{{Prefix: mustPrefix("fd00::/64")}})
	a := NewAdapter(fs)
	a.SetTUNIPv6Address(mustAddr("fd42:1::1"))
	a.ndp.Learn(mustAddr("fd00::81"), peerMAC)

	pkt := fakeIPv6TCP("fd42:1::1", "fd00::81")
	if err := a.SendIP(mustAddr("fd00::81"), pkt); err != nil {
		t.Fatal(err)
	}
	if len(fs.frames) != 1 {
		t.Fatalf("frames=%d want 1", len(fs.frames))
	}
	src, _ := IPv6Src(fs.frames[0].Data)
	if src != mustAddr("fd42:1::1") {
		t.Fatalf("source rewritten without network IPv6: %v", src)
	}
	if !verifyIPv6TCPChecksum(fs.frames[0].Data) {
		t.Fatal("IPv6 TCP checksum invalid")
	}
}

func TestAdapterIPv6NoSNATWhenAlreadyAssigned(t *testing.T) {
	localMAC := uint64(0x0a0000000001)
	peerMAC := uint64(0x123456789abc)
	fs := newFakeSender(localMAC, []AssignedAddr{{Addr: mustAddr("fd00::120"), Bits: 64}},
		[]Route{{Prefix: mustPrefix("fd00::/64")}})
	a := NewAdapter(fs)
	a.SetTUNIPv6Address(mustAddr("fd42:1::1"))
	a.ndp.Learn(mustAddr("fd00::81"), peerMAC)

	pkt := fakeIPv6TCP("fd00::120", "fd00::81")
	if err := a.SendIP(mustAddr("fd00::81"), pkt); err != nil {
		t.Fatal(err)
	}
	if len(fs.frames) != 1 {
		t.Fatalf("frames=%d want 1", len(fs.frames))
	}
	if !bytes.Equal(fs.frames[0].Data, pkt) {
		t.Fatal("already-assigned IPv6 packet was modified")
	}
	if !verifyIPv6TCPChecksum(fs.frames[0].Data) {
		t.Fatal("IPv6 TCP checksum invalid")
	}
}

func TestAdapterIPv6DNATInbound(t *testing.T) {
	localMAC := uint64(0x0a0000000001)
	peerMAC := uint64(0x123456789abc)
	fs := newFakeSender(localMAC, []AssignedAddr{{Addr: mustAddr("fd00::120"), Bits: 64}},
		[]Route{{Prefix: mustPrefix("fd00::/64")}})
	a := NewAdapter(fs)
	a.SetTUNIPv6Address(mustAddr("fd42:1::1"))

	var got []byte
	a.Out = func(pkt []byte) { got = pkt }

	in := fakeIPv6TCP("fd00::81", "fd00::120")
	a.HandleFrame(Frame{Nwid: fakeNWID, SrcMAC: peerMAC, DstMAC: localMAC, EtherType: EtherTypeIPv6, Data: in})
	if got == nil {
		t.Fatal("no packet forwarded to TUN")
	}
	dst, ok := IPv6Dst(got)
	if !ok || dst != mustAddr("fd42:1::1") {
		t.Fatalf("DNAT destination = %v, want fd42:1::1", dst)
	}
	if src, _ := IPv6Src(got); src != mustAddr("fd00::81") {
		t.Fatalf("DNAT source = %v, want fd00::81", src)
	}
	if !verifyIPv6TCPChecksum(got) {
		t.Fatal("IPv6 TCP checksum invalid after DNAT")
	}
}

func TestAdapterIPv6NoDNATForOtherDst(t *testing.T) {
	localMAC := uint64(0x0a0000000001)
	peerMAC := uint64(0x123456789abc)
	fs := newFakeSender(localMAC, []AssignedAddr{{Addr: mustAddr("fd00::120"), Bits: 64}},
		[]Route{{Prefix: mustPrefix("fd00::/64")}})
	a := NewAdapter(fs)
	a.SetTUNIPv6Address(mustAddr("fd42:1::1"))

	var got []byte
	a.Out = func(pkt []byte) { got = pkt }

	in := fakeIPv6TCP("fd00::81", "fd00::68")
	a.HandleFrame(Frame{Nwid: fakeNWID, SrcMAC: peerMAC, DstMAC: localMAC, EtherType: EtherTypeIPv6, Data: in})
	if got == nil {
		t.Fatal("no packet forwarded to TUN")
	}
	dst, _ := IPv6Dst(got)
	if dst != mustAddr("fd00::68") {
		t.Fatalf("unexpected rewrite: dst=%v", dst)
	}
	if !bytes.Equal(got, in) {
		t.Fatal("packet for another destination was modified")
	}
	if !verifyIPv6TCPChecksum(got) {
		t.Fatal("IPv6 TCP checksum invalid")
	}
}

func TestAdapterIPv6NoDNATWhenUnset(t *testing.T) {
	localMAC := uint64(0x0a0000000001)
	peerMAC := uint64(0x123456789abc)
	fs := newFakeSender(localMAC, []AssignedAddr{{Addr: mustAddr("fd00::120"), Bits: 64}},
		[]Route{{Prefix: mustPrefix("fd00::/64")}})
	a := NewAdapter(fs)

	var got []byte
	a.Out = func(pkt []byte) { got = pkt }

	in := fakeIPv6TCP("fd00::81", "fd00::120")
	a.HandleFrame(Frame{Nwid: fakeNWID, SrcMAC: peerMAC, DstMAC: localMAC, EtherType: EtherTypeIPv6, Data: in})
	if got == nil {
		t.Fatal("no packet forwarded to TUN")
	}
	if !bytes.Equal(got, in) {
		t.Fatal("packet modified without TUN IPv6 configured")
	}
}

func TestAdapterIPv6MultiNetworkSNATUsesOwningNetwork(t *testing.T) {
	fs := newFakeSenderMulti([]Snapshot{
		{
			Nwid: fakeNWID, Status: 1, Mac: 0x0a0000000001, MTU: 2800,
			Assigned: []AssignedAddr{{Addr: mustAddr("fd00:1::5"), Bits: 64}},
			Routes:   []Route{{Prefix: mustPrefix("fd00:1::/64")}},
		},
		{
			Nwid: fakeNWID2, Status: 1, Mac: 0x0b0000000002, MTU: 2800,
			Assigned: []AssignedAddr{{Addr: mustAddr("fd00:2::5"), Bits: 64}},
			Routes:   []Route{{Prefix: mustPrefix("fd00:2::/64")}},
		},
	})
	a := NewAdapter(fs)
	a.SetTUNIPv6Address(mustAddr("fd42:1::1"))
	a.ndp.Learn(mustAddr("fd00:1::9"), 0x123456789abc)
	a.ndp.Learn(mustAddr("fd00:2::9"), 0x987654321cba)

	if err := a.SendIP(mustAddr("fd00:1::9"), fakeIPv6TCP("fd42:1::1", "fd00:1::9")); err != nil {
		t.Fatal(err)
	}
	if err := a.SendIP(mustAddr("fd00:2::9"), fakeIPv6TCP("fd42:1::1", "fd00:2::9")); err != nil {
		t.Fatal(err)
	}
	if len(fs.frames) != 2 {
		t.Fatalf("frames=%d want 2", len(fs.frames))
	}
	f1, f2 := fs.frames[0], fs.frames[1]
	if f1.Nwid != fakeNWID || f1.SrcMAC != 0x0a0000000001 || f1.DstMAC != 0x123456789abc {
		t.Fatalf("frame1 identity wrong: net=%016x src=%012x dst=%012x", f1.Nwid, f1.SrcMAC, f1.DstMAC)
	}
	if src, _ := IPv6Src(f1.Data); src != mustAddr("fd00:1::5") {
		t.Fatalf("frame1 SNAT source = %v, want fd00:1::5", src)
	}
	if f2.Nwid != fakeNWID2 || f2.SrcMAC != 0x0b0000000002 || f2.DstMAC != 0x987654321cba {
		t.Fatalf("frame2 identity wrong: net=%016x src=%012x dst=%012x", f2.Nwid, f2.SrcMAC, f2.DstMAC)
	}
	if src, _ := IPv6Src(f2.Data); src != mustAddr("fd00:2::5") {
		t.Fatalf("frame2 SNAT source = %v, want fd00:2::5", src)
	}
	if !verifyIPv6TCPChecksum(f1.Data) || !verifyIPv6TCPChecksum(f2.Data) {
		t.Fatal("IPv6 TCP checksum invalid after multi-network SNAT")
	}
}

func TestAdapterIPv6MultiNetworkDNAT(t *testing.T) {
	fs := newFakeSenderMulti([]Snapshot{
		{
			Nwid: fakeNWID, Status: 1, Mac: 0x0a0000000001, MTU: 2800,
			Assigned: []AssignedAddr{{Addr: mustAddr("fd00:1::5"), Bits: 64}},
			Routes:   []Route{{Prefix: mustPrefix("fd00:1::/64")}},
		},
		{
			Nwid: fakeNWID2, Status: 1, Mac: 0x0b0000000002, MTU: 2800,
			Assigned: []AssignedAddr{{Addr: mustAddr("fd00:2::5"), Bits: 64}},
			Routes:   []Route{{Prefix: mustPrefix("fd00:2::/64")}},
		},
	})
	a := NewAdapter(fs)
	a.SetTUNIPv6Address(mustAddr("fd42:1::1"))
	var got []byte
	a.Out = func(pkt []byte) { got = pkt }

	in := fakeIPv6TCP("fd00:2::9", "fd00:2::5")
	a.HandleFrame(Frame{Nwid: fakeNWID2, SrcMAC: 0x987654321cba, DstMAC: 0x0b0000000002, EtherType: EtherTypeIPv6, Data: in})
	if got == nil {
		t.Fatal("no packet forwarded to TUN")
	}
	if dst, _ := IPv6Dst(got); dst != mustAddr("fd42:1::1") {
		t.Fatalf("DNAT destination = %v, want fd42:1::1", dst)
	}
	if !verifyIPv6TCPChecksum(got) {
		t.Fatal("IPv6 TCP checksum invalid after multi-network DNAT")
	}
}

func TestRewriteIPv6SrcDstUDPAndICMPv6Checksums(t *testing.T) {
	src, dst := mustAddr("fd42:1::1"), mustAddr("fd00::81")
	local := mustAddr("fd00::120")

	udp := fakeIPv6UDP("fd42:1::1", "fd00::81")
	out := rewriteIPv6SrcDst(udp, local, netip.Addr{})
	if out == nil {
		t.Fatal("rewriteIPv6SrcDst returned nil for UDP")
	}
	if got, _ := IPv6Src(out); got != local {
		t.Fatalf("UDP SNAT source = %v, want %v", got, local)
	}
	if ipv6PseudoSum(local, dst, 17, out[40:]) != 0xffff {
		t.Fatal("IPv6 UDP checksum invalid after rewrite")
	}
	if ipv6PseudoSum(src, dst, 17, udp[40:]) != 0xffff {
		t.Fatal("caller UDP packet mutated")
	}

	icmp := fakeIPv6ICMPEcho("fd00::81", "fd00::120")
	back := rewriteIPv6SrcDst(icmp, netip.Addr{}, mustAddr("fd42:1::1"))
	if back == nil {
		t.Fatal("rewriteIPv6SrcDst returned nil for ICMPv6")
	}
	if got, _ := IPv6Dst(back); got != mustAddr("fd42:1::1") {
		t.Fatalf("ICMPv6 DNAT destination = %v, want fd42:1::1", got)
	}
	if ipv6PseudoSum(mustAddr("fd00::81"), mustAddr("fd42:1::1"), 58, back[40:]) != 0xffff {
		t.Fatal("ICMPv6 checksum invalid after rewrite")
	}

	if rewriteIPv6SrcDst(fakeIPv4Ping("172.19.0.1", "192.168.196.81"), local, netip.Addr{}) != nil {
		t.Fatal("rewriteIPv6SrcDst must reject IPv4 packets")
	}
}

func TestRewriteIPv6SrcDstExtensionHeaderChecksum(t *testing.T) {
	s, d := mustAddr("fd42:1::1"), mustAddr("fd00::81")
	local := mustAddr("fd00::120")
	tcp := make([]byte, 28)
	tcp[0], tcp[1] = 0x30, 0x39
	tcp[2], tcp[3] = 0x00, 0x50
	tcp[12] = 0x50
	tcp[13] = 0x02
	cs := ipv6ChecksumFor(s, d, 6, tcp)
	tcp[16], tcp[17] = byte(cs>>8), byte(cs&0xff)

	hbh := make([]byte, 8)
	hbh[0] = 6
	hbh[1] = 0
	l4 := append(hbh, tcp...)
	pkt := buildIPv6Packet("fd42:1::1", "fd00::81", 0, l4)
	pkt[4], pkt[5] = byte(len(l4)>>8), byte(len(l4))

	out := rewriteIPv6SrcDst(pkt, local, netip.Addr{})
	if out == nil {
		t.Fatal("rewriteIPv6SrcDst returned nil")
	}
	if got, _ := IPv6Src(out); got != local {
		t.Fatalf("source = %v, want %v", got, local)
	}
	if ipv6PseudoSum(local, d, 6, out[48:]) != 0xffff {
		t.Fatal("TCP checksum behind extension header invalid after rewrite")
	}
}
