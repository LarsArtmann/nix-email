# The contract between the two halves of delivery facts on one host: the
# server's webhook tracer (modules/mail-server.nix renders it into the
# Stalwart plan) and the receiver (modules/mail-facts.nix runs the unit
# that verifies and stores the batches). ONE source for the pieces both
# sides must agree on, so they cannot drift apart. Change a name here and
# both modules move; the service implements the environment names in
# mail-facts (`internal/app`, its Config env tags), and the VM test's
# stub receiver mirrors them (tests/mail-facts-e2e.nix).
{
  # The loopback address the server posts to and the receiver listens on.
  # Not an option: a batch is signed, but it still names every recipient,
  # and it has no reason to leave the host.
  host = "127.0.0.1";

  # The URL path of the tracer's `url` and of the receiver's only
  # inbound route.
  hookPath = "/hooks/stalwart";

  # The environment the receiver reads its settings from. The first five
  # names are always set. The other four are set only when the module is
  # configured for them: apiKeyFile when `services.mail-facts.apiKeyFile`
  # points at a token file, the three stalwart names when
  # `services.mail-facts.stalwart.enable` is true (an empty URL keeps the
  # service's self-checks off).
  environment = {
    addr = "MAIL_FACTS_ADDR";
    hookPath = "MAIL_FACTS_HOOK_PATH";
    signingKeyFile = "MAIL_FACTS_SIGNING_KEY_FILE";
    stateDir = "MAIL_FACTS_STATE_DIR";
    logLevel = "MAIL_FACTS_LOG_LEVEL";
    apiKeyFile = "MAIL_FACTS_API_KEY_FILE";
    stalwartUrl = "MAIL_FACTS_STALWART_URL";
    stalwartUser = "MAIL_FACTS_STALWART_USER";
    stalwartPasswordFile = "MAIL_FACTS_STALWART_PASSWORD_FILE";
  };
}
