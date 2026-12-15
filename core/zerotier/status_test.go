package zerotier

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
)

func TestNetworkStatusName(t *testing.T) {
	cases := []struct {
		code int
		want string
	}{
		{NetworkStatusRequestingConfiguration, "REQUESTING_CONFIGURATION"},
		{NetworkStatusOK, "OK"},
		{NetworkStatusAccessDenied, "ACCESS_DENIED"},
		{NetworkStatusNotFound, "NOT_FOUND"},
		{NetworkStatusPortError, "PORT_ERROR"},
		{NetworkStatusClientTooOld, "CLIENT_TOO_OLD"},
		{NetworkStatusAuthenticationRequired, "AUTHENTICATION_REQUIRED"},
		{-1, "UNKNOWN"},
		{99, "UNKNOWN"},
	}
	for _, c := range cases {
		if got := NetworkStatusName(c.code); got != c.want {
			t.Errorf("NetworkStatusName(%d) = %q, want %q", c.code, got, c.want)
		}
	}
}

func TestBuildStatusFormatsSortedNetworks(t *testing.T) {
	cfg := &Config{
		NetworkIDs:      []string{"b6079f73c6c0eb31", "8056c2e21c000001"},
		UseCustomPlanet: true,
		RouteMode:       RouteModeZerotier,
	}
	runtime := statusRuntime{
		engineState: EngineStateRunning,
		running:     true,
		nodeID:      0x123456789a,
		port:        9994,
		snapshots: []Snapshot{
			{
				Nwid:     0x8056c2e21c000001,
				Status:   NetworkStatusOK,
				Mac:      0x0a1478050001,
				MTU:      2800,
				Assigned: []AssignedAddr{{Addr: mustAddr("10.147.20.5"), Bits: 24}},
				Routes: []Route{
					{
						Prefix: mustPrefix("192.168.196.0/24"),
						Via:    mustAddr("10.147.20.1"),
						Metric: 10,
					},
					{
						Prefix: mustPrefix("10.0.0.0/8"),
						Metric: 1,
					},
				},
			},
			{
				Nwid:   0x1234,
				Status: NetworkStatusAccessDenied,
			},
		},
	}

	status := buildStatus(cfg, RouteModeZerotier, runtime)
	if !status.Enabled || !status.CustomPlanet || !status.FallbackDirect {
		t.Fatalf("unexpected flags: %+v", status)
	}
	if status.RouteMode != "zerotier" {
		t.Fatalf("routeMode = %q, want zerotier", status.RouteMode)
	}
	if status.EngineState != EngineStateRunning || !status.Running {
		t.Fatalf("engine state mismatch: %+v", status)
	}
	if status.NodeID != "123456789a" {
		t.Fatalf("nodeId = %q, want 123456789a", status.NodeID)
	}
	if status.Port != 9994 {
		t.Fatalf("port = %d, want 9994", status.Port)
	}
	if len(status.Networks) != 2 {
		t.Fatalf("networks = %d, want 2", len(status.Networks))
	}
	if status.Networks[0].Nwid != "0000000000001234" {
		t.Fatalf("networks not sorted by nwid: first = %q", status.Networks[0].Nwid)
	}
	if status.Networks[0].StatusName != "ACCESS_DENIED" {
		t.Fatalf("statusName = %q", status.Networks[0].StatusName)
	}
	if status.Networks[0].Assigned == nil || status.Networks[0].Routes == nil {
		t.Fatalf("empty slices must not be nil: %+v", status.Networks[0])
	}
	n := status.Networks[1]
	if n.Nwid != "8056c2e21c000001" || n.Status != 1 || n.StatusName != "OK" {
		t.Fatalf("network status mismatch: %+v", n)
	}
	if n.Mac != "0a1478050001" || n.MTU != 2800 {
		t.Fatalf("network mac/mtu mismatch: %+v", n)
	}
	if len(n.Assigned) != 1 || n.Assigned[0] != "10.147.20.5/24" {
		t.Fatalf("assigned mismatch: %+v", n.Assigned)
	}
	if len(n.Routes) != 2 {
		t.Fatalf("routes = %d, want 2", len(n.Routes))
	}
	if n.Routes[0].Target != "192.168.196.0/24" || n.Routes[0].Via == nil ||
		*n.Routes[0].Via != "10.147.20.1" || n.Routes[0].Metric != 10 {
		t.Fatalf("route 0 mismatch: %+v", n.Routes[0])
	}
	if n.Routes[1].Target != "10.0.0.0/8" || n.Routes[1].Via != nil ||
		n.Routes[1].Metric != 1 {
		t.Fatalf("route 1 mismatch: %+v", n.Routes[1])
	}
}

