package cmd

import (
	"fmt"
	"os"

	"github.com/myamusashi/vast-shell/vastctl/internal/qmlformat"
	"github.com/spf13/cobra"
)

var fmtCmd = newFmtCommand()

func newFmtCommand() *cobra.Command {
	var opts qmlformat.Options

	command := &cobra.Command{
		Use:   "fmt [flags] [filenames...]",
		Short: "Format QML files with alignment, ordering, and spacing passes",
		Long: "Wraps Qt's qmlformat and applies QML member column alignment, consecutive assignment " +
			"and enum alignment, import grouping, member ordering, component/function spacing, " +
			"and optional long-ternary rewrite suggestions.",
		RunE: func(cmd *cobra.Command, args []string) error {
			runOpts := opts
			if cmd.Flags().Changed("jobs") && runOpts.Jobs < 1 {
				return fmt.Errorf("invalid --jobs %d: must be >= 1", runOpts.Jobs)
			}
			runOpts.Filenames = args
			return qmlformat.Run(cmd.Context(), runOpts, os.Stdout, cmd.ErrOrStderr())
		},
	}

	flags := command.Flags()
	flags.BoolVarP(&opts.Verbose, "verbose", "V", false, "Verbose mode; outputs more detailed information")
	flags.BoolVar(&opts.WriteDefaults, "write-defaults", false, "Write default settings to .qmlformat.ini and exit")
	flags.BoolVar(&opts.OutputOptions, "output-options", false, "Output available qmlformat options and default values in JSON")
	flags.BoolVar(&opts.IgnoreSettings, "ignore-settings", false, "Ignore all .qmlformat.ini settings files and only use CLI options")
	flags.StringVarP(&opts.Files, "files", "F", "", "Format all files listed in file")
	flags.BoolVar(&opts.DryRun, "dry-run", false, "Print the settings file that would be used")
	flags.StringVarP(&opts.Settings, "settings", "s", "", "Use the specified .qmlformat.ini file as the only configuration source")
	flags.BoolVarP(&opts.Inplace, "inplace", "i", false, "Edit files in place instead of outputting to stdout")
	flags.BoolVarP(&opts.Tabs, "tabs", "t", false, "Use tabs instead of spaces")
	flags.StringVarP(&opts.IndentWidth, "indent-width", "w", "", "How many spaces are used when indenting")
	flags.StringVarP(&opts.ColumnWidth, "column-width", "W", "", "Break lines exceeding this width (-1 disables wrapping)")
	flags.BoolVarP(&opts.Normalize, "normalize", "n", false, "Reorder and sort object members according to project conventions")
	flags.StringVarP(&opts.Newline, "newline", "l", "", "Override the newline format (native, macos, unix, windows)")
	flags.BoolVar(&opts.ObjectsSpacing, "objects-spacing", false, "Forward --objects-spacing to qmlformat")
	flags.BoolVar(&opts.FunctionsSpacing, "functions-spacing", false, "Forward --functions-spacing to qmlformat")
	flags.BoolVar(&opts.GroupAttributesTogether, "group-attributes-together", false, "Forward --group-attributes-together to qmlformat")
	flags.BoolVarP(&opts.SortImports, "sort-imports", "S", false, "Group and sort imports according to project conventions")
	flags.BoolVar(&opts.SingleLineEmptyObjects, "single-line-empty-objects", false, "Write empty objects on a single line")
	flags.StringVar(&opts.SemicolonRule, "semicolon-rule", "", "Specify the semicolon rule (always, essential)")

	flags.BoolVar(&opts.NoAlign, "no-align", false, "Do not align members; behave like plain qmlformat")
	flags.StringVar(&opts.AlignConfig, "align-config", "", "Explicit .qmlformat.toml path instead of upward discovery")
	flags.BoolVar(&opts.Check, "check", false, "Exit non-zero if any file would be reformatted, without writing")
	flags.BoolVar(&opts.Suggest, "suggest", false, "Report long ternary expressions with suggested rewrites without modifying files")
	flags.BoolVar(&opts.NoCache, "no-cache", false, "Do not read or write the formatting cache")
	flags.IntVarP(&opts.Jobs, "jobs", "j", 0, "Number of files formatted in parallel (defaults to available CPU cores)")

	return command
}

func init() {
	rootCmd.AddCommand(fmtCmd)
}
