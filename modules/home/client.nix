# The client role: a home-manager module a consumer imports beside the mail-cloak plugin.
# It declares the switch and nothing else. Registering the plugin's marketplace
# (packages.<system>.marketplace) is the consumer's own glue, because the option that does it
# belongs to the consumer, and a lego sets no consumer-private option.
{ lib, ... }:
{
  options.services.egress.client.enable =
    lib.mkEnableOption "the mail-cloak egress client (the consumer registers packages.<system>.marketplace)";
}
