package qmlformat

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"strings"
)

// ConfigFileName is the configuration filename discovered upward from each input file.
const ConfigFileName = ".qmlformat.toml"

// Config holds all formatting, ordering, suggestion, caching, and parallelism settings.
type Config struct {
	MaximumNameColumn *int
	AlignBindings     bool
	AlignAssignments  bool
	SortImports       bool
	NormalizeMembers  bool
	FunctionsSpacing  bool
	ExcludedBindings  []string
	TernaryMaxLine    int
	SuggestTernaries  bool
	Jobs              *int
	Cache             bool
}

// DefaultConfig returns the default formatter configuration.
func DefaultConfig() Config {
	return Config{
		MaximumNameColumn: nil,
		AlignBindings:     false,
		AlignAssignments:  true,
		SortImports:       false,
		NormalizeMembers:  false,
		FunctionsSpacing:  true,
		ExcludedBindings:  []string{"id"},
		TernaryMaxLine:    100,
		SuggestTernaries:  true,
		Jobs:              nil,
		Cache:             true,
	}
}

// ConfigError represents a configuration loading or parsing error.
type ConfigError struct {
	Path     string
	NotFound bool
	Message  string
	Err      error
}

func (e *ConfigError) Error() string {
	if e.NotFound {
		return fmt.Sprintf("configuration file `%s` not found", e.Path)
	}
	if e.Err != nil {
		return fmt.Sprintf("could not read configuration file `%s`: %v", e.Path, e.Err)
	}
	return fmt.Sprintf("invalid configuration file `%s`: %s", e.Path, e.Message)
}

func (e *ConfigError) Unwrap() error { return e.Err }

// LoadConfigFromPath reads and strictly parses a `.qmlformat.toml` file.
func LoadConfigFromPath(path string) (Config, error) {
	data, err := os.ReadFile(path)
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			return Config{}, &ConfigError{Path: path, NotFound: true, Err: err}
		}
		return Config{}, &ConfigError{Path: path, Err: err}
	}
	return ParseConfig(string(data), path)
}

// DiscoverConfig walks upward from startDir (resolved to an absolute path) looking for ConfigFileName.
func DiscoverConfig(startDir string) (Config, error) {
	absDir, err := filepath.Abs(startDir)
	if err != nil {
		absDir = startDir
	}

	dir := absDir
	for {
		candidate := filepath.Join(dir, ConfigFileName)
		if info, statErr := os.Stat(candidate); statErr == nil && !info.IsDir() {
			return LoadConfigFromPath(candidate)
		}
		parent := filepath.Dir(dir)
		if parent == dir {
			break
		}
		dir = parent
	}
	return DefaultConfig(), nil
}

// ConfigForFile loads the explicit config if provided, otherwise discovers ConfigFileName
// upward from the input file's absolute parent directory.
func ConfigForFile(filePath, explicitPath string) (Config, error) {
	if explicitPath != "" {
		return LoadConfigFromPath(explicitPath)
	}
	absPath, err := filepath.Abs(filePath)
	if err != nil {
		absPath = filePath
	}
	return DiscoverConfig(filepath.Dir(absPath))
}

