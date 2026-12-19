package qmlformat

import (
	"bytes"
	"context"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func fixtureNames(t *testing.T) []string {
	t.Helper()
	entries, err := os.ReadDir(filepath.Join("testdata", "fixtures"))
	if err != nil {
		t.Fatalf("read fixtures dir: %v", err)
	}
	var names []string
	for _, e := range entries {
		if e.IsDir() {
			names = append(names, e.Name())
		}
	}
	return names
}

func readSnapshot(t *testing.T, fixture string) string {
	t.Helper()
	raw, err := os.ReadFile(filepath.Join("testdata", "snapshots", "alignment_snapshots__"+fixture+".snap"))
	if err != nil {
		t.Fatalf("read snapshot %s: %v", fixture, err)
	}
	text := string(raw)
	// Strip insta YAML header (`---\n...\n---\n`).
	const sep = "\n---\n"
	_, body, ok := strings.Cut(text, sep)
	if !ok {
		t.Fatalf("snapshot %s missing header separator", fixture)
	}
	if !strings.HasSuffix(body, "\n") {
		body += "\n"
	}
	return body
}

func TestSnapshotsMatchQmlformatRS(t *testing.T) {
	ctx := context.Background()
	if !QmlformatAvailable(ctx) {
		t.Skip("qmlformat not available on PATH")
	}

	for _, name := range fixtureNames(t) {
		t.Run(name, func(t *testing.T) {
			raw, err := os.ReadFile(filepath.Join("testdata", "fixtures", name, "input.qml"))
			if err != nil {
				t.Fatalf("read fixture: %v", err)
			}

			var args []string
			if name == "edge_cases_crlf" {
				args = []string{"--newline=windows"}
			}

			got, err := FormatSource(ctx, string(raw), args, DefaultConfig())
			if err != nil {
				t.Fatalf("FormatSource(%s): %v", name, err)
			}

			if name == "edge_cases_crlf" && !strings.Contains(got, "\r\n") {
				t.Errorf("expected CRLF line endings for %s", name)
			}

			want := readSnapshot(t, name)
			// insta normalizes CRLF to LF in .snap files.
			normalizedGot := strings.ReplaceAll(got, "\r\n", "\n")
			if normalizedGot != want {
				t.Errorf("snapshot mismatch for %s:\ngot:\n%s\nwant:\n%s", name, normalizedGot, want)
			}

			// Verify idempotency under default config.
			if twice := AlignText(got, DefaultConfig()); twice != got {
				t.Errorf("not idempotent under default config for %s", name)
			}

			// Verify idempotency with every pass enabled.
			all := DefaultConfig()
			all.SortImports = true
			all.NormalizeMembers = true
			onceAll := AlignText(got, all)
			twiceAll := AlignText(onceAll, all)
			if onceAll != twiceAll {
				t.Errorf("not idempotent with all passes enabled for %s:\nonce:\n%s\ntwice:\n%s", name, onceAll, twiceAll)
			}
		})
	}
}

func TestRunnerCheckDecoupledFromSuggest(t *testing.T) {
	ctx := context.Background()
	if !QmlformatAvailable(ctx) {
		t.Skip("qmlformat not available on PATH")
	}

	dir := t.TempDir()
	// Already formatted file containing a long ternary.
	src := "import QtQuick\n\nItem {\n    property string status: loading ? \"Loading current conditions for the selected city right now\" : \"Ready\"\n}\n"
	path := filepath.Join(dir, "panel.qml")
	if err := os.WriteFile(path, []byte(src), 0o644); err != nil {
		t.Fatal(err)
	}
	cfgPath := filepath.Join(dir, ConfigFileName)
	if err := os.WriteFile(cfgPath, []byte("ternary_max_line = 50\nsuggest_ternaries = true\n"), 0o644); err != nil {
		t.Fatal(err)
	}

	// Format in place first.
	var out, errBuf bytes.Buffer
	if err := Run(ctx, Options{Inplace: true, NoCache: true, Filenames: []string{path}}, &out, &errBuf); err != nil {
		t.Fatalf("inplace format failed: %v", err)
	}

	// Fix #1: `--check` MUST succeed on a formatted file even when a long ternary exists!
	out.Reset()
	errBuf.Reset()
	if err := Run(ctx, Options{Check: true, NoCache: true, Filenames: []string{path}}, &out, &errBuf); err != nil {
		t.Fatalf("--check failed on already-formatted file with long ternary: %v (stderr=%q)", err, errBuf.String())
	}
	if errBuf.Len() != 0 {
		t.Errorf("--check should be quiet on formatted file, got stderr: %q", errBuf.String())
	}

	// `--suggest` explicitly prints the suggestion without modifying the file or failing.
	out.Reset()
	errBuf.Reset()
	if err := Run(ctx, Options{Suggest: true, NoCache: true, Filenames: []string{path}}, &out, &errBuf); err != nil {
		t.Fatalf("--suggest failed: %v", err)
	}
	if !strings.Contains(errBuf.String(), "long ternary") {
		t.Errorf("--suggest did not print ternary suggestion, stderr=%q", errBuf.String())
	}
	if out.Len() != 0 {
		t.Errorf("--suggest alone should not dump formatted source to stdout, got %d bytes", out.Len())
	}
}

func TestRunnerParallelAndErrorIsolation(t *testing.T) {
	ctx := context.Background()
	if !QmlformatAvailable(ctx) {
		t.Skip("qmlformat not available on PATH")
	}

	dir := t.TempDir()
	first := filepath.Join(dir, "first.qml")
	second := filepath.Join(dir, "second.qml")
	broken := filepath.Join(dir, "broken.qml")

	f1, err := os.ReadFile(filepath.Join("testdata", "fixtures", "basic_members", "input.qml"))
	if err != nil {
		t.Fatal(err)
	}
	f2, err := os.ReadFile(filepath.Join("testdata", "fixtures", "property_variants", "input.qml"))
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(first, f1, 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(second, f2, 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(broken, []byte("Item {\n    property int :\n"), 0o644); err != nil {
		t.Fatal(err)
	}

	var serialOut, serialErr, parallelOut, parallelErr bytes.Buffer
	if err := Run(ctx, Options{Jobs: 1, NoCache: true, Filenames: []string{first, second}}, &serialOut, &serialErr); err != nil {
		t.Fatalf("serial run failed: %v", err)
	}
	if err := Run(ctx, Options{Jobs: 4, NoCache: true, Filenames: []string{first, second}}, &parallelOut, &parallelErr); err != nil {
		t.Fatalf("parallel run failed: %v", err)
	}
	if serialOut.String() != parallelOut.String() {
		t.Fatalf("parallel output differs from serial output")
	}

	// Failure in broken.qml must still format second.qml in place.
	var isoOut, isoErr bytes.Buffer
	err = Run(ctx, Options{Jobs: 2, Inplace: true, NoCache: true, Filenames: []string{broken, second}}, &isoOut, &isoErr)
	if err == nil {
		t.Fatal("expected error due to broken.qml")
	}
	if !strings.Contains(isoErr.String(), "broken.qml") || !strings.Contains(isoErr.String(), "could not be formatted") {
		t.Errorf("unexpected stderr: %q", isoErr.String())
	}
	afterSecond, err := os.ReadFile(second)
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(afterSecond), "readonly property") {
		t.Errorf("second.qml was not formatted after broken.qml failed")
	}
}
