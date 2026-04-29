package main

import (
	"bufio"
	"encoding/json"
	"net"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func shortTempSocket(t *testing.T) string {
	t.Helper()
	dir, err := os.MkdirTemp("/tmp", "cb")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = os.RemoveAll(dir) })
	return filepath.Join(dir, "t.sock")
}

func TestAugmentEventAddsSource(t *testing.T) {
	input := `{"session_id":"abc","hook_type":"PreToolUse"}`
	out, err := augmentEvent(strings.NewReader(input), "claude", "/dev/ttys001", map[string]string{"PWD": "/tmp"})
	if err != nil {
		t.Fatal(err)
	}
	var decoded map[string]any
	if err := json.Unmarshal(out, &decoded); err != nil {
		t.Fatal(err)
	}
	if decoded["cli_source"] != "claude" {
		t.Errorf("expected cli_source=claude, got %v", decoded["cli_source"])
	}
	if decoded["_tty"] != "/dev/ttys001" {
		t.Errorf("expected _tty=/dev/ttys001, got %v", decoded["_tty"])
	}
	env, ok := decoded["_env"].(map[string]any)
	if !ok || env["PWD"] != "/tmp" {
		t.Errorf("expected _env.PWD=/tmp, got %v", decoded["_env"])
	}
	if decoded["session_id"] != "abc" {
		t.Errorf("original fields should be preserved, got %v", decoded["session_id"])
	}
}

func TestAugmentEventEmptyInputFails(t *testing.T) {
	_, err := augmentEvent(strings.NewReader(""), "claude", "", nil)
	if err == nil {
		t.Error("expected error on empty input")
	}
}

func TestAugmentEventMalformedJSON(t *testing.T) {
	_, err := augmentEvent(strings.NewReader(`{not json`), "claude", "", nil)
	if err == nil {
		t.Error("expected unmarshal error")
	}
}

func TestForwardToSocketReturnsAllow(t *testing.T) {
	sockPath := shortTempSocket(t)
	t.Setenv("CLAUDEBAR_SOCKET", sockPath)

	l, err := net.Listen("unix", sockPath)
	if err != nil {
		t.Fatal(err)
	}
	defer l.Close()

	go func() {
		c, _ := l.Accept()
		defer c.Close()
		r := bufio.NewReader(c)
		_, _ = r.ReadBytes('\n')
		_, _ = c.Write([]byte(`{"decision":"allow"}` + "\n"))
	}()

	err = forward([]byte(`{"hook_type":"PreToolUse"}`))
	if err != nil {
		t.Errorf("expected allow (nil error), got %v", err)
	}
}

func TestForwardDenyReturnsError(t *testing.T) {
	sockPath := shortTempSocket(t)
	t.Setenv("CLAUDEBAR_SOCKET", sockPath)

	l, err := net.Listen("unix", sockPath)
	if err != nil {
		t.Fatal(err)
	}
	defer l.Close()

	go func() {
		c, _ := l.Accept()
		defer c.Close()
		_, _ = bufio.NewReader(c).ReadBytes('\n')
		_, _ = c.Write([]byte(`{"decision":"deny"}` + "\n"))
	}()

	err = forward([]byte(`{}`))
	if err == nil {
		t.Error("expected error for deny")
	}
}

func TestForwardNoServerReturnsNil(t *testing.T) {
	sockPath := shortTempSocket(t)
	t.Setenv("CLAUDEBAR_SOCKET", sockPath)

	err := forward([]byte(`{}`))
	if err != nil {
		t.Errorf("expected nil when app not running, got %v", err)
	}
}

func TestForwardMalformedResponseReturnsNil(t *testing.T) {
	sockPath := shortTempSocket(t)
	t.Setenv("CLAUDEBAR_SOCKET", sockPath)

	l, err := net.Listen("unix", sockPath)
	if err != nil {
		t.Fatal(err)
	}
	defer l.Close()

	go func() {
		c, _ := l.Accept()
		defer c.Close()
		_, _ = bufio.NewReader(c).ReadBytes('\n')
		_, _ = c.Write([]byte("not json\n"))
	}()

	err = forward([]byte(`{}`))
	if err != nil {
		t.Errorf("expected nil on malformed response, got %v", err)
	}
}
