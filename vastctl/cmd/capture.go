package cmd

import (
	"github.com/spf13/cobra"
)

var captureCmd = &cobra.Command{
	Use:     "captureScreenImage",
	Aliases: []string{"capture"},
	Short:   "Take screenshots",
	Long:    "Capture the screen, a region, or a window via vast-shell's screenshot service (captureScreenImage).",
}

var captureAllCmd = &cobra.Command{
	Use:   "all [action]",
	Short: "Screenshot all monitors",
	Args:  cobra.MaximumNArgs(1),
	RunE: func(cmd *cobra.Command, args []string) error {
		return ipcCallVoid("captureScreenImage", "all", actionOrDefault(args, "copy"))
	},
}

var captureScreenCmd = &cobra.Command{
	Use:   "screen [action]",
	Short: "Screenshot the active screen",
	Args:  cobra.MaximumNArgs(1),
	RunE: func(cmd *cobra.Command, args []string) error {
		return ipcCallVoid("captureScreenImage", "screen", actionOrDefault(args, "copy"))
	},
}

var captureRegionCmd = &cobra.Command{
	Use:   "region [action]",
	Short: "Screenshot or OCR a selected region (copy, save, save+copy, ocr)",
	Args:  cobra.MaximumNArgs(1),
	RunE: func(cmd *cobra.Command, args []string) error {
		return ipcCallVoid("captureScreenImage", "region", actionOrDefault(args, "copy"))
	},
}

var captureOcrCmd = &cobra.Command{
	Use:   "ocr",
	Short: "Extract text (OCR) from a selected region to clipboard",
	Args:  cobra.NoArgs,
	RunE: func(cmd *cobra.Command, args []string) error {
		return ipcCallVoid("captureScreenImage", "ocr")
	},
}

var captureWindowCmd = &cobra.Command{
	Use:   "window [action]",
	Short: "Screenshot a selected window",
	Args:  cobra.MaximumNArgs(1),
	RunE: func(cmd *cobra.Command, args []string) error {
		return ipcCallVoid("captureScreenImage", "window", actionOrDefault(args, "copy"))
	},
}

func init() {
	rootCmd.AddCommand(captureCmd)
	captureCmd.AddCommand(captureAllCmd)
	captureCmd.AddCommand(captureScreenCmd)
	captureCmd.AddCommand(captureRegionCmd)
	captureCmd.AddCommand(captureWindowCmd)
	captureCmd.AddCommand(captureOcrCmd)
}