func TestStatusJSONContract(t *testing.T) {
	status := buildStatus(nil, RouteModeCoexist, statusRuntime{
		engineState: EngineStateStopped,
	})
	data, err := json.Marshal(status)
	if err != nil {
		t.Fatal(err)
	}
	var decoded map[string]any
	if err := json.Unmarshal(data, &decoded); err != nil {
		t.Fatal(err)
	}
	for _, key := range []string{
		"enabled",
		"routeMode",
		"engineState",
		"running",
		"nodeId",
		"port",
		"customPlanet",
		"fallbackDirect",
		"networks",
	} {
		if _, ok := decoded[key]; !ok {
			t.Errorf("missing JSON field %q in %s", key, data)
		}
	}
	networks, ok := decoded["networks"].([]any)
	if !ok || len(networks) != 0 {
		t.Fatalf("networks must be an empty array, got %#v", decoded["networks"])
	}
	if decoded["fallbackDirect"] != false {
		t.Fatalf("fallbackDirect = %v, want false", decoded["fallbackDirect"])
	}
}

func TestStatusNetworkJSONUsesNullVia(t *testing.T) {
	status := buildStatus(nil, RouteModeClash, statusRuntime{
		snapshots: []Snapshot{{
			Nwid:   0xb6079f73c6c0eb31,
			Status: NetworkStatusOK,
			Routes: []Route{{Prefix: mustPrefix("192.168.196.0/24"), Metric: 5}},
		}},
	})
	data, err := json.Marshal(status)
	if err != nil {
		t.Fatal(err)
	}
	var decoded struct {
		Networks []struct {
			Nwid       string   `json:"nwid"`
			Status     int      `json:"status"`
			StatusName string   `json:"statusName"`
			Mac        string   `json:"mac"`
			MTU        int      `json:"mtu"`
			Assigned   []string `json:"assigned"`
			Routes     []struct {
				Target string  `json:"target"`
				Via    *string `json:"via"`
				Metric int     `json:"metric"`
			} `json:"routes"`
		} `json:"networks"`
	}
	if err := json.Unmarshal(data, &decoded); err != nil {
		t.Fatal(err)
	}
	if len(decoded.Networks) != 1 {
		t.Fatalf("networks = %d, want 1", len(decoded.Networks))
	}
	n := decoded.Networks[0]
	if n.Assigned == nil || n.Routes == nil {
		t.Fatalf("assigned/routes must be arrays: %s", data)
	}
	if n.Routes[0].Via != nil {
		t.Fatalf("via must be null when empty, got %v", n.Routes[0].Via)
	}
	if n.Mac != "000000000000" {
		t.Fatalf("mac = %q, want padded zeros", n.Mac)
	}
}

func TestGetStatusUnconfigured(t *testing.T) {
	SetActiveRouteMode(RouteModeCoexist)
	defer SetActiveRouteMode(RouteModeCoexist)

	dir := t.TempDir()
	status := GetStatus(dir)
	if status.Enabled {
		t.Fatal("missing config must be disabled")
	}
	if status.EngineState != EngineStateStopped || status.Running {
		t.Fatalf("expected STOPPED engine, got %+v", status)
	}
	if status.RouteMode == "" {
		t.Fatal("routeMode must never be empty")
	}
	if status.Networks == nil || len(status.Networks) != 0 {
		t.Fatalf("networks must be an empty slice, got %#v", status.Networks)
	}
	if status.NodeID != "" || status.Port != 0 {
		t.Fatalf("stopped engine must report empty nodeId/zero port: %+v", status)
	}
}

func TestGetStatusReadsConfigAndActiveMode(t *testing.T) {
	dir := t.TempDir()
	raw := []byte(`{"network-ids":["b6079f73c6c0eb31"],"route-mode":"zerotier","use-custom-planet":true,"port":9993}`)
	if err := os.WriteFile(filepath.Join(dir, ConfigFileName), raw, 0o644); err != nil {
		t.Fatal(err)
	}
	SetActiveRouteMode(RouteModeZerotier)
	defer SetActiveRouteMode(RouteModeCoexist)

	status := GetStatus(dir)
	if !status.Enabled || !status.CustomPlanet {
		t.Fatalf("config flags not mapped: %+v", status)
	}
	if status.RouteMode != "zerotier" || !status.FallbackDirect {
		t.Fatalf("active route mode not mapped: %+v", status)
	}

	SetActiveRouteMode(RouteModeClash)
	status = GetStatus(dir)
	if status.RouteMode != "clash" || status.FallbackDirect {
		t.Fatalf("clash mode must not report fallbackDirect: %+v", status)
	}
}

func TestGetStatusMalformedConfigStillReturnsStatus(t *testing.T) {
	dir := t.TempDir()
	if err := os.WriteFile(filepath.Join(dir, ConfigFileName), []byte("{"), 0o644); err != nil {
		t.Fatal(err)
	}
	status := GetStatus(dir)
	if status.Enabled {
		t.Fatal("malformed config must report disabled")
	}
	if status.EngineState != EngineStateStopped || status.Networks == nil {
		t.Fatalf("malformed config must still return a complete status: %+v", status)
	}
}
