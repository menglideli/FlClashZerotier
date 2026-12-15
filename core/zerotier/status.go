package zerotier

import (
	"fmt"
	"net/netip"
	"sort"
)

const (
	EngineStateStopped  = "STOPPED"
	EngineStateStarting = "STARTING"
	EngineStateRunning  = "RUNNING"
	EngineStateStopping = "STOPPING"
)

const (
	NetworkStatusRequestingConfiguration = 0
	NetworkStatusOK                      = 1
	NetworkStatusAccessDenied            = 2
	NetworkStatusNotFound                = 3
	NetworkStatusPortError               = 4
	NetworkStatusClientTooOld            = 5
	NetworkStatusAuthenticationRequired  = 6
)

type Status struct {
	Enabled        bool            `json:"enabled"`
	RouteMode      string          `json:"routeMode"`
	EngineState    string          `json:"engineState"`
	Running        bool            `json:"running"`
	NodeID         string          `json:"nodeId"`
	Port           int             `json:"port"`
	CustomPlanet   bool            `json:"customPlanet"`
	FallbackDirect bool            `json:"fallbackDirect"`
	Networks       []NetworkStatus `json:"networks"`
}

type NetworkStatus struct {
	Nwid       string        `json:"nwid"`
	Status     int           `json:"status"`
	StatusName string        `json:"statusName"`
	Mac        string        `json:"mac"`
	MTU        int           `json:"mtu"`
	Assigned   []string      `json:"assigned"`
	Routes     []RouteStatus `json:"routes"`
}

type RouteStatus struct {
	Target string  `json:"target"`
	Via    *string `json:"via"`
	Metric int     `json:"metric"`
}

type statusRuntime struct {
	engineState string
	running     bool
	nodeID      uint64
	port        int
	snapshots   []Snapshot
}

var statusRuntimeProvider = func(homeDir string) Status {
	cfg, err := LoadConfig(homeDir)
	if err != nil {
		cfg = nil
	}
	return buildStatus(cfg, ActiveRouteMode(), statusRuntime{
		engineState: EngineStateStopped,
	})
}

func GetStatus(homeDir string) Status {
	return statusRuntimeProvider(homeDir)
}

func NetworkStatusName(code int) string {
	switch code {
	case NetworkStatusRequestingConfiguration:
		return "REQUESTING_CONFIGURATION"
	case NetworkStatusOK:
		return "OK"
	case NetworkStatusAccessDenied:
		return "ACCESS_DENIED"
	case NetworkStatusNotFound:
		return "NOT_FOUND"
	case NetworkStatusPortError:
		return "PORT_ERROR"
	case NetworkStatusClientTooOld:
		return "CLIENT_TOO_OLD"
	case NetworkStatusAuthenticationRequired:
		return "AUTHENTICATION_REQUIRED"
	default:
		return "UNKNOWN"
	}
}

func buildStatus(cfg *Config, routeMode RouteMode, runtime statusRuntime) Status {
	mode := string(routeMode)
	if mode == "" {
		mode = string(RouteModeCoexist)
	}
	state := runtime.engineState
	if state == "" {
		state = EngineStateStopped
	}
	nodeID := ""
	if runtime.nodeID != 0 {
		nodeID = fmt.Sprintf("%010x", runtime.nodeID)
	}
	snaps := append([]Snapshot(nil), runtime.snapshots...)
	sort.SliceStable(snaps, func(i, j int) bool {
		return snaps[i].Nwid < snaps[j].Nwid
	})
	networks := make([]NetworkStatus, 0, len(snaps))
	for _, snap := range snaps {
		assigned := make([]string, 0, len(snap.Assigned))
		for _, addr := range snap.Assigned {
			if !addr.Addr.IsValid() || addr.Bits < 0 || addr.Bits > addr.Addr.BitLen() {
				continue
			}
			assigned = append(
				assigned,
				netip.PrefixFrom(addr.Addr, addr.Bits).String(),
			)
		}
		routes := make([]RouteStatus, 0, len(snap.Routes))
		for _, route := range snap.Routes {
			target := ""
			if route.Prefix.IsValid() {
				target = route.Prefix.String()
			}
			var via *string
			if route.Via.IsValid() {
				value := route.Via.String()
				via = &value
			}
			routes = append(routes, RouteStatus{
				Target: target,
				Via:    via,
				Metric: int(route.Metric),
			})
		}
		networks = append(networks, NetworkStatus{
			Nwid:       fmt.Sprintf("%016x", snap.Nwid),
			Status:     snap.Status,
			StatusName: NetworkStatusName(snap.Status),
			Mac:        fmt.Sprintf("%012x", snap.Mac),
			MTU:        snap.MTU,
			Assigned:   assigned,
			Routes:     routes,
		})
	}
	return Status{
		Enabled:        cfg.Enabled(),
		RouteMode:      mode,
		EngineState:    state,
		Running:        runtime.running && state == EngineStateRunning,
		NodeID:         nodeID,
		Port:           runtime.port,
		CustomPlanet:   cfg != nil && cfg.UseCustomPlanet,
		FallbackDirect: mode == string(RouteModeZerotier),
		Networks:       networks,
	}
}
