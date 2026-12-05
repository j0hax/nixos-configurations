{
  pkgs,
  lib,
  osConfig,
  ...
}:
let
  isDesktop = osConfig.jka.desktop.enable;
in
{
  home.packages = lib.optionals isDesktop (
    with pkgs;
    [
      # General tools
      gnumake
      cloc
      hyperfine
      openssl
      xxd
      tree

      # Nix
      nixfmt
      nixpkgs-review
      nil
      nixd
      nix-output-monitor

      # TOML
      taplo

      # YAML
      yaml-language-server
      yamlfmt
      yq
      python3Packages.pyyaml

      # JSON
      jq

      # C / C++
      gcc
      clang-tools
      lldb

      # Shell
      shfmt
      shellcheck

      # LaTeX
      texlab

      # Markdown
      marksman
      markdown-oxide
      harper

      # CSS
      vscode-css-languageserver

      # Go
      go
      delve
      gopls
      hugo

      # Python
      python3
      python3Packages.python-lsp-server

      # Rust
      rustc
      cargo
      rust-analyzer
      rustfmt
      clippy

      # PHP
      php
      intelephense
      phpPackages.composer

      # JavaScript
      nodejs

      # Containers
      podman-tui
      podman-compose
      podlet

      # Coding agents & MCP tooling
      unstable.opencode
      unstable.pi-coding-agent
      unstable.crush

      mcp-nixos
      mcp-server-sequential-thinking
      # mcp-server-memory
      # mcp-server-fetch
      codebase-memory-mcp
      playwright-mcp
      # context-mode (kept for documentation, installed as native OpenCode)
    ]
  );
}
