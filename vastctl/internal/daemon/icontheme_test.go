package daemon

import (
	"os"
	"path/filepath"
	"testing"
)

func writeTheme(t *testing.T, iconsDir, name, content string) {
	t.Helper()
	dir := filepath.Join(iconsDir, name)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		t.Fatalf("mkdir %s: %v", dir, err)
	}
	if err := os.WriteFile(filepath.Join(dir, "index.theme"), []byte(content), 0o644); err != nil {
		t.Fatalf("write index.theme for %s: %v", name, err)
	}
}

func writeFile(t *testing.T, path, content string) {
	t.Helper()
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		t.Fatalf("mkdir %s: %v", filepath.Dir(path), err)
	}
	if err := os.WriteFile(path, []byte(content), 0o644); err != nil {
		t.Fatalf("write %s: %v", path, err)
	}
}

const validIconIndex = "[Icon Theme]\nName=Test\nDirectories=16x16/actions\n"
const hiddenIconIndex = "[Icon Theme]\nName=Hicolor\nHidden=true\nDirectories=16x16/actions\n"
const cursorOnlyIndex = "[Icon Theme]\nName=Cursors\nInherits=Adwaita\n"

func TestWithResolvedIconTheme(t *testing.T) {
	tests := []struct {
		name      string
		setup     func(t *testing.T, home, dataDir, configDir string) []string
		wantTheme string
	}{
		{
			name: "keeps QS_ICON_THEME when installed",
			setup: func(t *testing.T, home, dataDir, configDir string) []string {
				writeTheme(t, filepath.Join(dataDir, "icons"), "CustomTheme", validIconIndex)
				writeTheme(t, filepath.Join(dataDir, "icons"), "Papirus-Dark", validIconIndex)
				return []string{
					"HOME=" + home,
					"XDG_DATA_DIRS=" + dataDir,
					"XDG_CONFIG_HOME=" + configDir,
					"XDG_CONFIG_DIRS=" + configDir,
					"QS_ICON_THEME=CustomTheme",
				}
			},
			wantTheme: "CustomTheme",
		},
		{
			name: "replaces missing QS_ICON_THEME with qtengine config theme",
			setup: func(t *testing.T, home, dataDir, configDir string) []string {
				writeTheme(t, filepath.Join(dataDir, "icons"), "Papirus-Dark", validIconIndex)
				writeTheme(t, filepath.Join(dataDir, "icons"), "breeze", validIconIndex)
				writeFile(t, filepath.Join(configDir, "qtengine", "config.json"), `{"theme":{"iconTheme":"Papirus-Dark"}}`)
				return []string{
					"HOME=" + home,
					"XDG_DATA_DIRS=" + dataDir,
					"XDG_CONFIG_HOME=" + configDir,
					"XDG_CONFIG_DIRS=" + configDir,
					"QS_ICON_THEME=MoreWaita",
				}
			},
			wantTheme: "Papirus-Dark",
		},
		{
			name: "honors QTENGINE_CONFIG override",
			setup: func(t *testing.T, home, dataDir, configDir string) []string {
				writeTheme(t, filepath.Join(dataDir, "icons"), "breeze-dark", validIconIndex)
				customCfg := filepath.Join(configDir, "custom-qtengine.json")
				writeFile(t, customCfg, `{"theme":{"iconTheme":"breeze-dark"}}`)
				return []string{
					"HOME=" + home,
					"XDG_DATA_DIRS=" + dataDir,
					"XDG_CONFIG_HOME=" + configDir,
					"XDG_CONFIG_DIRS=" + configDir,
					"QTENGINE_CONFIG=" + customCfg,
				}
			},
			wantTheme: "breeze-dark",
		},
		{
			name: "falls back to gtk3 settings when qtengine absent",
			setup: func(t *testing.T, home, dataDir, configDir string) []string {
				writeTheme(t, filepath.Join(dataDir, "icons"), "Adwaita", validIconIndex)
				writeFile(t, filepath.Join(configDir, "gtk-3.0", "settings.ini"), "[Settings]\ngtk-icon-theme-name=Adwaita\n")
				return []string{
					"HOME=" + home,
					"XDG_DATA_DIRS=" + dataDir,
					"XDG_CONFIG_HOME=" + configDir,
					"XDG_CONFIG_DIRS=" + configDir,
				}
			},
			wantTheme: "Adwaita",
		},
		{
			name: "falls back to qt6ct config",
			setup: func(t *testing.T, home, dataDir, configDir string) []string {
				writeTheme(t, filepath.Join(dataDir, "icons"), "Tela-dark", validIconIndex)
				writeFile(t, filepath.Join(configDir, "qt6ct", "qt6ct.conf"), "[Appearance]\nicon_theme=Tela-dark\n")
				return []string{
					"HOME=" + home,
					"XDG_DATA_DIRS=" + dataDir,
					"XDG_CONFIG_HOME=" + configDir,
					"XDG_CONFIG_DIRS=" + configDir,
				}
			},
			wantTheme: "Tela-dark",
		},
		{
			name: "falls back to kdeglobals",
			setup: func(t *testing.T, home, dataDir, configDir string) []string {
				writeTheme(t, filepath.Join(dataDir, "icons"), "breeze", validIconIndex)
				writeFile(t, filepath.Join(configDir, "kdeglobals"), "[Icons]\nTheme=breeze\n")
				return []string{
					"HOME=" + home,
					"XDG_DATA_DIRS=" + dataDir,
					"XDG_CONFIG_HOME=" + configDir,
					"XDG_CONFIG_DIRS=" + configDir,
				}
			},
			wantTheme: "breeze",
		},
		{
			name: "falls back to preferred installed theme when configured theme is missing",
			setup: func(t *testing.T, home, dataDir, configDir string) []string {
				writeTheme(t, filepath.Join(dataDir, "icons"), "Papirus-Dark", validIconIndex)
				writeFile(t, filepath.Join(configDir, "qtengine", "config.json"), `{"theme":{"iconTheme":"NonExistent"}}`)
				return []string{
					"HOME=" + home,
					"XDG_DATA_DIRS=" + dataDir,
					"XDG_CONFIG_HOME=" + configDir,
					"XDG_CONFIG_DIRS=" + configDir,
					"QS_ICON_THEME=MoreWaita",
				}
			},
			wantTheme: "Papirus-Dark",
		},
		{
			name: "skips cursor-only and hidden themes when discovering fallback",
			setup: func(t *testing.T, home, dataDir, configDir string) []string {
				icons := filepath.Join(dataDir, "icons")
				writeTheme(t, icons, "ACursors", cursorOnlyIndex)
				writeTheme(t, icons, "hicolor", hiddenIconIndex)
				writeTheme(t, icons, "MyCustomIcons", validIconIndex)
				return []string{
					"HOME=" + home,
					"XDG_DATA_DIRS=" + dataDir,
					"XDG_CONFIG_HOME=" + configDir,
					"XDG_CONFIG_DIRS=" + configDir,
				}
			},
			wantTheme: "MyCustomIcons",
		},
		{
			name: "uses hicolor only as last resort",
			setup: func(t *testing.T, home, dataDir, configDir string) []string {
				writeTheme(t, filepath.Join(dataDir, "icons"), "hicolor", hiddenIconIndex)
				return []string{
					"HOME=" + home,
					"XDG_DATA_DIRS=" + dataDir,
					"XDG_CONFIG_HOME=" + configDir,
					"XDG_CONFIG_DIRS=" + configDir,
				}
			},
			wantTheme: "hicolor",
		},
		{
			name: "strips broken QS_ICON_THEME when no themes are installed",
			setup: func(t *testing.T, home, dataDir, configDir string) []string {
				return []string{
					"HOME=" + home,
					"XDG_DATA_DIRS=" + dataDir,
					"XDG_CONFIG_HOME=" + configDir,
					"XDG_CONFIG_DIRS=" + configDir,
					"QS_ICON_THEME=MoreWaita",
				}
			},
			wantTheme: "",
		},
		{
			name: "rejects path traversal in QS_ICON_THEME",
			setup: func(t *testing.T, home, dataDir, configDir string) []string {
				writeTheme(t, filepath.Join(dataDir, "icons"), "breeze", validIconIndex)
				return []string{
					"HOME=" + home,
					"XDG_DATA_DIRS=" + dataDir,
					"XDG_CONFIG_HOME=" + configDir,
					"XDG_CONFIG_DIRS=" + configDir,
					"QS_ICON_THEME=../breeze",
				}
			},
			wantTheme: "breeze",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			root := t.TempDir()
			home := filepath.Join(root, "home")
			dataDir := filepath.Join(root, "data")
			configDir := filepath.Join(root, "config")
			environ := tc.setup(t, home, dataDir, configDir)

			gotEnv := withResolvedIconTheme(environ)
			got := envValue(gotEnv, iconThemeEnvKey)
			if got != tc.wantTheme {
				t.Fatalf("QS_ICON_THEME = %q, want %q", got, tc.wantTheme)
			}
		})
	}
}
