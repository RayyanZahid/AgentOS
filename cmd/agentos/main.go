// cmd/agentos/main.go
package main

import (
	"fmt"
	"os"
	"os/signal"
	"syscall"

	"github.com/hackathon/agentos/internal/boot"
)

func main() {
	// Run the boot loading sequence (green text, 300ms per line, clear screen first)
	boot.RunLoadingSequence()

	// Handle signals for clean shutdown (BusyBox init sends SIGTERM on shutdown)
	sigChan := make(chan os.Signal, 1)
	signal.Notify(sigChan, syscall.SIGTERM, syscall.SIGINT)

	// Block until signal received -- BusyBox init will respawn if this exits
	sig := <-sigChan
	fmt.Printf("\n%s%sShutting down (received %s)...%s\n", boot.Green, boot.Bold, sig, boot.Reset)
}
