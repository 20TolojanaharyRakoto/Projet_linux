#!/bin/bash

echo "Création du dossier web..."
sudo mkdir -p /var/www/deb-packages

echo "Copie des .deb dans le serveur web..."
sudo cp /var/cache/apt/archives/*.deb /var/www/deb-packages/ 2>/dev/null || echo "Aucun .deb à copier"

echo "Création du VirtualHost..."
sudo touch /etc/apache2/sites-available/deb-packages.conf
sudo chmod 644 /etc/apache2/sites-available/deb-packages.conf

sudo echo "<VirtualHost *:80>" > /etc/apache2/sites-available/deb-packages.conf
sudo echo "    ServerName deb-packages.local" >> /etc/apache2/sites-available/deb-packages.conf
sudo echo "    DocumentRoot /var/www/deb-packages" >> /etc/apache2/sites-available/deb-packages.conf
sudo echo "</VirtualHost>" >> /etc/apache2/sites-available/deb-packages.conf

echo "Activation du site..."
sudo a2ensite deb-packages.conf
sudo a2dissite 000-default.conf

echo "Création de la page web..."
sudo cat > /var/www/deb-packages/index.html << 'EOF'
<!DOCTYPE html>
<html>
<head>
    <title>Paquets .deb</title>
</head>
<body>
    <h1>Paquets .deb disponibles</h1>
    <p>Cliquez pour télécharger:</p>
    <ul>
EOF

for deb_file in /var/www/deb-packages/*.deb; do
    if [ -f "$deb_file" ]; then
        filename=$(basename "$deb_file")
        sudo echo "<li><a href='$filename'>$filename</a></li>" >> /var/www/deb-packages/index.html
    fi
done

sudo cat >> /var/www/deb-packages/index.html << 'EOF'
    </ul>
</body>
</html>
EOF

echo "Permissions..."
sudo chown -R www-data:www-data /var/www/deb-packages
sudo chmod -R 755 /var/www/deb-packages

echo "Redémarrage d'Apache..."
sudo systemctl restart apache2

echo "Ajout dans /etc/hosts..."
sudo echo "127.0.0.1 deb-packages.local" >> /etc/hosts

echo "Terminé! Accédez à: http://deb-packages.local"
