package qmlformat

import (
	"context"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"runtime"
	"slices"
	"strings"
	"sync"
	"sync/atomic"

	"github.com/myamusashi/vast-shell/vastctl/internal/qmlformat/parser"
)

const (
	sortImportsFlag     = "--sort-imports"
	normalizeFlag       = "--normalize"
	groupAttributesFlag = "--group-attributes-together"
)

// Options holds all CLI flags and positional inputs for `vastctl fmt`.
type Options struct {
	Verbose                 bool
	WriteDefaults           bool
	OutputOptions           bool
	IgnoreSettings          bool
	Files                   string
	DryRun                  bool
	Settings                string
	Inplace                 bool
	Tabs                    bool
	IndentWidth             string
	ColumnWidth             string
	Normalize               bool
	Newline                 string
	ObjectsSpacing          bool
	FunctionsSpacing        bool
	GroupAttributesTogether bool
	SortImports             bool
	SingleLineEmptyObjects  bool
	SemicolonRule           string

	NoAlign     bool
	AlignConfig string
	Check       bool
	Suggest     bool
	NoCache     bool
	Jobs        int

	Filenames []string
}

// ForwardedArgs builds the qmlformat argument list from Options (excluding --inplace).
func (o Options) ForwardedArgs() []string {
	var args []string
	boolFlags := []struct {
		set  bool
		flag string
	}{
		{o.Verbose, "--verbose"},
		{o.WriteDefaults, "--write-defaults"},
		{o.OutputOptions, "--output-options"},
		{o.IgnoreSettings, "--ignore-settings"},
		{o.DryRun, "--dry-run"},
		{o.Tabs, "--tabs"},
		{o.Normalize, "--normalize"},
		{o.ObjectsSpacing, "--objects-spacing"},
		{o.FunctionsSpacing, "--functions-spacing"},
		{o.GroupAttributesTogether, "--group-attributes-together"},
		{o.SortImports, "--sort-imports"},
		{o.SingleLineEmptyObjects, "--single-line-empty-objects"},
	}
	for _, bf := range boolFlags {
		if bf.set {
			args = append(args, bf.flag)
		}
	}

	valFlags := []struct {
		val  string
		flag string
	}{
		{o.Settings, "--settings"},
		{o.IndentWidth, "--indent-width"},
		{o.ColumnWidth, "--column-width"},
		{o.Newline, "--newline"},
		{o.SemicolonRule, "--semicolon-rule"},
	}
	for _, vf := range valFlags {
		if vf.val != "" {
			args = append(args, fmt.Sprintf("%s=%s", vf.flag, vf.val))
		}
	}
	return args
}

// ArgumentsFor drops qmlformat's own import/member reorder flags when our passes own them.
func (o Options) ArgumentsFor(cfg Config) []string {
	var suppressed []string
	if cfg.SortImports {
		suppressed = append(suppressed, sortImportsFlag)
	}
	if cfg.NormalizeMembers {
		suppressed = append(suppressed, normalizeFlag, groupAttributesFlag)
	}
	raw := o.ForwardedArgs()
	if len(suppressed) == 0 {
		return raw
	}
	filtered := make([]string, 0, len(raw))
	for _, arg := range raw {
		if !slices.Contains(suppressed, arg) {
			filtered = append(filtered, arg)
		}
	}
	return filtered
}

// ResolveJobs picks the effective worker count given CLI flag, config value, CPU count, and input count.
func ResolveJobs(flagJobs int, configured *int, cores, inputs int) int {
	requested := cores
	if flagJobs > 0 {
		requested = flagJobs
	} else if configured != nil && *configured > 0 {
		requested = *configured
	}
	if requested < 1 {
		requested = 1
	}
	limit := max(inputs, 1)
	if requested > limit {
		return limit
	}
	return requested
}

type inputEntry struct {
	path     string
	fromList string // empty if positional
}

type processedResult struct {
	formatted   FormattedFile
	suggestions []Suggestion
	err         error
}

