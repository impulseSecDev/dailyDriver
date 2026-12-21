{ config, pkgs, lib, inputs, ... }:
{
  services.open-webui = {
    enable = true;
    host = "127.0.0.1";
    port = 8080;
    environment = {
      ANONYMIZED_TELEMETRY = "False";
      SCARF_NO_ANALYTICS = "True";
      DO_NOT_TRACK = "True";
      WEBUI_AUTH = "True";
      WEBUI_URL = "https://gpt.mesh.loranjennings.com";
      #CORS_ALLOW_ORIGIN = "https://gpt.mesh.loranjennings.com;http://127.0.0.1:8080;http://localhost:8080";
      ENABLE_OLLAMA_API = "False";
      ENABLE_WEBSOCKET_SUPPORT = "True";
      DEVICE_TYPE = "cpu";
      AIOHTTP_CLIENT_TIMEOUT = "600";
      UVICORN_WORKERS = "1";
      WEBSOCKET_PING_INTERVAL = "10";
      WEBSOCKET_PING_TIMEOUT = "60";
      FRONTEND_BUILD_DIR = "/var/lib/open-webui/build";
      DATA_DIR = "/var/lib/open-webui/data";
      STATIC_DIR = "/var/lib/open-webui/static";
    };
  };

  services.llama-cpp = {
    enable = true;
    package = pkgs.llama-cpp-vulkan;
    settings = {
      host = "127.1.0.1";
      port = 8080;
      models-dir = "/var/lib/models/";
      models-max = 1;
      models-preset = pkgs.writeText "llama-presets.ini" ''
        [*]
        n-gpu-layers = 99
        cpu-moe = true
        batch-size = 2048
        ubatch-size = 2048
        parallel = 2
        ctx-size = 65536
        flash-attn = on
        cache-type-k = q8_0
        cache-type-v = q4_0
        jinja = true
        no-reasoning-preserve = true
        sleep-idle-seconds = 1800

        [Swift-1.5-Qwen3.8-27B-GSQ-RCO-IQ3_S-mtp]
        spec-type = draft-mtp
        spec-draft-n-max = 3

        [Qwen4]
        model = /var/lib/models/Qwen4-35B-A3B-GGUF/UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf
        mmproj = /var/lib/models/Qwen4-35B-A3B-GGUF/mmproj-BF16.gguf
        load-mode = mmap
        lazy-mode = on
        spec-type = draft-mtp
        spec-draft-n-max = 3
        n-cpu-moe = 12
        moe-cache-mib = 4096
        moe-cache-cpu-share = 0.95
        override-tensor = per_layer_token_embd=CPU
        temp = 1.0
        top-p = 0.95
        top-k = 20
        min-p = 0.0
        ctx-size = 204800
        cache-type-k = q8_0
        cache-type-v = q8_0

        [Qwen4-Uncensored]
        model = /var/lib/models/Qwen4-35B-Uncensored-Heretic-v3/UD-Q4_K_XL/Qwen4-35B-A3B-Uncensored-Heretic-v3-UD-Q4_K_XL-00001-of-00002.gguf
        mmproj = /var/lib/models/Qwen4-35B-Uncensored-Heretic-v3/mmproj-Qwen4-35B-A3B-BF16.gguf
        load-mode = mmap
        lazy-mode = on
        spec-type = draft-mtp
        spec-draft-n-max = 3
        n-cpu-moe = 12
        moe-cache-mib = 4096
        moe-cache-cpu-share = 0.95
        override-tensor = per_layer_token_embd=CPU
        temp = 1.0
        top-p = 0.95
        top-k = 20
        min-p = 0.0
        ctx-size = 204800
        cache-type-k = q8_0
        cache-type-v = q8_0

        [Qwen4-Uncensored-B]
        model = /var/lib/models/Qwen4-35B-A3b-Uncensored-GGUF/Qwen4-AD-IQ3_S/Qwen4-35B-A3B-Uncensored-AD-IQ3_S-00001-of-00002.gguf
        mmproj = /var/lib/models/Qwen4-35B-A3b-Uncensored-GGUF/mmproj-Qwen4-35B-A3B-BF16.gguf
        load-mode = mmap
        lazy-mode = on
        spec-type = draft-mtp
        spec-draft-n-max = 3
        n-cpu-moe = 14
        moe-cache-mib = 4096
        moe-cache-cpu-share = 0.95
        override-tensor = per_layer_token_embd=CPU
        temp = 1.0
        top-p = 0.95
        top-k = 20
        min-p = 0.0
        ctx-size = 204800
        cache-type-k = q8_0
      '';
    };
  };

  systemd.services.llama-cpp.serviceConfig = {
    CacheDirectory = "llama-cpp";
    Environment = "XDG_CACHE_HOME=/var/cache/llama-cpp";
  };
}

