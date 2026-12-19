package qmlformat

import (
	"crypto/sha256"
	"encoding/binary"
	"encoding/hex"
	"fmt"
	"hash"
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strings"
)

const (
	cacheDirectoryName                = "vastctl-fmt"
	cacheDirectoryEnv                 = "VASTCTL_FMT_CACHE_DIR"
	settingsArgPrefix                 = "--settings="
	entryDirectoryPrefixLength        = 2
	cacheFormatRevision        uint64 = 1
)

var bypassCacheArgs = []string{
	"--verbose",
	"--write-defaults",
	"--output-options",
	"--dry-run",
}

// CacheKey is a hex-encoded SHA-256 content-addressed cache key.
type CacheKey string

// Cache stores formatted QML outputs keyed by binary identities, flags, config, and input bytes.
type Cache struct {
	directory   string
	fingerprint [sha256.Size]byte
}

// OpenCache creates a disk cache fingerprinted to the current qmlformat and vastctl binaries.
// Returns nil if caching cannot be initialized safely (the pipeline then runs uncached).
func OpenCache() *Cache {
	dir, ok := resolveCacheDir()
	if !ok {
		return nil
	}
	qmlformatPath, err := exec.LookPath(ResolveExecutable())
	if err != nil {
		return nil
	}
	qmlIdentity, ok := fileIdentity(qmlformatPath)
	if !ok {
		return nil
	}
	ownExe, err := os.Executable()
	if err != nil {
		return nil
	}
	ownIdentity, ok := fileIdentity(ownExe)
	if !ok {
		return nil
	}

	h := sha256.New()
	var rev [8]byte
	binary.LittleEndian.PutUint64(rev[:], cacheFormatRevision)
	writeHashField(h, rev[:])
	writeHashField(h, []byte(qmlIdentity))
	writeHashField(h, []byte(ownIdentity))

	var fp [sha256.Size]byte
	copy(fp[:], h.Sum(nil))
	return NewCache(dir, fp)
}

// NewCache creates a Cache backed by directory with an explicit fingerprint (used by tests).
func NewCache(directory string, fingerprint [sha256.Size]byte) *Cache {
	return &Cache{
		directory:   directory,
		fingerprint: fingerprint,
	}
}

// KeyFor computes the cache key for one formatting invocation.
// Returns ("", false) when the invocation should bypass caching.
func (c *Cache) KeyFor(source string, forwardedArgs []string, noAlign bool, cfg Config) (CacheKey, bool) {
	for _, arg := range forwardedArgs {
		if slices.Contains(bypassCacheArgs, arg) {
			return "", false
		}
	}

	h := sha256.New()
	writeHashField(h, c.fingerprint[:])
	if noAlign {
		writeHashField(h, []byte{1})
	} else {
		writeHashField(h, []byte{0})
	}
	writeHashField(h, []byte(serializeConfigForHash(cfg)))
	for _, arg := range forwardedArgs {
		writeHashField(h, []byte(arg))
	}
	if settingsPath, ok := settingsPathIn(forwardedArgs); ok {
		data, err := os.ReadFile(settingsPath)
		if err != nil {
			return "", false
		}
		writeHashField(h, data)
	}
	writeHashField(h, []byte(source))

	return CacheKey(hex.EncodeToString(h.Sum(nil))), true
}

// Lookup returns the cached formatted source for key, if present.
func (c *Cache) Lookup(key CacheKey) (string, bool) {
	data, err := os.ReadFile(c.entryPath(key))
	if err != nil {
		return "", false
	}
	return string(data), true
}

// Store writes contents into the cache atomically. Errors are ignored because
// caching is strictly best-effort.
func (c *Cache) Store(key CacheKey, contents string) {
	target := c.entryPath(key)
	parent := filepath.Dir(target)
	if err := os.MkdirAll(parent, 0o755); err != nil {
		return
	}
	tmp, err := os.CreateTemp(parent, "entry-*")
	if err != nil {
		return
	}
	tmpPath := tmp.Name()
	if _, err := tmp.WriteString(contents); err != nil {
		_ = tmp.Close()
		_ = os.Remove(tmpPath)
		return
	}
	if err := tmp.Close(); err != nil {
		_ = os.Remove(tmpPath)
		return
	}
	if err := os.Rename(tmpPath, target); err != nil {
		_ = os.Remove(tmpPath)
	}
}

func (c *Cache) entryPath(key CacheKey) string {
	s := string(key)
	return filepath.Join(c.directory, s[:entryDirectoryPrefixLength], s[entryDirectoryPrefixLength:])
}

func writeHashField(h hash.Hash, data []byte) {
	var lenBuf [8]byte
	binary.LittleEndian.PutUint64(lenBuf[:], uint64(len(data)))
	_, _ = h.Write(lenBuf[:])
	_, _ = h.Write(data)
}

func serializeConfigForHash(cfg Config) string {
	maxCol := "none"
	if cfg.MaximumNameColumn != nil {
		maxCol = fmt.Sprintf("%d", *cfg.MaximumNameColumn)
	}
	jobs := "none"
	if cfg.Jobs != nil {
		jobs = fmt.Sprintf("%d", *cfg.Jobs)
	}
	return fmt.Sprintf("max=%s|ab=%t|aa=%t|si=%t|nm=%t|fs=%t|eb=%q|tml=%d|st=%t|jobs=%s|cache=%t",
		maxCol, cfg.AlignBindings, cfg.AlignAssignments, cfg.SortImports,
		cfg.NormalizeMembers, cfg.FunctionsSpacing, cfg.ExcludedBindings,
		cfg.TernaryMaxLine, cfg.SuggestTernaries, jobs, cfg.Cache)
}

func settingsPathIn(forwardedArgs []string) (string, bool) {
	for _, arg := range forwardedArgs {
		if path, ok := strings.CutPrefix(arg, settingsArgPrefix); ok {
			return path, true
		}
	}
	return "", false
}

func resolveCacheDir() (string, bool) {
	if explicit := os.Getenv(cacheDirectoryEnv); explicit != "" {
		return explicit, true
	}
	if xdg := os.Getenv("XDG_CACHE_HOME"); xdg != "" {
		return filepath.Join(xdg, cacheDirectoryName), true
	}
	home, err := os.UserHomeDir()
	if err != nil || home == "" {
		return "", false
	}
	return filepath.Join(home, ".cache", cacheDirectoryName), true
}

func fileIdentity(path string) (string, bool) {
	resolved, err := filepath.EvalSymlinks(path)
	if err != nil {
		resolved = path
	}
	absPath, err := filepath.Abs(resolved)
	if err != nil {
		return "", false
	}
	info, err := os.Stat(absPath)
	if err != nil {
		return "", false
	}
	return fmt.Sprintf("%s:%d:%d", absPath, info.Size(), info.ModTime().UnixNano()), true
}