// ParseConfig strictly parses a flat TOML configuration string, rejecting unknown keys and invalid types.
func ParseConfig(content, path string) (Config, error) {
	cfg := DefaultConfig()
	seen := make(map[string]bool)

	p := &tomlParser{src: content}
	for {
		p.skipWSAndComments()
		if p.eof() {
			break
		}

		if p.peek() == '[' {
			return Config{}, &ConfigError{Path: path, Message: "tables are not supported in top-level configuration"}
		}

		key, err := p.parseKey()
		if err != nil {
			return Config{}, &ConfigError{Path: path, Message: err.Error()}
		}
		if seen[key] {
			return Config{}, &ConfigError{Path: path, Message: fmt.Sprintf("duplicate key `%s`", key)}
		}
		seen[key] = true

		p.skipHorizontalWS()
		if p.eof() || p.peek() != '=' {
			return Config{}, &ConfigError{Path: path, Message: fmt.Sprintf("expected `=` after key `%s`", key)}
		}
		p.pos++
		p.skipHorizontalWS()

		switch key {
		case "maximum_name_column":
			v, err := p.parseNonNegInt()
			if err != nil {
				return Config{}, &ConfigError{Path: path, Message: fmt.Sprintf("key `%s`: %v", key, err)}
			}
			cfg.MaximumNameColumn = &v
		case "align_bindings":
			v, err := p.parseBool()
			if err != nil {
				return Config{}, &ConfigError{Path: path, Message: fmt.Sprintf("key `%s`: %v", key, err)}
			}
			cfg.AlignBindings = v
		case "align_assignments":
			v, err := p.parseBool()
			if err != nil {
				return Config{}, &ConfigError{Path: path, Message: fmt.Sprintf("key `%s`: %v", key, err)}
			}
			cfg.AlignAssignments = v
		case "sort_imports":
			v, err := p.parseBool()
			if err != nil {
				return Config{}, &ConfigError{Path: path, Message: fmt.Sprintf("key `%s`: %v", key, err)}
			}
			cfg.SortImports = v
		case "normalize_members":
			v, err := p.parseBool()
			if err != nil {
				return Config{}, &ConfigError{Path: path, Message: fmt.Sprintf("key `%s`: %v", key, err)}
			}
			cfg.NormalizeMembers = v
		case "functions_spacing":
			v, err := p.parseBool()
			if err != nil {
				return Config{}, &ConfigError{Path: path, Message: fmt.Sprintf("key `%s`: %v", key, err)}
			}
			cfg.FunctionsSpacing = v
		case "excluded_bindings":
			v, err := p.parseStringArray()
			if err != nil {
				return Config{}, &ConfigError{Path: path, Message: fmt.Sprintf("key `%s`: %v", key, err)}
			}
			cfg.ExcludedBindings = v
		case "ternary_max_line":
			v, err := p.parseNonNegInt()
			if err != nil {
				return Config{}, &ConfigError{Path: path, Message: fmt.Sprintf("key `%s`: %v", key, err)}
			}
			cfg.TernaryMaxLine = v
		case "suggest_ternaries":
			v, err := p.parseBool()
			if err != nil {
				return Config{}, &ConfigError{Path: path, Message: fmt.Sprintf("key `%s`: %v", key, err)}
			}
			cfg.SuggestTernaries = v
		case "jobs":
			v, err := p.parseNonNegInt()
			if err != nil {
				return Config{}, &ConfigError{Path: path, Message: fmt.Sprintf("key `%s`: %v", key, err)}
			}
			if v > 65535 {
				return Config{}, &ConfigError{Path: path, Message: "key `jobs`: value out of range"}
			}
			cfg.Jobs = &v
		case "cache":
			v, err := p.parseBool()
			if err != nil {
				return Config{}, &ConfigError{Path: path, Message: fmt.Sprintf("key `%s`: %v", key, err)}
			}
			cfg.Cache = v
		default:
			return Config{}, &ConfigError{Path: path, Message: fmt.Sprintf("unknown field `%s`", key)}
		}

		if err := p.expectLineEnd(); err != nil {
			return Config{}, &ConfigError{Path: path, Message: err.Error()}
		}
	}

	return cfg, nil
}

type tomlParser struct {
	src string
	pos int
}

func (p *tomlParser) eof() bool { return p.pos >= len(p.src) }

func (p *tomlParser) peek() byte { return p.src[p.pos] }

func (p *tomlParser) skipHorizontalWS() {
	for !p.eof() && (p.peek() == ' ' || p.peek() == '\t') {
		p.pos++
	}
}

func (p *tomlParser) skipWSAndComments() {
	for !p.eof() {
		ch := p.peek()
		if ch == ' ' || ch == '\t' || ch == '\r' || ch == '\n' {
			p.pos++
			continue
		}
		if ch == '#' {
			for !p.eof() && p.peek() != '\n' {
				p.pos++
			}
			continue
		}
		break
	}
}

func (p *tomlParser) expectLineEnd() error {
	p.skipHorizontalWS()
	if p.eof() {
		return nil
	}
	if p.peek() == '#' {
		for !p.eof() && p.peek() != '\n' {
			p.pos++
		}
		return nil
	}
	if p.peek() == '\r' {
		p.pos++
		if !p.eof() && p.peek() == '\n' {
			p.pos++
		}
		return nil
	}
	if p.peek() == '\n' {
		p.pos++
		return nil
	}
	return fmt.Errorf("unexpected trailing characters near %q", p.src[p.pos:min(len(p.src), p.pos+16)])
}

