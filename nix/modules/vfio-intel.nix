{
  config,
  lib,
  ...
}:
let
  cfg = config.homelab.vfio;
in
{
  options.homelab.vfio.pciId = lib.mkOption {
    type = lib.types.str;
        description = "Intel iGPU vendor:device id for vfio-pci binding.";
    example = "8086:4680";
  };

  config = {
    boot.kernelParams = [
      "intel_iommu=on"
      "iommu=pt"
    ];
    boot.kernelModules = [
      "vfio_pci"
      "vfio"
      "vfio_iommu_type1"
    ];
    boot.extraModprobeConfig = "options vfio-pci ids=${cfg.pciId}";
  };
}
