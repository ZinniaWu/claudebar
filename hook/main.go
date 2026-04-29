package main

import (
	"encoding/json"
	"fmt"
	"io"
	"os"
)

func main() {
	source := flagValue("--source", "claude")
	tty := detectTTY()
	env := collectEnv()

	payload, err := augmentEvent(os.Stdin, source, tty, env)
	if err != nil {
		fmt.Fprintln(os.Stderr, "cb-hook: read input:", err)
		os.Exit(0)
	}

	if err := forward(payload); err != nil {
		fmt.Fprintln(os.Stderr, "cb-hook: forward:", err)
		os.Exit(0)
	}
}

func augmentEvent(r io.Reader, source, tty string, env map[string]string) ([]byte, error) {
	data, err := io.ReadAll(r)
	if err != nil {
		return nil, err
	}
	if len(data) == 0 {
		return nil, fmt.Errorf("empty stdin")
	}
	var obj map[string]any
	if err := json.Unmarshal(data, &obj); err != nil {
		return nil, err
	}
	// cb-hook owns these keys and always overwrites any upstream values.
	obj["cli_source"] = source
	obj["_hook_version"] = hookVersion
	if tty != "" {
		obj["_tty"] = tty
	}
	if len(env) > 0 {
		obj["_env"] = env
	}
	return json.Marshal(obj)
}

func flagValue(name, fallback string) string {
	args := os.Args[1:]
	for i, a := range args {
		if a == name && i+1 < len(args) {
			return args[i+1]
		}
	}
	return fallback
}

// forward is implemented in Task 4 (forward.go). Stub for now.
func forward(payload []byte) error {
	return nil
}
