package main

import (
	"bufio"
	"encoding/json"
	"fmt"
	"net"
	"os"
	"path/filepath"
	"time"
)

type response struct {
	Decision string `json:"decision"`
}

// hookTypeOf extracts hook_type from an already-augmented payload.
func hookTypeOf(payload []byte) string {
	var obj map[string]any
	if err := json.Unmarshal(payload, &obj); err != nil {
		return ""
	}
	s, _ := obj["hook_type"].(string)
	return s
}

func forward(payload []byte) error {
	sockPath := os.Getenv("CLAUDEBAR_SOCKET")
	if sockPath == "" {
		home, err := os.UserHomeDir()
		if err != nil {
			return nil
		}
		sockPath = filepath.Join(home, ".claudebar", "run", "app.sock")
	}

	conn, err := net.DialTimeout("unix", sockPath, 2*time.Second)
	if err != nil {
		return nil
	}
	defer conn.Close()

	_ = conn.SetDeadline(time.Now().Add(60 * time.Second))

	if _, err := conn.Write(payload); err != nil {
		return nil
	}
	if _, err := conn.Write([]byte{'\n'}); err != nil {
		return nil
	}

	r := bufio.NewReader(conn)
	line, err := r.ReadBytes('\n')
	if err != nil {
		return nil
	}

	var resp response
	if err := json.Unmarshal(line, &resp); err != nil {
		return nil
	}

	// For PermissionRequest, Claude Code reads stdout for the decision and
	// skips its own terminal UI entirely. Schema (from Claude Code internals):
	//   { "hookSpecificOutput": {
	//       "hookEventName": "PermissionRequest",
	//       "decision": { "behavior": "allow" | "deny", "message"?: string }
	//   }}
	if hookTypeOf(payload) == "PermissionRequest" {
		var behavior string
		switch resp.Decision {
		case "deny":
			behavior = "deny"
		default:
			behavior = "allow"
		}
		out := map[string]any{
			"hookSpecificOutput": map[string]any{
				"hookEventName": "PermissionRequest",
				"decision": map[string]any{
					"behavior": behavior,
				},
			},
		}
		if behavior == "deny" {
			decision := out["hookSpecificOutput"].(map[string]any)["decision"].(map[string]any)
			decision["message"] = "Denied by ClaudeBar"
			// Stops the entire agent turn so Claude won't retry with another tool.
			decision["interrupt"] = true
		}
		if b, err := json.Marshal(out); err == nil {
			os.Stdout.Write(b)
			os.Stdout.Write([]byte{'\n'})
		}
		// Exit 0 even for deny — the schema-encoded stdout response is what
		// blocks the operation. Non-zero exit causes schema validation errors.
		return nil
	}

	if resp.Decision == "deny" {
		return fmt.Errorf("denied")
	}
	return nil
}
