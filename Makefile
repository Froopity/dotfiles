# Which stow packages each machine gets. Usage: make <machine>

BASE := bash git vim
DEV := $(BASE) fish lazygit nvim ripgrep tmux

plum := $(DEV) ghostty
macbook := $(DEV) ghostty
watermelon := $(BASE) tmux
work-pc := $(DEV) wsl work
windows-pc := $(DEV) wsl
cattle-server := $(BASE)

MACHINES := plum macbook watermelon work-pc windows-pc cattle-server

.PHONY: help $(MACHINES)
.NOTPARALLEL:

help:
	@echo "Usage: make <machine>"
	@$(foreach m,$(MACHINES),printf '  %-14s %s\n' '$(m)' '$($(m))';)

$(MACHINES):
	@# Real directories, so stow links inside them instead of linking them whole
	@mkdir -p "$(HOME)/.config/fish/conf.d" "$(HOME)/.local/bin"
	stow --restow --target="$(HOME)" $($@)