// Run executes the full formatting pipeline for Options.
func Run(ctx context.Context, opts Options, stdout, stderr io.Writer) error {
	if err := validateOptions(opts); err != nil {
		return err
	}

	// Pass-through utility modes that qmlformat supports without input filenames.
	if (opts.WriteDefaults || opts.OutputOptions) && len(opts.Filenames) == 0 && opts.Files == "" {
		return runPassthrough(ctx, opts, stdout, stderr)
	}

	inputs, err := collectInputs(opts)
	if err != nil {
		return err
	}
	if len(inputs) == 0 {
		return errors.New("no input files given")
	}

	configs, err := loadConfigs(opts, inputs)
	if err != nil {
		return err
	}

	var cfgJobs *int
	if len(configs) > 0 {
		cfgJobs = configs[0].Jobs
	}
	jobs := ResolveJobs(opts.Jobs, cfgJobs, runtime.NumCPU(), len(inputs))

	if opts.Verbose && len(inputs) > 1 {
		word := "workers"
		if jobs == 1 {
			word = "worker"
		}
		_, _ = fmt.Fprintf(stderr, "vastctl fmt: formatting %d files with %d %s\n", len(inputs), jobs, word)
	}

	var cache *Cache
	if !opts.NoCache {
		cache = OpenCache()
	}

	results := formatAll(ctx, opts, inputs, configs, cache, jobs)

	needsReformatting := false
	var failures []string

	for i, input := range inputs {
		res := results[i]
		if res.err != nil {
			_, _ = fmt.Fprintf(stderr, "failed to format `%s`: %v\n", input.path, res.err)
			failures = append(failures, input.path)
			continue
		}

		if len(res.suggestions) > 0 {
			reportSuggestions(stderr, input.path, res.suggestions)
		}

		if opts.Check {
			if res.formatted.Changed {
				_, _ = fmt.Fprintf(stderr, "would reformat: %s\n", input.path)
				needsReformatting = true
			}
			continue
		}

		if opts.Suggest && !opts.Inplace {
			// `--suggest` alone only reports advisory suggestions and modifies nothing.
			continue
		}

		if opts.Inplace {
			if res.formatted.Changed {
				if err := os.WriteFile(res.formatted.Path, []byte(res.formatted.Contents), 0o644); err != nil {
					return fmt.Errorf("could not write `%s`: %w", res.formatted.Path, err)
				}
			}
			continue
		}

		if _, err := io.WriteString(stdout, res.formatted.Contents); err != nil {
			return fmt.Errorf("could not write to stdout: %w", err)
		}
	}

	if len(failures) > 0 {
		suffix := "s"
		if len(failures) == 1 {
			suffix = ""
		}
		_, _ = fmt.Fprintf(stderr, "%d file%s could not be formatted; see the messages above\n", len(failures), suffix)
	}

	if needsReformatting {
		return errors.New("one or more files require reformatting")
	}
	if len(failures) > 0 {
		return fmt.Errorf("%d file(s) failed to format", len(failures))
	}
	return nil
}

func validateOptions(opts Options) error {
	if opts.SemicolonRule != "" && opts.SemicolonRule != "always" && opts.SemicolonRule != "essential" {
		return fmt.Errorf("invalid --semicolon-rule %q: must be `always` or `essential`", opts.SemicolonRule)
	}
	if opts.Newline != "" {
		switch opts.Newline {
		case "native", "macos", "unix", "windows":
		default:
			return fmt.Errorf("invalid --newline %q: must be one of native, macos, unix, windows", opts.Newline)
		}
	}
	return nil
}

func runPassthrough(ctx context.Context, opts Options, stdout, stderr io.Writer) error {
	exe := ResolveExecutable()
	cmd := exec.CommandContext(ctx, exe, opts.ForwardedArgs()...)
	cmd.Stdout = stdout
	cmd.Stderr = stderr
	if err := cmd.Run(); err != nil {
		if errors.Is(err, exec.ErrNotFound) || errors.Is(err, os.ErrNotExist) {
			return &ExecutableNotFoundError{Executable: exe}
		}
		return fmt.Errorf("qmlformat failed: %w", err)
	}
	return nil
}

func collectInputs(opts Options) ([]inputEntry, error) {
	inputs := make([]inputEntry, 0, len(opts.Filenames))
	for _, p := range opts.Filenames {
		inputs = append(inputs, inputEntry{path: p})
	}

	if opts.Files != "" {
		raw, err := os.ReadFile(opts.Files)
		if err != nil {
			return nil, fmt.Errorf("could not read file list `%s`: %w", opts.Files, err)
		}
		for entry := range strings.FieldsSeq(string(raw)) {
			inputs = append(inputs, inputEntry{path: entry, fromList: opts.Files})
		}
	}

	for _, in := range inputs {
		info, err := os.Stat(in.path)
		if err == nil && !info.IsDir() {
			continue
		}
		if in.fromList != "" {
			return nil, fmt.Errorf("`%s` is not a valid file list: `%s`, taken from it, is not a file. --files takes a file containing one path per line, not a QML file", in.fromList, in.path)
		}
		return nil, fmt.Errorf("`%s` is not a file", in.path)
	}
	return inputs, nil
}

