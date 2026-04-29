package main

import (
	"fmt"
	"os"
	"syscall"
)

const hookVersion = "0.1.0"

func collectEnv() map[string]string {
	keys := []string{"PWD", "TMUX", "TMUX_PANE", "TERM", "TERM_PROGRAM"}
	out := make(map[string]string, len(keys))
	for _, k := range keys {
		if v := os.Getenv(k); v != "" {
			out[k] = v
		}
	}
	return out
}

func detectTTY() string {
	for _, fd := range []int{0, 1, 2} {
		var stat syscall.Stat_t
		if err := syscall.Fstat(fd, &stat); err != nil {
			continue
		}
		if stat.Mode&syscall.S_IFCHR == 0 {
			continue
		}
		link, err := os.Readlink(fmt.Sprintf("/dev/fd/%d", fd))
		if err != nil {
			continue
		}
		if len(link) > 0 && link[0] == '/' {
			return link
		}
	}
	return ""
}
