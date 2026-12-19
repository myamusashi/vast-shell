package qmlformat

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

const qmlformatSettingsFile = ".qmlformat.ini"

// ExecutableNotFoundError reports that the qmlformat binary could not be located.
type ExecutableNotFoundError struct {
	Executable string
}

func (e *ExecutableNotFoundError) Error() string {
	return fmt.Sprintf("qmlformat executable `%s` was not found on PATH; install Qt's qmlformat or set QMLFORMAT_PATH", e.Executable)
}

// QmlformatExitError reports a non-zero exit from Qt's qmlformat.
type QmlformatExitError struct {
	ExitCode int
	Stderr   string
}

func (e *QmlformatExitError) Error() string {
	return fmt.Sprintf("qmlformat failed with exit code %d: %s", e.ExitCode, e.Stderr)
}

// ResolveExecutable returns QMLFORMAT_PATH if set, otherwise "qmlformat".
func ResolveExecutable() string {
	if exe := os.Getenv("QMLFORMAT_PATH"); exe != "" {
		return exe
	}
	return "qmlformat"
}

// QmlformatAvailable reports whether qmlformat can be executed with --version.
func QmlformatAvailable(ctx context.Context) bool {
	cmd := exec.CommandContext(ctx, ResolveExecutable(), "--version")
	return cmd.Run() == nil
}

// DiscoverSettings walks upward from filePath's absolute parent directory for `.qmlformat.ini`.
// It returns "" when an explicit settings file is given or --ignore-settings is active.
func DiscoverSettings(filePath, explicitSettings string, ignoreSettings bool) string {
	if explicitSettings != "" || ignoreSettings {
		return ""
	}
	absPath, err := filepath.Abs(filePath)
	if err != nil {
		absPath = filePath
	}
	dir := filepath.Dir(absPath)
	for {
		candidate := filepath.Join(dir, qmlformatSettingsFile)
		if info, statErr := os.Stat(candidate); statErr == nil && !info.IsDir() {
			return candidate
		}
		parent := filepath.Dir(dir)
		if parent == dir {
			break
		}
		dir = parent
	}
	return ""
}

// RunQmlformat formats source through Qt's qmlformat binary using a temporary input file.
func RunQmlformat(ctx context.Context, source string, forwardedArgs []string) (string, error) {
	executable := ResolveExecutable()

	tmpDir, err := os.MkdirTemp("", "vastctl-fmt-*")
	if err != nil {
		return "", fmt.Errorf("could not create temp directory for `%s`: %w", executable, err)
	}
	defer func() { _ = os.RemoveAll(tmpDir) }()

	inputPath := filepath.Join(tmpDir, "input.qml")
	if err := os.WriteFile(inputPath, []byte(source), 0o600); err != nil {
		return "", fmt.Errorf("could not write temp input for `%s`: %w", executable, err)
	}

	args := make([]string, 0, len(forwardedArgs)+1)
	args = append(args, forwardedArgs...)
	args = append(args, inputPath)

	cmd := exec.CommandContext(ctx, executable, args...)
	var stdout, stderr bytes.Buffer
	cmd.Stdout = &stdout
	cmd.Stderr = &stderr

	if err := cmd.Run(); err != nil {
		if errors.Is(err, exec.ErrNotFound) || errors.Is(err, os.ErrNotExist) {
			return "", &ExecutableNotFoundError{Executable: executable}
		}
		var exitErr *exec.ExitError
		if errors.As(err, &exitErr) {
			msg := stderr.String()
			if strings.TrimSpace(msg) == "" {
				msg = "qmlformat reported no diagnostics"
			}
			return "", &QmlformatExitError{
				ExitCode: exitErr.ExitCode(),
				Stderr:   msg,
			}
		}
		return "", fmt.Errorf("could not run qmlformat executable `%s`: %w", executable, err)
	}

	return stdout.String(), nil
}