func loadConfigs(opts Options, inputs []inputEntry) ([]Config, error) {
	configs := make([]Config, len(inputs))
	for i, in := range inputs {
		cfg, err := ConfigForFile(in.path, opts.AlignConfig)
		if err != nil {
			return nil, fmt.Errorf("failed to load configuration for `%s`: %w", in.path, err)
		}
		if opts.SortImports {
			cfg.SortImports = true
		}
		if opts.Normalize {
			cfg.NormalizeMembers = true
		}
		configs[i] = cfg
	}
	return configs, nil
}

func formatAll(ctx context.Context, opts Options, inputs []inputEntry, configs []Config, cache *Cache, jobs int) []processedResult {
	results := make([]processedResult, len(inputs))
	var next atomic.Int64

	work := func() {
		for {
			idx := int(next.Add(1) - 1)
			if idx >= len(inputs) {
				return
			}
			results[idx] = processInput(ctx, opts, inputs[idx].path, configs[idx], cache)
		}
	}

	if jobs <= 1 {
		work()
		return results
	}

	var wg sync.WaitGroup
	wg.Add(jobs - 1)
	for range jobs - 1 {
		go func() {
			defer wg.Done()
			work()
		}()
	}
	work()
	wg.Wait()
	return results
}

func processInput(ctx context.Context, opts Options, path string, cfg Config, cache *Cache) processedResult {
	args := opts.ArgumentsFor(cfg)
	if settings := DiscoverSettings(path, opts.Settings, opts.IgnoreSettings); settings != "" {
		args = append(args, fmt.Sprintf("--settings=%s", settings))
	}

	formatted, err := processFile(ctx, opts, path, args, cfg, cache)
	if err != nil {
		return processedResult{err: err}
	}

	var suggestions []Suggestion
	if opts.Suggest && cfg.SuggestTernaries {
		file := parser.Parse(formatted.Contents)
		suggestions = CollectTernarySuggestions(formatted.Contents, file, cfg.TernaryMaxLine)
	}

	return processedResult{
		formatted:   formatted,
		suggestions: suggestions,
	}
}

func processFile(ctx context.Context, opts Options, path string, forwardedArgs []string, cfg Config, cache *Cache) (FormattedFile, error) {
	raw, err := os.ReadFile(path)
	if err != nil {
		return FormattedFile{}, fmt.Errorf("could not access `%s`: %w", path, err)
	}
	source := string(raw)

	var activeCache *Cache
	if cache != nil && cfg.Cache {
		activeCache = cache
	}

	var key CacheKey
	hasKey := false
	if activeCache != nil {
		key, hasKey = activeCache.KeyFor(source, forwardedArgs, opts.NoAlign, cfg)
		if hasKey {
			if cached, ok := activeCache.Lookup(key); ok {
				return FormattedFile{
					Path:     path,
					Contents: cached,
					Changed:  cached != source,
				}, nil
			}
		}
	}

	var contents string
	if opts.NoAlign {
		contents, err = RunQmlformat(ctx, source, forwardedArgs)
	} else {
		contents, err = FormatSource(ctx, source, forwardedArgs, cfg)
	}
	if err != nil {
		return FormattedFile{}, err
	}

	if activeCache != nil && hasKey {
		activeCache.Store(key, contents)
	}

	return FormattedFile{
		Path:     path,
		Contents: contents,
		Changed:  contents != source,
	}, nil
}

func reportSuggestions(w io.Writer, path string, suggestions []Suggestion) {
	for _, s := range suggestions {
		_, _ = fmt.Fprintf(w, "%s:%d:%d: %s\n", path, s.Line, s.Column, s.Message)
		for line := range strings.SplitSeq(s.Code, "\n") {
			_, _ = fmt.Fprintf(w, "    %s\n", line)
		}
		_, _ = fmt.Fprintln(w)
	}
}
