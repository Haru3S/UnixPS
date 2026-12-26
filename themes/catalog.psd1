# SPDX-License-Identifier: GPL-3.0-or-later
@{
    Profiles = @{
        Default = 'default'
        'Catppuccin Mocha' = 'catppuccin-mocha'
        Dracula = 'dracula'
        Nord = 'nord'
    }
    Aliases = @{
        Catppuccin = 'Catppuccin Mocha'
        'catppuccin-mocha' = 'Catppuccin Mocha'
        Classic = 'Default'
    }
    Deprecated = @{
        Classic = "Classic now uses Default's terminal ANSI colors. Choose Default explicitly when convenient; your configuration has not been changed."
    }
    Removed = @{
        Volcanic = 'Choose Dracula, Nord, Catppuccin Mocha, or Default explicitly.'
        Sakura = 'Choose Dracula, Nord, Catppuccin Mocha, or Default explicitly.'
    }
}
