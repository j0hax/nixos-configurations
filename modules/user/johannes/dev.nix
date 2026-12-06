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

      # JavaScript
      nodejs

      # Containers
      podman-tui
      podman-compose
      podlet

      # Coding agents & MCP tooling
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
    ++ (with pkgs.phpPackages; [
      composer
      php-cs-fixer
    ])
  );

  # OpenCode is configured declaratively here; the generated
  # ~/.config/opencode/opencode.json references its API keys and MCP
  # credentials via `{file:...}` substitution of the sops secrets declared in
  # modules/system/opencode.nix.
  programs.opencode = lib.mkIf isDesktop {
    enable = true;
    package = pkgs.unstable.opencode;

    # Terminal client settings (OpenCode 2 global cli.json).
    cli = {
      theme = {
        name = "system";
        mode = "system";
      };
      animations = true;
      session = {
        scrollbar = true;
        thinking = "hide";
        markdown = "rendered";
        verbosity = "medium";
        permissions = "prompt";
      };
      tabs = {
        layout = "horizontal";
        indicators = "status";
      };
      scroll.acceleration = false;
      attention = {
        notifications = true;
        sound = true;
      };
      terminal = {
        title = true;
        copy = "manual";
      };
    };

    agents = ./opencode/agents;

    settings = {
      plugins = [
        "github:BillJr99/opencode-auto-models"
        "context-mode"
      ];
      update = "auto";
      model = "aipril/local-qwen3.8-27b";
      agents = {
        build.model = "hetzner/zai-org/GLM-5.3-Flash";
        plan.model = "hetzner/zai-org/GLM-5.3";
      };
      providers = {
        aipril = {
          name = "AIpril";
          package = "@opencode/ai/providers/openai-compatible";
          settings = {
            baseURL = "https://aipril.intern.b1-systems.de/api";
            apiKey = "{file:${osConfig.sops.secrets."opencode/aipril-api-key".path}}";
          };
        };
        hetzner = {
          name = "Hetzner";
          package = "@opencode/ai/providers/openai-compatible";
          settings = {
            baseURL = "https://inference.hetzner.com/v1";
            apiKey = "{file:${osConfig.sops.secrets."opencode/hetzner-api-key".path}}";
          };
        };
      };
      experimental.todo = true;
      skills = [ "https://lcm-skills-908675.pages.b1s.xyz/" ];
      mcp = {
        timeout = {
          startup = 120000;
          catalog = 120000;
        };
        servers = {
          "Frisia Homepage" = {
            type = "remote";
            url = "https://avfrisia.cv/wp-json/mcp/mcp-adapter-default-server";
            oauth = false;
            headers.Authorization = "{file:${osConfig.sops.secrets."opencode/frisia-homepage-mcp".path}}";
          };
          "FrisenWiki" = {
            type = "remote";
            url = "https://wiki.avfrisia.de/lib/plugins/mcp/mcp.php";
            headers.Authorization = "{file:${osConfig.sops.secrets."opencode/frisenwiki-mcp".path}}";
          };
          "GitHub" = {
            type = "remote";
            url = "https://api.githubcopilot.com/mcp/";
            enabled = true;
            oauth = false;
            headers.Authorization = "{file:${osConfig.sops.secrets."opencode/github-mcp".path}}";
          };
          "Playwright" = {
            type = "local";
            command = [ "playwright-mcp" ];
          };
          "Sequential Thinking" = {
            type = "local";
            command = [ "mcp-server-sequential-thinking" ];
          };
          "NixOS" = {
            type = "local";
            command = [ "mcp-nixos" ];
          };
          "Context Mode" = {
            type = "local";
            command = [
              "npx"
              "-y"
              "context-mode"
              "server"
              "--agent"
              "opencode"
            ];
          };
        };
      };
    };
  };
}
