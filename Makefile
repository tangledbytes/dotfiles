OS = $(shell uname)

seed:
	./seed.sh

setup: seed
	@# Keep shared app directories outside the Stow package trees.
	@for dir in "$(HOME)/.config" "$(HOME)/.local" "$(HOME)/.local/share"; do \
		if [ -L "$$dir" ]; then \
			printf 'Stow setup requires a real directory at %s. Migrate the symlink before rerunning make setup.\n' "$$dir" >&2; \
			exit 1; \
		fi; \
	done
	stow -t $(HOME) zsh
	stow -t $(HOME) nvim
	stow -t $(HOME)/bin bin
	stow -t $(HOME) tmux
	stow -t $(HOME) alacritty
	stow -t $(HOME) ghostty
	stow -t $(HOME) wezterm
	stow -t $(HOME) zed
	@if [ "$(OS)" = "Darwin" ]; then \
		echo "Setting up MacOS specific dotfiles"; \
		stow -t $(HOME) karabiner; \
		stow -t $(HOME) hammerspoon; \
	fi
