//go:build cgo

package zerotier

func init() {
	statusRuntimeProvider = statusWithEngine
}

func statusWithEngine(homeDir string) Status {
	cfg, err := LoadConfig(homeDir)
	if err != nil {
		cfg = nil
	}
	runtime := statusRuntime{engineState: EngineStateStopped}
	if eng := currentEngine(); eng != nil {
		state := eng.getState()
		runtime.engineState = state.String()
		runtime.running = state == StateRunning
		runtime.nodeID = eng.nodeAddress()
		runtime.port = eng.boundPort()
		runtime.snapshots = eng.Snapshots()
	}
	return buildStatus(cfg, ActiveRouteMode(), runtime)
}
