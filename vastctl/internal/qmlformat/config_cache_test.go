package qmlformat

import (
	"crypto/sha256"
	"errors"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

func TestConfigParsingAndDiscovery(t *testing.T) {
	t.Run("unknown key rejected", func(t *testing.T) {
		dir := t.TempDir()
		path := filepath.Join(dir, ConfigFileName)
		if err := os.WriteFile(path, []byte("bogus_key = 1\n"), 0o644); err != nil {
			t.Fatal(err)
		}
		_, err := LoadConfigFromPath(path)
		if err == nil {
			t.Fatal("expected error for unknown key")
		}
		if !strings.Contains(err.Error(), "bogus_key") {
			t.Errorf("error %q should mention bogus_key", err)
		}
	})

	t.Run("full config parsed", func(t *testing.T) {
		raw := `
# project settings
maximum_name_column = 40
align_bindings = false
align_assignments = true
sort_imports = true
normalize_members = true
functions_spacing = false
excluded_bindings = ["id", "anchors.fill"]
ternary_max_line = 120
suggest_ternaries = false
jobs = 4
cache = false
`
		cfg, err := ParseConfig(raw, "test.toml")
		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if cfg.MaximumNameColumn == nil || *cfg.MaximumNameColumn != 40 {
			t.Errorf("MaximumNameColumn = %v, want 40", cfg.MaximumNameColumn)
		}
		if !cfg.SortImports || !cfg.NormalizeMembers || cfg.FunctionsSpacing || cfg.SuggestTernaries || cfg.Cache {
			t.Errorf("unexpected bool flags: %+v", cfg)
		}
		if !slices.Equal(cfg.ExcludedBindings, []string{"id", "anchors.fill"}) {
			t.Errorf("ExcludedBindings = %v", cfg.ExcludedBindings)
		}
		if cfg.TernaryMaxLine != 120 {
			t.Errorf("TernaryMaxLine = %d, want 120", cfg.TernaryMaxLine)
		}
		if cfg.Jobs == nil || *cfg.Jobs != 4 {
			t.Errorf("Jobs = %v, want 4", cfg.Jobs)
		}
	})

	t.Run("relative path discovers parent config (Fix #3)", func(t *testing.T) {
		dir := t.TempDir()
		nested := filepath.Join(dir, "Qml", "Widgets")
		if err := os.MkdirAll(nested, 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(dir, ConfigFileName), []byte("maximum_name_column = 12\n"), 0o644); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(nested, "Button.qml"), []byte("Item {}\n"), 0o644); err != nil {
			t.Fatal(err)
		}

		origWD, err := os.Getwd()
		if err != nil {
			t.Fatal(err)
		}
		t.Cleanup(func() { _ = os.Chdir(origWD) })
		if err := os.Chdir(nested); err != nil {
			t.Fatal(err)
		}

		cfg, err := ConfigForFile("Button.qml", "")
		if err != nil {
			t.Fatalf("ConfigForFile: %v", err)
		}
		if cfg.MaximumNameColumn == nil || *cfg.MaximumNameColumn != 12 {
			t.Fatalf("failed to discover parent config from relative path: %+v", cfg)
		}
	})

	t.Run("missing explicit config returns NotFound error", func(t *testing.T) {
		dir := t.TempDir()
		_, err := ConfigForFile(filepath.Join(dir, "a.qml"), filepath.Join(dir, "missing.toml"))
		var cfgErr *ConfigError
		if !errors.As(err, &cfgErr) || !cfgErr.NotFound {
			t.Fatalf("got err=%v, want ConfigError{NotFound: true}", err)
		}
	})
}

