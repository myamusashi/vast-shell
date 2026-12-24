package daemon

import (
	"bufio"
	"encoding/json"
	"os"
	"path/filepath"
	"slices"
	"strings"
)

const iconThemeEnvKey = "QS_ICON_THEME"

var fallbackIconThemes = []string{
	"Papirus-Dark",
	"Papirus",
	"Papirus-Light",
	"MoreWaita",
	"Adwaita",
	"breeze-dark",
	"breeze",
	"Tela-dark",
	"Tela",
	"Colloid-dark",
	"Colloid",
	"Flat-Remix-Blue-Dark",
	"Numix",
	"elementary",
}

type iconThemeMeta struct {
	valid  bool
	hidden bool
}

// withResolvedIconTheme ensures QS_ICON_THEME points to an installed icon
// theme when launching quickshell. If QS_ICON_THEME is unset or names a theme
// that is not installed in the Qt/XDG icon search paths, it falls back to the
// user's desktop theme config (qtengine, GTK, qt6ct/qt5ct, KDE) and then to an
// installed theme on disk.
func withResolvedIconTheme(environ []string) []string {
	theme := resolveIconTheme(environ)
	const prefix = iconThemeEnvKey + "="
	out := make([]string, 0, len(environ)+1)
	for _, entry := range environ {
		if strings.HasPrefix(entry, prefix) {
			continue
		}
		out = append(out, entry)
	}
	if theme != "" {
		out = append(out, prefix+theme)
	}
	return out
}

func resolveIconTheme(environ []string) string {
	dirs := iconSearchDirs(environ)
	if len(dirs) == 0 {
		return ""
	}

	if envTheme := strings.TrimSpace(envValue(environ, iconThemeEnvKey)); envTheme != "" {
		if inspectIconTheme(dirs, envTheme).valid {
			return envTheme
		}
	}

	for _, candidate := range configuredIconThemes(environ) {
		if inspectIconTheme(dirs, candidate).valid {
			return candidate
		}
	}

	for _, candidate := range fallbackIconThemes {
		if inspectIconTheme(dirs, candidate).valid {
			return candidate
		}
	}

	if discovered := discoverInstalledIconTheme(dirs); discovered != "" {
		return discovered
	}

	if inspectIconTheme(dirs, "hicolor").valid {
		return "hicolor"
	}

	return ""
}

func envValue(environ []string, key string) string {
	prefix := key + "="
	val := ""
	for _, entry := range environ {
		if v, ok := strings.CutPrefix(entry, prefix); ok {
			val = v
		}
	}
	return val
}

func iconSearchDirs(environ []string) []string {
	var dirs []string
	seen := make(map[string]struct{})
	add := func(dir string) {
		if dir == "" {
			return
		}
		clean := filepath.Clean(dir)
		if _, ok := seen[clean]; ok {
			return
		}
		seen[clean] = struct{}{}
		dirs = append(dirs, clean)
	}

	home := envValue(environ, "HOME")
	if home != "" {
		add(filepath.Join(home, ".icons"))
	}

	if dataHome := envValue(environ, "XDG_DATA_HOME"); dataHome != "" {
		add(filepath.Join(dataHome, "icons"))
	} else if home != "" {
		add(filepath.Join(home, ".local", "share", "icons"))
	}

	dataDirs := envValue(environ, "XDG_DATA_DIRS")
	if dataDirs == "" {
		dataDirs = "/usr/local/share:/usr/share"
	}
	for dir := range strings.SplitSeq(dataDirs, string(os.PathListSeparator)) {
		if dir != "" {
			add(filepath.Join(dir, "icons"))
		}
	}

	return dirs
}

