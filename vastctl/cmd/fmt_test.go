package cmd

import (
	"bytes"
	"context"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/myamusashi/vast-shell/vastctl/internal/qmlformat"
)

func runFmtWithStderr(t *testing.T, args ...string) (string, string, error) {
	t.Helper()
	resetFlags(t)

	cmdOut := new(syncBuffer)
	var errBuf bytes.Buffer
	rootCmd.SetOut(cmdOut)
	rootCmd.SetErr(&errBuf)
	rootCmd.SilenceUsage = true
	rootCmd.SilenceErrors = true
	rootCmd.SetArgs(append([]string{"fmt"}, args...))

	var err error
	stdout := captureStdout(t, func() { err = rootCmd.Execute() })
	return stdout + cmdOut.String(), errBuf.String(), err
}

func TestFmtValidationErrors(t *testing.T) {
	dir := t.TempDir()
	qmlFile := filepath.Join(dir, "sample.qml")
	if err := os.WriteFile(qmlFile, []byte("Item {\n    id: root\n}\n"), 0o644); err != nil {
		t.Fatal(err)
	}

	tests := []struct {
		name      string
		args      []string
		wantParts []string
	}{
		{
			name:      "no input files",
			args:      []string{},
			wantParts: []string{"no input files"},
		},
		{
			name:      "missing positional file",
			args:      []string{"/nonexistent/missing.qml"},
			wantParts: []string{"/nonexistent/missing.qml", "is not a file"},
		},
		{
			name:      "qml file passed to --files",
			args:      []string{"--files", qmlFile},
			wantParts: []string{"is not a valid file list", "one path per line"},
		},
		{
			name:      "zero jobs rejected",
			args:      []string{"--jobs", "0", qmlFile},
			wantParts: []string{"--jobs", ">= 1"},
		},
		{
			name:      "invalid semicolon rule",
			args:      []string{"--semicolon-rule", "never", qmlFile},
			wantParts: []string{"--semicolon-rule", "always"},
		},
		{
			name:      "invalid newline",
			args:      []string{"--newline", "dos", qmlFile},
			wantParts: []string{"--newline", "unix"},
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			_, _, err := runFmtWithStderr(t, tc.args...)
			wantError(t, err, tc.wantParts...)
		})
	}
}

func TestFmtMissingExecutable(t *testing.T) {
	dir := t.TempDir()
	qmlFile := filepath.Join(dir, "sample.qml")
	if err := os.WriteFile(qmlFile, []byte("Item {}\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	t.Setenv("QMLFORMAT_PATH", "/nonexistent/qmlformat")

	_, stderr, err := runFmtWithStderr(t, "--no-cache", qmlFile)
	if err == nil {
		t.Fatal("expected failure when qmlformat executable is missing")
	}
	if !strings.Contains(stderr, "/nonexistent/qmlformat") || !strings.Contains(stderr, "was not found") {
		t.Errorf("stderr %q does not report missing executable", stderr)
	}
}

func TestFmtEndToEndWithQmlformat(t *testing.T) {
	if !qmlformat.QmlformatAvailable(context.Background()) {
		t.Skip("qmlformat not available on PATH")
	}

	dir := t.TempDir()
	src := "import QtQuick\n\nItem {\n    id: root\n    required property var model\n    signal clicked\n}\n"
	path := filepath.Join(dir, "sample.qml")
	if err := os.WriteFile(path, []byte(src), 0o644); err != nil {
		t.Fatal(err)
	}

	// --check detects unformatted file
	_, stderr, err := runFmtWithStderr(t, "--no-cache", "--check", path)
	if err == nil {
		t.Fatal("expected --check to fail before formatting")
	}
	if !strings.Contains(stderr, "would reformat") {
		t.Errorf("stderr %q missing 'would reformat'", stderr)
	}

	// --inplace formats file
	_, _, err = runFmtWithStderr(t, "--no-cache", "-i", path)
	if err != nil {
		t.Fatalf("-i failed: %v", err)
	}
	written, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(written), "signal                clicked") {
		t.Errorf("written file not aligned:\n%s", string(written))
	}

	// --check succeeds after -i
	_, stderr, err = runFmtWithStderr(t, "--no-cache", "--check", path)
	if err != nil {
		t.Fatalf("--check failed after -i: %v (stderr=%q)", err, stderr)
	}

	// --no-align skips alignment
	stdout, _, err := runFmtWithStderr(t, "--no-cache", "--no-align", path)
	if err != nil {
		t.Fatalf("--no-align failed: %v", err)
	}
	if strings.Contains(stdout, "signal                clicked") {
		t.Errorf("--no-align should not align members:\n%s", stdout)
	}

	// --files list works
	listPath := filepath.Join(dir, "list.txt")
	if err := os.WriteFile(listPath, []byte(path+"\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	stdout, _, err = runFmtWithStderr(t, "--no-cache", "-F", listPath)
	if err != nil {
		t.Fatalf("-F failed: %v", err)
	}
	if !strings.Contains(stdout, "signal                clicked") {
		t.Errorf("-F output not aligned:\n%s", stdout)
	}
}
