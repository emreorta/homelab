{
  config,
  ...
}:
{
  sops.secrets."storagebox-ssh-key" = {
    sopsFile = ../secrets/restic.yaml;
    key = "ssh-key-${config.networking.hostName}";
    mode = "0400";
  };

  sops.secrets."storagebox-ssh-config" = {
    sopsFile = ../secrets/restic.yaml;
    key = config.networking.hostName;
  };
}