func (p *tomlParser) parseKey() (string, error) {
	start := p.pos
	for !p.eof() {
		ch := p.peek()
		if (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') || (ch >= '0' && ch <= '9') || ch == '_' || ch == '-' {
			p.pos++
			continue
		}
		break
	}
	if p.pos == start {
		return "", fmt.Errorf("expected key near %q", p.src[p.pos:min(len(p.src), p.pos+16)])
	}
	return p.src[start:p.pos], nil
}

func (p *tomlParser) parseBool() (bool, error) {
	if strings.HasPrefix(p.src[p.pos:], "true") && p.isValueBoundary(p.pos+4) {
		p.pos += 4
		return true, nil
	}
	if strings.HasPrefix(p.src[p.pos:], "false") && p.isValueBoundary(p.pos+5) {
		p.pos += 5
		return false, nil
	}
	return false, errors.New("expected boolean (`true` or `false`)")
}

func (p *tomlParser) parseNonNegInt() (int, error) {
	start := p.pos
	if !p.eof() && p.peek() == '+' {
		p.pos++
	}
	var digits strings.Builder
	for !p.eof() {
		ch := p.peek()
		if ch >= '0' && ch <= '9' {
			digits.WriteByte(ch)
			p.pos++
			continue
		}
		if ch == '_' && digits.Len() > 0 {
			p.pos++
			continue
		}
		break
	}
	if digits.Len() == 0 || !p.isValueBoundary(p.pos) {
		p.pos = start
		return 0, errors.New("expected non-negative integer")
	}
	val, err := strconv.Atoi(digits.String())
	if err != nil || val < 0 {
		return 0, errors.New("expected non-negative integer")
	}
	return val, nil
}

func (p *tomlParser) parseString() (string, error) {
	if p.eof() {
		return "", errors.New("expected string")
	}
	quote := p.peek()
	if quote == '\'' {
		p.pos++
		start := p.pos
		for !p.eof() && p.peek() != '\'' && p.peek() != '\n' {
			p.pos++
		}
		if p.eof() || p.peek() != '\'' {
			return "", errors.New("unterminated literal string")
		}
		val := p.src[start:p.pos]
		p.pos++
		return val, nil
	}
	if quote != '"' {
		return "", errors.New("expected quoted string")
	}
	p.pos++
	var b strings.Builder
	for !p.eof() {
		ch := p.peek()
		if ch == '"' {
			p.pos++
			return b.String(), nil
		}
		if ch == '\n' || ch == '\r' {
			return "", errors.New("unterminated basic string")
		}
		if ch == '\\' {
			p.pos++
			if p.eof() {
				return "", errors.New("unterminated escape sequence")
			}
			esc := p.peek()
			p.pos++
			switch esc {
			case '"', '\\':
				b.WriteByte(esc)
			case 'n':
				b.WriteByte('\n')
			case 'r':
				b.WriteByte('\r')
			case 't':
				b.WriteByte('\t')
			case 'b':
				b.WriteByte('\b')
			case 'f':
				b.WriteByte('\f')
			default:
				return "", fmt.Errorf("unsupported escape sequence `\\%c`", esc)
			}
			continue
		}
		b.WriteByte(ch)
		p.pos++
	}
	return "", errors.New("unterminated basic string")
}

func (p *tomlParser) parseStringArray() ([]string, error) {
	if p.eof() || p.peek() != '[' {
		return nil, errors.New("expected array of strings")
	}
	p.pos++
	items := []string{}
	for {
		p.skipWSAndComments()
		if p.eof() {
			return nil, errors.New("unterminated array")
		}
		if p.peek() == ']' {
			p.pos++
			return items, nil
		}
		item, err := p.parseString()
		if err != nil {
			return nil, err
		}
		items = append(items, item)

		p.skipWSAndComments()
		if p.eof() {
			return nil, errors.New("unterminated array")
		}
		if p.peek() == ',' {
			p.pos++
			continue
		}
		if p.peek() == ']' {
			p.pos++
			return items, nil
		}
		return nil, errors.New("expected `,` or `]` in array")
	}
}

func (p *tomlParser) isValueBoundary(idx int) bool {
	if idx >= len(p.src) {
		return true
	}
	switch p.src[idx] {
	case ' ', '\t', '\r', '\n', '#', ',', ']':
		return true
	}
	return false
}