func TestDiscoverSettingsRespectsIgnoreSettings(t *testing.T) {
	dir := t.TempDir()
	nested := filepath.Join(dir, "Qml", "Widgets")
	if err := os.MkdirAll(nested, 0o755); err != nil {
		t.Fatal(err)
	}
	iniPath := filepath.Join(dir, ".qmlformat.ini")
	if err := os.WriteFile(iniPath, []byte("[General]\nIndentWidth=4\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	qmlPath := filepath.Join(nested, "Foo.qml")
	if err := os.WriteFile(qmlPath, []byte("Item {}\n"), 0o644); err != nil {
		t.Fatal(err)
	}

	if got := DiscoverSettings(qmlPath, "", false); got != iniPath {
		t.Errorf("DiscoverSettings = %q, want %q", got, iniPath)
	}
	if got := DiscoverSettings(qmlPath, "/explicit.ini", false); got != "" {
		t.Errorf("DiscoverSettings with explicit = %q, want empty", got)
	}
	if got := DiscoverSettings(qmlPath, "", true); got != "" {
		t.Errorf("DiscoverSettings with --ignore-settings = %q, want empty (Fix #4)", got)
	}
}

func TestCache(t *testing.T) {
	dir := t.TempDir()
	fp := sha256.Sum256([]byte("test"))
	cache := NewCache(dir, fp)
	cfg := DefaultConfig()

	key, ok := cache.KeyFor("Item {}\n", nil, false, cfg)
	if !ok {
		t.Fatal("expected cacheable key")
	}
	if _, found := cache.Lookup(key); found {
		t.Fatal("unexpected cache hit before store")
	}
	cache.Store(key, "Item {\n}\n")
	if got, found := cache.Lookup(key); !found || got != "Item {\n}\n" {
		t.Fatalf("lookup = (%q, %v), want (%q, true)", got, found, "Item {\n}\n")
	}

	// Changing any input changes key.
	otherSource, _ := cache.KeyFor("Item { }\n", nil, false, cfg)
	otherArgs, _ := cache.KeyFor("Item {}\n", []string{"--tabs"}, false, cfg)
	otherAlign, _ := cache.KeyFor("Item {}\n", nil, true, cfg)
	cfg2 := cfg
	cfg2.NormalizeMembers = true
	otherCfg, _ := cache.KeyFor("Item {}\n", nil, false, cfg2)

	for name, k := range map[string]CacheKey{
		"source": otherSource,
		"args":   otherArgs,
		"align":  otherAlign,
		"cfg":    otherCfg,
	} {
		if k == key {
			t.Errorf("changing %s did not change cache key", name)
		}
	}

	// Settings file contents affect cache key.
	settingsPath := filepath.Join(dir, ".qmlformat.ini")
	if err := os.WriteFile(settingsPath, []byte("[General]\nIndentWidth=4\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	args := []string{"--settings=" + settingsPath}
	before, ok := cache.KeyFor("Item {}\n", args, false, cfg)
	if !ok {
		t.Fatal("expected key with settings")
	}
	if err := os.WriteFile(settingsPath, []byte("[General]\nIndentWidth=2\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	after, ok := cache.KeyFor("Item {}\n", args, false, cfg)
	if !ok || before == after {
		t.Fatal("settings file modification must invalidate cache key")
	}

	// Unreadable settings file disables caching.
	if _, ok := cache.KeyFor("Item {}\n", []string{"--settings=/nonexistent/.qmlformat.ini"}, false, cfg); ok {
		t.Fatal("unreadable settings file must bypass cache")
	}

	// Bypass flags.
	for _, flag := range []string{"--verbose", "--write-defaults", "--output-options", "--dry-run"} {
		if _, ok := cache.KeyFor("Item {}\n", []string{flag}, false, cfg); ok {
			t.Errorf("%s must bypass cache", flag)
		}
	}
}

func TestResolveJobs(t *testing.T) {
	if got := ResolveJobs(4, intPtr(2), 16, 10); got != 4 {
		t.Errorf("flag beats config: got %d, want 4", got)
	}
	if got := ResolveJobs(0, intPtr(2), 16, 10); got != 2 {
		t.Errorf("config beats cores: got %d, want 2", got)
	}
	if got := ResolveJobs(0, nil, 16, 10); got != 10 {
		t.Errorf("clamped to inputs: got %d, want 10", got)
	}
	if got := ResolveJobs(0, nil, 0, 10); got != 1 {
		t.Errorf("zero cores falls back to 1: got %d, want 1", got)
	}
	if got := ResolveJobs(0, nil, 16, 1); got != 1 {
		t.Errorf("single input uses 1: got %d, want 1", got)
	}
}