func isValidThemeName(name string) bool {
	if name == "" || name == "." || name == ".." {
		return false
	}
	return !strings.ContainsAny(name, `/\`)
}

func inspectIconTheme(dirs []string, name string) iconThemeMeta {
	if !isValidThemeName(name) {
		return iconThemeMeta{}
	}
	for _, dir := range dirs {
		meta := readIndexTheme(filepath.Join(dir, name, "index.theme"))
		if meta.valid {
			return meta
		}
	}
	return iconThemeMeta{}
}

func readIndexTheme(path string) iconThemeMeta {
	f, err := os.Open(path)
	if err != nil {
		return iconThemeMeta{}
	}
	defer func() { _ = f.Close() }()

	inIconTheme := false
	hasDirectories := false
	hidden := false

	scanner := bufio.NewScanner(f)
	// hicolor/Papirus Directories= lines can exceed the default 64 KiB buffer.
	scanner.Buffer(make([]byte, 0, 64*1024), 1024*1024)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") || strings.HasPrefix(line, ";") {
			continue
		}
		if strings.HasPrefix(line, "[") && strings.HasSuffix(line, "]") {
			section := strings.TrimSpace(line[1 : len(line)-1])
			if inIconTheme {
				break
			}
			inIconTheme = section == "Icon Theme"
			continue
		}
		if !inIconTheme {
			continue
		}
		key, val, ok := strings.Cut(line, "=")
		if !ok {
			continue
		}
		key = strings.TrimSpace(key)
		val = strings.TrimSpace(val)
		switch key {
		case "Directories":
			if val != "" {
				hasDirectories = true
			}
		case "Hidden":
			hidden = strings.EqualFold(val, "true")
		}
	}

	return iconThemeMeta{
		valid:  hasDirectories,
		hidden: hidden,
	}
}

func discoverInstalledIconTheme(dirs []string) string {
	for _, dir := range dirs {
		entries, err := os.ReadDir(dir)
		if err != nil {
			continue
		}
		names := make([]string, 0, len(entries))
		for _, entry := range entries {
			name := entry.Name()
			if name == "hicolor" || name == "default" || !isValidThemeName(name) {
				continue
			}
			names = append(names, name)
		}
		slices.Sort(names)
		for _, name := range names {
			meta := readIndexTheme(filepath.Join(dir, name, "index.theme"))
			if meta.valid && !meta.hidden {
				return name
			}
		}
	}
	return ""
}

func configuredIconThemes(environ []string) []string {
	var themes []string
	add := func(name string) {
		name = strings.TrimSpace(name)
		if name != "" && !slices.Contains(themes, name) {
			themes = append(themes, name)
		}
	}

	home := envValue(environ, "HOME")
	configHome := envValue(environ, "XDG_CONFIG_HOME")
	if configHome == "" && home != "" {
		configHome = filepath.Join(home, ".config")
	}

	if qtengineCfg := envValue(environ, "QTENGINE_CONFIG"); qtengineCfg != "" {
		add(readQtEngineIconTheme(qtengineCfg))
	}
	if configHome != "" {
		add(readQtEngineIconTheme(filepath.Join(configHome, "qtengine", "config.json")))
	}
	configDirs := envValue(environ, "XDG_CONFIG_DIRS")
	if configDirs == "" {
		configDirs = "/etc/xdg"
	}
	for dir := range strings.SplitSeq(configDirs, string(os.PathListSeparator)) {
		if dir != "" {
			add(readQtEngineIconTheme(filepath.Join(dir, "qtengine", "config.json")))
		}
	}

	if configHome != "" {
		add(readINIValue(filepath.Join(configHome, "gtk-3.0", "settings.ini"), "Settings", "gtk-icon-theme-name"))
		add(readINIValue(filepath.Join(configHome, "gtk-4.0", "settings.ini"), "Settings", "gtk-icon-theme-name"))
		add(readINIValue(filepath.Join(configHome, "qt6ct", "qt6ct.conf"), "Appearance", "icon_theme"))
		add(readINIValue(filepath.Join(configHome, "qt5ct", "qt5ct.conf"), "Appearance", "icon_theme"))
		add(readINIValue(filepath.Join(configHome, "kdeglobals"), "Icons", "Theme"))
	}

	return themes
}

func readQtEngineIconTheme(path string) string {
	raw, err := os.ReadFile(path)
	if err != nil {
		return ""
	}
	var cfg struct {
		Theme struct {
			IconTheme string `json:"iconTheme"`
		} `json:"theme"`
	}
	if err := json.Unmarshal(raw, &cfg); err != nil {
		return ""
	}
	return strings.TrimSpace(cfg.Theme.IconTheme)
}

func readINIValue(path, wantSection, wantKey string) string {
	f, err := os.Open(path)
	if err != nil {
		return ""
	}
	defer func() { _ = f.Close() }()

	inSection := false
	scanner := bufio.NewScanner(f)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") || strings.HasPrefix(line, ";") {
			continue
		}
		if strings.HasPrefix(line, "[") && strings.HasSuffix(line, "]") {
			inSection = strings.TrimSpace(line[1:len(line)-1]) == wantSection
			continue
		}
		if !inSection {
			continue
		}
		key, val, ok := strings.Cut(line, "=")
		if !ok {
			continue
		}
		if strings.TrimSpace(key) == wantKey {
			return strings.Trim(strings.TrimSpace(val), `"'`)
		}
	}
	return ""
}
