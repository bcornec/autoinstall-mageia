exec >/root/postautoinstall.log 2>&1
# Stop at first error: a missing file would only show up at first boot otherwise
# WARNING: this content is included in a perl single-quoted string, never use single quotes here
set -e
set -x
# Setup sudo for {{ MGAADMININS }}
echo "Defaults:{{ MGAADMININS }} !fqdn" > /etc/sudoers.d/{{ MGAADMININS }}
echo "Defaults:{{ MGAADMININS }} !requiretty" >> /etc/sudoers.d/{{ MGAADMININS }}
echo "{{ MGAADMININS }} ALL=(ALL) NOPASSWD: ALL" >> /etc/sudoers.d/{{ MGAADMININS }}
chmod 440 /etc/sudoers.d/{{ MGAADMININS }}
# Setup passwd for root
set +x
mkdir -p /root/drakx
chmod 700 /root/drakx
MGAPWD=`head -80 /dev/urandom | tr -dc "a-zA-Z0-9" | fold -w 8 | head -n 1`
echo "root:$MGAPWD" | chpasswd
echo "root is $MGAPWD" > /root/drakx/root
# Setup passwd for {{ MGAADMININS }}
MGAPWD=`head -80 /dev/urandom | tr -dc "a-zA-Z0-9" | fold -w 8 | head -n 1`
# MGAPWD="linux1"
echo "{{ MGAADMININS }}:$MGAPWD" | chpasswd
echo "{{ MGAADMININS }} is $MGAPWD" > /root/drakx/{{ MGAADMININS }}
chmod 600 /root/drakx/*
set -x

# Download a file from the deployment server, check it is not empty, set its mode
MGAKSURL="http://{{ MGADPLOYIP }}/ks"
fetch() {
	if wget -q --tries=3 --timeout=20 "$MGAKSURL/$1" -O "$2" && [ -s "$2" ]; then
		chmod "$3" "$2"
	else
		echo "ERROR: unable to fetch $MGAKSURL/$1"
		rm -f "$2"
		exit 1
	fi
}

mkdir -p {{ MGALOCAL }}/autoinstall {{ MGALOCAL }}/bin
# Get the systemd conf file for reboot
fetch autoinstall-mageia.service /etc/systemd/system/autoinstall-mageia.service 644
# autoinstall-mageia and helper scripts
fetch autoinstall-mageia {{ MGALOCAL }}/autoinstall/autoinstall-mageia 755
fetch install-functions.sh {{ MGALOCAL }}/autoinstall/install-functions.sh 755
fetch install.repo {{ MGALOCAL }}/autoinstall/install.repo 755
fetch {{ item.1.name }}_autoinstall-mageia.sh {{ MGALOCAL }}/autoinstall/mageia.sh 755
fetch mga-check-network {{ MGALOCAL }}/bin/mga-check-network 755
# Generate mageia.yml
{{ MGALOCAL }}/autoinstall/mageia.sh
[ -s {{ MGALOCAL }}/autoinstall/mageia.yml ] || { echo "ERROR: mageia.yml not generated (MAC address not found ?)"; exit -1; }
chown -R {{ MGAADMININS }}:{{ MGAADMININS }} {{ MGALOCAL }}/autoinstall
chmod 755 {{ MGALOCAL }}/autoinstall
# At first boot finish install - disabled at end of install script
systemctl enable autoinstall-mageia
