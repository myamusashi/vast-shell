package cmd

import (
	"errors"
	"os"

	"github.com/myamusashi/vast-shell/vastctl/internal/ipc"
	"github.com/myamusashi/vast-shell/vastctl/internal/templates"
	"github.com/myamusashi/vast-shell/vastctl/internal/wallpaper"
	"github.com/spf13/cobra"
)

func colorRenderCommand() *cobra.Command {
	var palettePath string
	var templateName string
	var wallpaperPath string

	command := &cobra.Command{
		Use:   "render",
		Short: "Render the configured color templates",
		Long: "Render every enabled template of the template list with the current palette. " +
			"The palette comes from the shell, so the rendered files always match the live colors. " +
			"A palette file takes its place, for a shell that shows a palette of its own. " +
			"An output file that is already there is replaced.",
		Args: cobra.NoArgs,
		RunE: func(cmd *cobra.Command, args []string) error {
			mode, err := cmd.Flags().GetString("mode")
			if err != nil {
				return err
			}
			scheme, err := cmd.Flags().GetString("scheme")
			if err != nil {
				return err
			}
			tinted, err := cmd.Flags().GetBool("tinted")
			if err != nil {
				return err
			}
			configPath := templates.DefaultConfigPath()
			if configPath == "" {
				return errors.New("cannot locate the template list: the home directory is unknown")
			}
			renderer := templates.Renderer{
				ConfigPath: configPath,
				Source:     shellPaletteSource{tinted: tinted},
				Out:        os.Stdout,
				Stderr:     os.Stderr,
			}
			return renderer.Render(templates.RenderOptions{
				PalettePath:  palettePath,
				Wallpaper:    wallpaperPath,
				Mode:         mode,
				Scheme:       scheme,
				TemplateName: templateName,
			})
		},
	}
	command.Flags().StringVar(&palettePath, "palette", "", "Render with the palette in this file instead of the one from the wallpaper")
	command.Flags().StringVar(&templateName, "template", "", "Render only the template with this name")
	command.Flags().StringVar(&wallpaperPath, "wallpaper", "", "Render from this wallpaper instead of the current one")
	return command
}

type shellPaletteSource struct {
	tinted bool
}

func (shellPaletteSource) CurrentWallpaper() (string, error) {
	return ipc.Call("img", "get")
}

func (s shellPaletteSource) paletteAction() string {
	if s.tinted {
		return "generateTinted"
	}
	return "generate"
}

func (s shellPaletteSource) Palette(wallpaperPath, mode, scheme string) (map[string]string, error) {
	colors, _, err := s.PaletteWithMode(wallpaperPath, mode, scheme)
	return colors, err
}

func (s shellPaletteSource) PaletteWithMode(wallpaperPath, mode, scheme string) (map[string]string, string, error) {
	image, err := wallpaper.PaletteImage(wallpaperPath)
	if err != nil {
		return nil, "", err
	}
	output, err := ipc.Call("color", s.paletteAction(), image, mode, scheme)
	if err != nil {
		return nil, "", err
	}
	return templates.ParsePaletteWithMode(output)
}

func init() {
	colorCmd.AddCommand(colorRenderCommand())
}
