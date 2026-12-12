Vagrant.configure("2") do |config|
  # Box oficial de Debian 12 (Bookworm)
  config.vm.box = "debian/bookworm64"
  config.vm.hostname = "lempJavier"

  # Mapeo de puertos: anfitrión -> invitado
  config.vm.network "forwarded_port", guest: 80, host: 8080
  config.vm.network "forwarded_port", guest: 443, host: 8443

  # Recursos en VirtualBox
  config.vm.provider "virtualbox" do |vb|
    vb.name = "lempJavier"
    vb.memory = "2048"
    vb.cpus = 2
  end

  # Aprovisionamiento secuencial
  config.vm.provision "shell", path: "provision/lemp.sh"
  config.vm.provision "shell", path: "provision/wordpress.sh"
  config.vm.provision "shell", path: "provision/https.sh"
  # Se activará tras pasar la primera auditoría con WPScan:
  config.vm.provision "shell", path: "provision/hardening.sh"
end
