// internal/boot/loading.go
package boot

import (
	"fmt"
	"time"
)

const (
	// ANSI escape codes for green-on-black terminal aesthetic
	Green = "\033[32m"
	Bold  = "\033[1m"
	Reset = "\033[0m"
	Clear = "\033[2J\033[H"

	// Minimum display time per loading line (user decision: 300ms)
	MinDisplayTime = 300 * time.Millisecond
)

// loadingSteps defines the boot loading sequence (user decision: these exact 4 lines)
var loadingSteps = []string{
	"Initializing agent runtime...",
	"Loading data layer...",
	"Starting services...",
	"AgentOS ready.",
}

// PrintStatus prints a single green status line with bold formatting
func PrintStatus(msg string) {
	fmt.Printf("%s%s> %s%s\n", Green, Bold, msg, Reset)
}

// RunLoadingSequence clears the screen and displays the progressive boot loading sequence.
// Each line displays for at least MinDisplayTime (300ms) per user decision.
// This is the user-facing boot experience -- green text on black, hacker OS aesthetic.
func RunLoadingSequence() {
	// Clear screen of any residual boot messages (kernel output, init messages)
	fmt.Print(Clear)

	for _, step := range loadingSteps {
		PrintStatus(step)
		time.Sleep(MinDisplayTime)
	}

	// Print welcome message after loading completes
	fmt.Printf("\n%s%sWelcome to AgentOS.%s\n\n", Green, Bold, Reset)
}
