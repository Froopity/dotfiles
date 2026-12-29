Clone with submodules:

```
git clone --recurse-submodules <repo>

# Submodules won't be automatically pulled again unless you set this
git config submodule.recurse true

# Or run this
git submodule update --init --recursive
```

Install everything for a machine (requires `stow` and `make`):

```
make home-pc
```

Run `make` to list the machines. Edit the lists at the top of the `Makefile` to
change what each one gets. It's safe to rerun, e.g. after pulling. Dropping a
unit from a list doesn't remove its links, use `stow -D <unit>` for that.

Install a single unit with

```
stow <unit>
```

Preview changes and conflicts with `stow -nv <unit>`.

Force override of unit with

```
stow --adopt <unit>
git restore .
```

## fish

`fish` is the base package. `wsl` and `work` layer extra `conf.d` files on top.

```
stow fish            # any machine
stow fish wsl work   # work WSL box
```

After stowing, install plugins with fisher:

```
curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source
fisher update
```

### Machine-local config

`conf.d/local.fish` is gitignored (in any package) and auto-sourced by fish.

## git

- `.config/git/config` common settings
- `.local/bin/git-editor` tries nvim then vim
- `.local/bin/git-reparent` rebases a branch after its parent was squash-merged

```
stow bash git
```

## wsl

- `.config/fish/conf.d/wsl-config.fish` WSL/Windows glue for fish
- `.local/bin/git` uses git.exe under `/mnt/c`

## work

Work-specific fish tooling.

## ghostty

```
stow ghostty
```

## ripgrep

```
stow ripgrep
```

Set some default excludes like `.git`, `node_modules`, etc. Requires `RIPGREP_CONFIG_PATH` to be set (done automatically with `fish` or `bash` unit)

## nvim

External tools required:

```
ripgrep
tree-sitter-cli (requires npm)
```

Create the language config file by running `:LangsSync` in nvim. Uncomment any required languages.

Install the CloudFormation language server with:

```
nvim/.config/nvim/install-cfn-lsp.sh
```

