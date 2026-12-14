{
  pkgs,
  config,
  lib,
  ...
}:
let
  cfg = config.services.bastion;
  authDomain = "${cfg.settings.authPrefix}.${cfg.settings.rootDomain}";
  vpnDomain = "${cfg.settings.vpnPrefix}.${cfg.settings.rootDomain}";
  relayDomain = "${cfg.settings.relaySubdomain}.${cfg.settings.rootDomain}";
  proxySubdomain = "${cfg.settings.proxySubdomain}.${vpnDomain}";
in
{
  imports = [
    ../../modules/netbird-proxy.nix
  ];
  options = {
    services.bastion = {
      enable = lib.mkEnableOption "Bastion server with VPN and Gateway";
      settings = lib.mkOption {
        type = lib.types.submodule {
          options = {
            "email" = lib.mkOption {
              type = lib.types.str;
              default = "santiwilly@gmail.com";
              description = "Email used to configure the bastion: acme and kanidm admin email";
            };
            "rootDomain" = lib.mkOption {
              type = lib.types.str;
              default = "woile.eu";
              description = "Base domain from which the VPN and Auth subdomains will be generated, it's not used for anything else";
            };
            "vpnPrefix" = lib.mkOption {
              type = lib.types.str;
              default = "vpn";
              description = "Prefix attached to rootDomain when creating the VPN sub domain";
            };
            "authPrefix" = lib.mkOption {
              type = lib.types.str;
              default = "auth";
              description = "Prefix attached to rootDomain when creating the Auth sub domain";
            };
            "relaySubdomain" = lib.mkOption {
              type = lib.types.str;
              default = "relay-eu";
              description = "Relay subdomain under the rootDomain";
            };
            "proxySubdomain" = lib.mkOption {
              type = lib.types.str;
              default = "in";
              description = "Netbird proxy subdomain, also a wildcard. Sits inside the vpn domain.";
            };
          };
        };
      };
    };
  };

  config = lib.mkIf cfg.enable {
    # TLS configuration
    security.acme = {
      acceptTerms = true;
      defaults.email = cfg.settings.email;

      certs = {
        "${authDomain}" = {
          extraDomainNames = [
            vpnDomain
            relayDomain
            # newAuthDomain
          ];
          # Run the ACME challenge server on an internal port
          # Using :3000 is dual stack: ipv6 and ipv4
          listenHTTP = ":3000";

          # Make the certs readable by the 'acme' group
          group = "acme";

          # Automatically restart Traefik and Kanidm when the certificate renews
          reloadServices = [
            "traefik.service"
            "kanidm.service"
          ];
        };

        "${proxySubdomain}" = {
          domain = "${proxySubdomain}";
          extraDomainNames = [ "*.${proxySubdomain}" ];
          # https://go-acme.github.io/lego/dns/
          dnsProvider = "scaleway";
          dnsResolver = "1.1.1.1:53";

          # Provider API tokens
          environmentFile = config.age.secrets.acme_proxy_dns.path;
          group = "acme";
          dnsAuthoritativePropagationCheck = true;
          dnsRecursivePropagationCheck = true;
          # Reload services that consume this cert
          reloadServices = [
            "traefik.service"
            "netbird-proxy.service" # or docker restart hook if NetBird runs in containers
          ];
        };
      };
    };

    # Open firewall
    networking.firewall.allowedTCPPorts = [
      80
      443
      3636 # Kanidm LDAP (LDAPS)
    ];
    networking.firewall.allowedUDPPorts = [
      51821 # netbird client
    ];

    # Register Secrets
    age.secrets.kanidm_admin_password = {
      file = ../../security/secrets/kanidm_admin_password.age;
      owner = "kanidm";
      group = "kanidm"; # Optional, but good practice
    };
    age.secrets.kanidm_idm_admin_password = {
      file = ../../security/secrets/kanidm_idm_admin_password.age;
      owner = "kanidm";
      group = "kanidm"; # Optional, but good practice
    };
    # Netbird Secrets
    age.secrets.netbird_mgmt_secret = {
      file = ../../security/secrets/netbird_mgmt_secret.age;
      owner = "netbird-management";
      group = "netbird-management";
    };
    age.secrets.netbird_turn_password = {
      file = ../../security/secrets/netbird_turn_password.age;
      owner = "netbird-management";
      group = "netbird-management";
      mode = "0400";
    };

    age.secrets.acme_proxy_dns = {
      file = ../../security/secrets/acme_proxy_dns.age;
      owner = "acme";
      group = "acme";
      mode = "0400";
    };

    age.secrets.netbird_proxy_token = {
      file = ../../security/secrets/netbird_proxy_token.age;
      owner = "root";
      group = "root";
      mode = "0400";
    };

    # Authentication
    services.kanidm = {
      package = pkgs.kanidm_1_12.withSecretProvisioning;

      server = {
        enable = true;
        settings = {
          domain = authDomain;
          origin = "https://${authDomain}";
          bindaddress = "[::]:8443";
          ldapbindaddress = "[::]:3636";

          # db_path = "/var/lib/kanidm/kanidm.db";
          # Point directly to the NixOS ACME certificates
          tls_chain = "/var/lib/acme/${authDomain}/fullchain.pem";
          tls_key = "/var/lib/acme/${authDomain}/key.pem";

          # Log level (optional)
          log_level = "info";
          # [http_client_address_info]
          http_client_address_info = {
            x-forward-for = [
              "127.0.0.1"
              "::1"
            ];
          };

          online_backup = {
            versions = 2;
            schedule = "00 04 * * *";
          };
          #   # OR
          # [http_client_address_info]
          # x-forward-for = ["127.0.0.1", "127.0.0.0/8"]
        };
      };
      # Commands:
      # kanidm login --name USERNAME
      client = {
        enable = true;
        settings.uri = "https://${authDomain}";
      };
      provision = {
        enable = true;
        # Files containing the plaintext initial passwords
        # Provisioned via agenix
        adminPasswordFile = config.age.secrets.kanidm_admin_password.path;
        # Identity Management Administrator: for regular use, bound to kanidm acl rules
        idmAdminPasswordFile = config.age.secrets.kanidm_idm_admin_password.path;
        persons = {
          woile = {
            displayName = "Santi";
            mailAddresses = [ "santiwilly@gmail.com" ];
            groups = [
              "media_users"
              "media_admin"
              "vpn_users"
              "ldap_users"
              # "ai_users"
              # "ai_admins"
            ];
          };
          larita = {
            displayName = "Laris";
            mailAddresses = [ "larasitruk@gmail.com" ];
            groups = [
              "media_users"
              "vpn_users"
              # "ai_users"
            ];
          };
          susana = {
            displayName = "Susi";
            mailAddresses = [ "susanawx@gmail.com" ];
            groups = [
              "media_users"
              "vpn_users"
              # "ai_users"
            ];
          };
        };

        groups = {
          media_users = {
            overwriteMembers = false;
          };
          media_admin = {
            overwriteMembers = false;
          };
          vpn_users = {
            overwriteMembers = false;
          };
          ldap_users = {
            overwriteMembers = false;
          };
          # ai_users = {
          #   overwriteMembers = false;
          # };
          # ai_admins = {
          #   overwriteMembers = false;
          # };
        };
        systems.oauth2 = {
          netbird = {
            displayName = "Netbird VPN";
            originLanding = "https://${vpnDomain}";
            originUrl = [
              "https://${vpnDomain}/auth"
              "https://${vpnDomain}/silent-renew"
              # Allow NetBird Reverse Proxy SSO callback
              "https://${vpnDomain}/api/reverse-proxy/callback"
            ];
            enableLocalhostRedirects = true;
            public = true; # Required for Netbird's Single Page App (Dashboard)
            scopeMaps = {
              vpn_users = [
                "openid"
                "profile"
                "email"
                "offline_access"
              ];
            };
          };

          # librechat = {
          #   displayName = "LibreChat";
          #   originLanding = "https://chat.${proxySubdomain}";
          #   originUrl = [
          #     "https://chat.${proxySubdomain}/auth"
          #     "https://chat.${proxySubdomain}/api/admin/oauth/openid/callback"
          #     "https://chat.${proxySubdomain}/oauth/openid/callback"
          #   ];
          #   enableLocalhostRedirects = true;
          #   public = true;
          #   scopeMaps = {
          #     ai_users = [
          #       "openid"
          #       "profile"
          #       "email"
          #       "offline_access"
          #       "ai_users"
          #     ];
          #   };
          # };

        };
      };
    };

    # Override Nginx just to serve the Netbird Dashboard locally for Traefik
    services.nginx = {
      enable = true;
      virtualHosts."${vpnDomain}" = {
        enableACME = lib.mkForce false;
        forceSSL = lib.mkForce false;
        # serverAliases = [  ];
        listen = lib.mkForce [
          {
            addr = "[::1]";
            port = 8080;
          }
        ];
      };
    };
    services.netbird.server = {
      enable = true;
      domain = vpnDomain;

      management = {
        enable = true;
        domain = vpnDomain;
        dnsDomain = vpnDomain;
        turnDomain = vpnDomain;

        enableNginx = false; # Handled by Traefik

        oidcConfigEndpoint = "https://${authDomain}/oauth2/openid/netbird/.well-known/openid-configuration";

        settings = {
          HttpConfig = {
            AuthAudience = "netbird";
            AuthIssuer = "https://${authDomain}/oauth2/openid/netbird";
            AuthClientID = "netbird";
            AuthCallbackURL = "https://${vpnDomain}/api/reverse-proxy/callback";
          };
          PKCEAuthorizationFlow = {
            ProviderConfig = {
              UseIDToken = true;
            };
          };
          DeviceAuthorizationFlow = {
            ProviderConfig = {
              UseIDToken = true;
            };
          };
          DataStoreEncryptionKey = {
            _secret = config.age.secrets.netbird_mgmt_secret.path;
          };
          TURNConfig = {
            Secret = {
              _secret = config.age.secrets.netbird_turn_password.path;
            };
            Turns = [ ];
          };
          Relay = {
            Addresses = [ "rels://${relayDomain}:443" ];
            CredentialsTTL = "24h0m0s";
            Secret = {
              _secret = config.age.secrets.netbird_turn_password.path;
            };
          };
          Stuns = [
            {
              URI = "stun:${vpnDomain}:3479";
              Proto = "udp";
            }
          ];
        };
      };

      dashboard = {
        enable = true;
        domain = vpnDomain;
        enableNginx = true;
        settings = {
          AUTH_AUTHORITY = "https://${authDomain}/oauth2/openid/netbird";
          AUTH_CLIENT_ID = "netbird";
          AUTH_SUPPORTED_SCOPES = "openid profile email";
          AUTH_REDIRECT_URI = "/auth";
          AUTH_SILENT_REDIRECT_URI = "/silent-renew";
          NETBIRD_AGENT_NETWORK_ENABLED = true;
          # NETBIRD_AGENT_NETWORK_ONLY = false;
          NETBIRD_CLOUD = false;
          NETBIRD_LICENSED = false;
          NETBIRD_ANNOUNCEMENT = "";
        };
      };
    };

    services.netbird.relay = {
      enable = true;
      settings = {
        listen-address = ":33081";
        exposed-address = "rels://${relayDomain}:443";
        log-level = "info";
        enable-stun = true;
        stun-ports = [ 3479 ];
      };
      openFirewall = true;
      authSecretFile = config.age.secrets.netbird_turn_password.path;
    };

    services.netbird.proxy = {
      enable = true;
      settings = {
        domain = proxySubdomain;
        cert-dir = "/var/lib/acme/${proxySubdomain}";
        mgmt = "https://${vpnDomain}:443";
        require-subdomain = true;
      };
      environment = {
        NB_PROXY_PRIVATE = true;
        NB_PROXY_LOG_LEVEL = "info";
        NB_PROXY_ALLOW_INSECURE = true;
      };

      proxyTokenFile = config.age.secrets.netbird_proxy_token.path;
    };

    systemd.services.netbird-management = {
      serviceConfig = {
        User = "netbird-management";
        Group = "netbird-management";
      };
      after = [
        "traefik.service"
        "kanidm.service"
      ];
      wants = [
        "traefik.service"
        "kanidm.service"
      ];
    };

    age.secrets.netbird_amaru_setup_key = {
      file = ../../security/secrets/netbird_amaru_setup_key.age;
      owner = "netbird-wt0";
      group = "netbird-wt0";
      mode = "0440";
    };
    services.netbird.clients.wt0 = {
      environment = {
        # Forces the client to communicate with the self-hosted control plane
        NB_MANAGEMENT_URL = "https://${vpnDomain}";
      };
      # environment = {
      #   HOME = "/var/lib/netbird-wt0";
      # };

      # dir = {
      #   state = "/var/lib/netbird-wt0";
      # };

      # Automatically login to your Netbird network with a setup key
      # This is mostly useful for server computers.
      # For manual setup instructions, see the wiki page section below.
      login = {
        enable = true;

        # Path to a file containing the setup key for your peer
        # NOTE: if your setup key is reusable, make sure it is not copied to the Nix store.
        setupKeyFile = config.age.secrets.netbird_amaru_setup_key.path;
      };

      # Port used to listen to wireguard connections
      port = 51821;

      # Set this to true if you want the GUI client
      ui.enable = false;

      # This opens ports required for direct connection without a relay
      openFirewall = true;

      # This opens necessary firewall ports in the Netbird client's network interface
      openInternalFirewall = true;
    };
    services.resolved.enable = true;

    # Reverse proxy
    services.traefik = {
      enable = true;

      staticConfigOptions = {
        entryPoints = {
          web = {
            address = "[::]:80";
            asDefault = true;
            http.redirections.entrypoint = {
              to = "websecure";
              scheme = "https";
            };
          };

          websecure = {
            address = "[::]:443";
            asDefault = true;
            # http.tls.certResolver = "letsencrypt";
          };
        };

        log = {
          level = "INFO";
          format = "json";
        };

        # certificatesResolvers.letsencrypt.acme = {
        #   email = "santiwilly@gmail.com";
        #   storage = "${config.services.traefik.dataDir}/acme.json";
        #   httpChallenge.entryPoint = "web";
        # };

        ping = {
          manualRouting = true;
        };
        # Access the Traefik dashboard on <Traefik IP>:8080 of your server
        # api.dashboard = true;
        # api.insecure = true;
      };
      # Dynamic Configuration
      dynamicConfigOptions = {
        tls.certificates = [
          {
            certFile = "/var/lib/acme/${authDomain}/fullchain.pem";
            keyFile = "/var/lib/acme/${authDomain}/key.pem";
          }
          # {
          #   certFile = "/var/lib/acme/${vpnDomain}/fullchain.pem";
          #   keyFile = "/var/lib/acme/${vpnDomain}/key.pem";
          # }
        ];

        # For netbird proxy
        tcp = {
          routers = {
            netbird-proxy = {
              rule = "HostSNI(`*.${proxySubdomain}`) || HostSNI(`${proxySubdomain}`)";
              entryPoints = [ "websecure" ];
              tls.passthrough = true;
              service = "netbird-proxy-svc";
            };
          };

          services = {
            netbird-proxy-svc = {
              loadBalancer = {
                proxyProtocol.version = 2;
                servers = [
                  # NetBird Proxy internal TLS port
                  { address = "127.0.0.1:8447"; }
                ];
              };
            };
          };
        };

        http = {
          serversTransports.kanidm-transport = {
            serverName = authDomain;
          };
          routers = {
            # Intercept Let's Encrypt ACME challenges and route them internally
            acme-challenge = {
              rule = "PathPrefix(`/.well-known/acme-challenge/`)";
              entryPoints = [ "websecure" ];
              service = "acme-client";
              tls = { }; # Use the default TLS cert config above
              priority = 99999;
            };

            auth-router = {
              rule = "Host(`${authDomain}`)";
              entryPoints = [ "websecure" ];
              # Route traffic directly to Traefik's internal ping service
              service = "kanidm-backend";
              tls = { };
            };

            # Netbird HTTP API
            vpn-api = {
              rule = "Host(`${vpnDomain}`) && PathPrefix(`/api`)";
              entryPoints = [ "websecure" ];
              service = "vpn-api-svc";
              tls = { };
            };
            # Netbird gRPC API (Management)
            vpn-grpc-mgmt = {
              rule = "Host(`${vpnDomain}`) && (PathPrefix(`/management.`) || PathPrefix(`/proxy.`))";
              entryPoints = [ "websecure" ];
              service = "vpn-grpc-mgmt-svc";
              tls = { };
            };

            # Netbird Signal (gRPC) - Handles peer-to-peer connection brokering
            vpn-grpc-signal = {
              rule = "Host(`${vpnDomain}`) && PathPrefix(`/signalexchange.SignalExchange/`)";
              entryPoints = [ "websecure" ];
              service = "vpn-signal-svc";
              tls = { };
            };

            # Netbird Dashboard Web UI
            vpn-dashboard = {
              rule = "Host(`${vpnDomain}`)";
              entryPoints = [ "websecure" ];
              service = "vpn-dashboard-svc";
              tls = { };
            };
            # Nixos Native Netbird Relay
            vpn-native-relay = {
              rule = "Host(`${relayDomain}`)";
              entryPoints = [ "websecure" ];
              service = "vpn-native-relay-svc";
              tls = { };
            };

            # Netbird Relay
            vpn-relay = {
              rule = "Host(`${vpnDomain}`) && PathPrefix(`/relay`)";
              entryPoints = [ "websecure" ];
              service = "vpn-relay-svc";
              tls = { };
            };
          };

          services = {
            # The NixOS internal ACME challenge server
            acme-client = {
              loadBalancer.servers = [ { url = "http://[::1]:3000"; } ];
            };

            # The Kanidm backend
            kanidm-backend = {
              loadBalancer = {
                servers = [ { url = "https://[::1]:8443"; } ];
                serversTransport = "kanidm-transport";
              };
            };

            # HTTP/1.1 API Service (Forces cmux to route to REST API)
            vpn-api-svc = {
              loadBalancer.servers = [ { url = "http://[::1]:8011"; } ];
            };
            # HTTP/2 gRPC Service (Forces cmux to route to gRPC handlers)
            vpn-grpc-mgmt-svc = {
              # Traefik uses h2c protocol to correctly proxy HTTP/2 and HTTP/1.1 traffic to the same port
              loadBalancer.servers = [ { url = "h2c://[::1]:8011"; } ];
            };

            # Signal Service (Peer brokering)
            vpn-signal-svc = {
              # 8012 is Netbird's default Signal port.
              loadBalancer.servers = [ { url = "h2c://[::1]:8012"; } ];
            };

            # Dashboard Nginx Static Server
            vpn-dashboard-svc = {
              loadBalancer.servers = [ { url = "http://[::1]:8080"; } ];
            };

            # Netbird Relay Service
            vpn-relay-svc = {
              loadBalancer.servers = [ { url = "http://127.0.0.1:33080"; } ];
            };

            # Nixos Native Netbird Relay Service
            vpn-native-relay-svc = {
              loadBalancer.servers = [ { url = "http://[::1]:33081"; } ];
            };
          };
        };
      };
    };

    # User configuration
    #   - Ensure they have permission to read the certs
    users.users.kanidm.extraGroups = [ "acme" ];
    users.users.traefik.extraGroups = [ "acme" ];
    users.groups.netbird-management = { };
    users.users.netbird-management = {
      isSystemUser = true;
      group = "netbird-management";
    };
  };
}
