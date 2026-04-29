package main

import (
	"encoding/json"
	"strings"
	"testing"
)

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
