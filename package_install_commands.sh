#!/usr/bin/env bash

# Detect OS
if [ -f /etc/os-release ]; then
	source /etc/os-release
	if [[ "$ID" == "arch" || "$ID_LIKE" == "arch" ]]; then
		echo "Detected: Arch Linux"
		SYSTEM="arch"
	elif [[ "$ID" == "fedora" || "$ID_LIKE" == "fedora" ]]; then
		echo "Detected: Fedora Linux"
		SYSTEM="fedora"
		sudo dnf copr enable dejan/lazygit
	elif command -v apt-get >/dev/null 2>&1; then
		echo "Detected: Debian-based Linux ($ID)"
		SYSTEM="debian"
	else
		echo "Detected: Other Linux ($ID)"
		SYSTEM="linux"
	fi
elif [[ "$(uname)" == "Darwin" ]]; then
	echo "Detected: macOS"

	if [[ "$(uname -m)" == "x86_64" ]]; then
		echo "Architecture: Intel"
		SYSTEM="macOS-intel"
	elif [[ "$(uname -m)" == "arm64" ]]; then
		echo "Architecture: Apple Silicon"
		SYSTEM="macOS-arm"
	else
		echo "Unsupported macOS architecture: $(uname -m)"
		exit 2
	fi

else
	echo -e "\n\n-------------------WARNING: Unknown OS---------------------------------\n\n"
	printf "Check package_install.sh, and manually download the packages\n"
	exit 2
fi

# Packages list (common for all supported systems)
PKGS=(
	zsh
	zoxide
	atuin
	thefuck
	fzf
	bat
	ripgrep
	fd
	tmux
	lf
	lsd
	lazygit
	neovim
	eza
	jq
	tree
	kitty
	git
	coreutils
	curl
	wget

	# for neovim
	tree-sitter-cli
	npm
	luarocks
	# luarocks is for neovim image.nvim, but fuck it, putting it here
	# mpc and mpd are just so one part of polybar and waybar isn't fucked
	mpc
	mpd

	# just more stuff to install. bc is used by i3 bottom polybar
	# A math bash util
	bc
	btop
)

# Need ruby/gem for solargraph
# Need go for gopls
# But it's extra, get it yourself

ARCH_PKG=(
	xclip
	wl-clipboard
	neofetch
)

DEBIAN_EXTRA_PKG=(
	build-essential
	libssl-dev
	pkg-config
	libmagic-dev
	unzip
	fontconfig
	python3-venv
)

ALL_PKGS=(
	"${PKGS[@]}"
	"${ARCH_PKG[@]}"
)

DEBIAN_PKG=(
	"${DEBIAN_EXTRA_PKG[@]}"
	"${PKGS[@]}"
)

have() { command -v "$1" >/dev/null 2>&1; }

replace_pkg() {
	local -n arr=$1
	local old=$2 new=$3 i
	for i in "${!arr[@]}"; do
		if [[ "${arr[i]}" == "$old" ]]; then
			arr[i]="$new"
		fi
	done
}

remove_pkg() {
	local -n arr=$1
	shift
	local new=() p r skip
	for p in "${arr[@]}"; do
		skip=0
		for r in "$@"; do
			[[ "$p" == "$r" ]] && skip=1
		done
		((skip)) || new+=("$p")
	done
	arr=("${new[@]}")
}

pkg_install() {
	if have yay; then
		yay -S --needed --noconfirm "$@"
	elif have paru; then
		paru -S --needed --noconfirm "$@"
	elif have pacman; then
		sudo pacman -S --needed --noconfirm "$@"
	elif have dnf; then
		sudo dnf install -y "$@"
	elif have brew; then
		brew install "$@"
	elif have port; then
		sudo port install "$@"
	elif have zypper; then
		sudo zypper install -y "$@"
	elif have apt; then
		sudo apt update
		sudo apt install -y "$@"
	else
		echo "no supported package manager found" >&2
		return 1
	fi
}

# Install packages
if [[ "$SYSTEM" == "arch" ]]; then
	echo -e "\n\n--------Installing Arch Linux Packages -------------\n\n"
	if have yay; then
		echo "Using yay to install packages..."
		yay -S --needed --noconfirm "${ALL_PKGS[@]}"
	elif have paru; then
		echo "Using paru to install packages..."
		paru -S --needed --noconfirm "${ALL_PKGS[@]}"
	else
		echo "Falling back to pacman..."
		sudo pacman -S --needed "${ALL_PKGS[@]}"
	fi

elif [[ "$SYSTEM" == "fedora" ]]; then
	echo -e "\n\n--------Installing Fedora Packages -------------\n\n"
	# --skip-unavailable avoids failure if a package doesn't exist
	sudo dnf install -y "${PKGS[@]}" --skip-unavailable

elif [[ "$SYSTEM" == "macOS-arm" ]]; then
	echo -e "\n\n--------Installing macOS Packages -------------\n\n"
	if ! have brew; then
		echo "Homebrew is not installed. Please install Homebrew first."
		exit 1
	fi
	brew install "${PKGS[@]}"

elif [[ "$SYSTEM" == "macOS-intel" ]]; then
	echo -e "\n\n--------Installing macOS Packages -------------\n\n"
	if ! have port; then
		echo "MacPorts is not installed. Please install MacPorts first."
		exit 1
	fi
	sudo port install "${PKGS[@]}"

elif [[ "$SYSTEM" == "debian" ]]; then
	echo -e "\n\n =========== We are on DEBIAN ========= \n\n"
	sudo apt update
	replace_pkg DEBIAN_PKG fd fd-find
	remove_pkg DEBIAN_PKG neovim
	sudo apt install -y "${DEBIAN_PKG[@]}"
	mkdir -p ~/.local/bin
	ln -sf "$(command -v fdfind)" ~/.local/bin/fd
	ln -sf "$(command -v batcat)" ~/.local/bin/bat
	# Neovim is installed another way
else
	echo -e "\n\n--------Installing Other Linux Packages -------------\n\n"
	# Try apt (Debian/Ubuntu), zypper (openSUSE), or pacman fallback
	if have zypper; then
		sudo zypper install -y "${PKGS[@]}"
	elif have pacman; then
		sudo pacman -S --needed "${PKGS[@]}"
	else
		echo "No known package manager found. Please install manually: ${PKGS[*]}"
	fi
fi

# Note: pip / conda setup handled separately as needed
