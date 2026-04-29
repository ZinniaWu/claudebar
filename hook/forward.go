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

	switch resp.Decision {
	case "allow", "always":
		return nil
	case "deny":
		return fmt.Errorf("denied")
	default:
		return nil
	}
}
