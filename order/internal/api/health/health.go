package health

import (
	"encoding/json"
	"fmt"
	"net/http"
	"os"

	"order/internal/metrics"
)

type Handler struct{}

func NewHandler() *Handler {
	return &Handler{}
}

func Version() string {
	if v := os.Getenv("APP_VERSION"); v != "" {
		return v
	}
	return "dev"
}

func Host() string {
	host, err := os.Hostname()
	if err != nil || host == "" {
		return "unknown"
	}
	return host
}

func (h *Handler) HealthCheck(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	w.Header().Set("X-App-Version", Version())
	w.WriteHeader(http.StatusOK)
	_ = json.NewEncoder(w).Encode(map[string]string{
		"status":  "UP",
		"version": Version(),
		"host":    Host(),
	})
}

// VersionInfo — короткий ответ для генератора трафика: какой под и какая версия ответили.
func (h *Handler) VersionInfo(w http.ResponseWriter, r *http.Request) {
	version := Version()
	metrics.IncVersionRequest(version)

	w.Header().Set("Content-Type", "text/plain; charset=utf-8")
	w.Header().Set("X-App-Version", version)
	_, _ = fmt.Fprintf(w, "Host: %s, Version: %s\n", Host(), version)
}
