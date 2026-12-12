# Infraestructura LEMP de 4 capas con MariaDB Galera (8 máquinas).
# Las variables salen de .env (o de .env.example si no existe).
envf = File.exist?(".env") ? ".env" : ".env.example"
env = File.readlines(envf).map(&:strip)
          .reject { |l| l.empty? || l.start_with?("#") }
          .map { |l| l.split("=", 2) }.to_h
n = env["NOMBRE"]

# El orden importa: Vagrant las crea en este orden.
# Clúster -> HAProxy -> NFS -> webs -> balanceador
maquinas = [
  { name: "serverdatos#{n}",  ip: env["IP_DB1"],   script: "db.sh",          args: ["1"], mem: 1024 },
  { name: "serverdatos2#{n}", ip: env["IP_DB2"],   script: "db.sh",          args: ["2"], mem: 1024 },
  { name: "serverdatos3#{n}", ip: env["IP_DB3"],   script: "db.sh",          args: ["3"], mem: 1024 },
  { name: "proxyBBDD#{n}",    ip: env["IP_PROXY"], script: "haproxy.sh",     args: [],    mem: 512 },
  { name: "serverNFS#{n}",    ip: env["IP_NFS"],   script: "nfs.sh",         args: [],    mem: 512 },
  { name: "serverweb1#{n}",   ip: env["IP_WEB1"],  script: "web.sh",         args: [],    mem: 512 },
  { name: "serverweb2#{n}",   ip: env["IP_WEB2"],  script: "web.sh",         args: [],    mem: 512 },
  { name: "balanceador#{n}",  ip: env["IP_BALANCEADOR"], script: "balanceador.sh", args: [], mem: 512, publica: true },
]

Vagrant.configure("2") do |config|
  config.vm.box = "debian/bookworm64"
  config.vm.synced_folder ".", "/vagrant", type: "rsync"

  maquinas.each do |m|
    config.vm.define m[:name] do |vm|
      vm.vm.hostname = m[:name]
      # Red interna: la anfitriona no llega a ella
      vm.vm.network "private_network", ip: m[:ip], virtualbox__intnet: "red_interna"
      # Solo el balanceador expone un puerto
      vm.vm.network "forwarded_port", guest: 80, host: 8080, host_ip: "127.0.0.1" if m[:publica]
      vm.vm.provider "virtualbox" do |v|
        v.memory = m[:mem]
        v.cpus = 1
      end
      vm.vm.provision "shell", path: "scripts/#{m[:script]}", args: m[:args]
    end
  end
end
