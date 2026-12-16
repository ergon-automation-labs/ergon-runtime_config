import Config

# NATS transport. Guarded so an inherited NATS_PORT (e.g. 4222 production from the
# operator shell) cannot leak into the test environment; tests stay on the dev/test port.
if config_env() != :test do
  nats_host = System.get_env("NATS_HOST") || "localhost"
  nats_port = String.to_integer(System.get_env("NATS_PORT") || "4223")

  config :bot_army_library_runtime, :nats,
    servers: [{nats_host, nats_port}],
    ping_interval: 30_000,
    max_reconnect_attempts: 10,
    reconnect_delay_ms: 1000
end
