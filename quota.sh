#!/bin/bash

take_users_groups() 
{
    #on prends les utilisateurs dont l'uid commence a 1000  
    utilisateurs=$(awk -F: '$3 >= 1000 && $3 < 6000 {print $1}' /etc/passwd) 
    groups=$(awk -F: '$3 >= 1000 {print $1}' /etc/group)
}

enable_quota() 
{
    partition1="/dev/sda1"
    partition2="/dev/sda2"

    # HOME
    if ! grep -q "$partition1" /etc/fstab | grep -q "usrquota"; then
        echo "$partition1 /home ext4 defaults,usrquota,grpquota 0 1" | sudo tee -a /etc/fstab
    fi

    sudo systemctl daemon-reload
    sudo mount -o remount /home
    sudo quotacheck -cug /home
    sudo quotaon /home

    # DATA
    if ! grep -q "$partition2" /etc/fstab | grep -q "usrquota"; then
        echo "$partition2 /data ext4 defaults,usrquota,grpquota 0 1" | sudo tee -a /etc/fstab
    fi

    sudo systemctl daemon-reload
    sudo mount -o remount /data
    sudo quotacheck -cug /data
    sudo quotaon /data
}

add_quota_block_disk() 
{
    for u in $utilisateurs; do
    	#soft limit vaut 500mo et hard limit 700mo pour chaque utilisateur
        sudo setquota -u "$u" 500M 700M 0 0 /home
    done

    for g in $groups; do
        #pour chaque groupe on fixe a 30giga le soft limit et 50giga le hard limit
        sudo setquota -g "$g" 30G 50G 0 0 /home
    done
}

add_quota_inodes() 
{
    for u in $utilisateurs; do
    #on fixe a 400 fichiers pour le soft limite et 500 fichiers pour le hard limit pour chaque utilisateur
        sudo setquota -u "$u" 500M 700M 400 500 /data
    done

    for g in $groups; do
    #on fixe a 400 fichiers pour le soft limite et 500 fichiers pour le hard limit pour chaque groupe
        sudo setquota -g "$g" 200G 400G 400 500 /data
    done
}

send_mail() 
{
    # Vérifier les dépassements espace sur /home
    depasse_espace=$(repquota /home | awk 'NR>5 && $2 > $3 {print $1}')
    
    for user in $depasse_espace; do
    	#envoie un mail local dans /var/mail/user
        echo "Alerte : $user a dépassé le quota espace sur /home" | mail -s "Alerte Quota /home" "$user" 
    done

    # Vérifier les dépassements inodes sur /data  
    depasse_inodes=$(repquota /data | awk 'NR>5 && $6 > $7 {print $1}')
    
    for user in $depasse_inodes; do
        echo "Alerte : $user a dépassé le quota inodes sur /data" | mail -s "Alerte Quota /data" "$user"
    done

    # Warnquota pour ceux qui ont des emails Internet
    warnquota /home 
    warnquota /data 
}

rapport_quota() 
{
    echo "RAPPORT QUOTAS - $(date '+%d/%m/%Y %H:%M')"
    echo "=========================================="
    
    # Rapport espace disque /home
    echo " ESPACE DISQUE (/home):"
    repquota /home | awk ' NR>5 && NF>=7 {printf "%-12s : %6s / %6s blocs\n", $1, $2, $3}'
   
    # Rapport inodes /data
    echo "NOMBRE DE FICHIERS (/data):"
    repquota /data | awk ' NR>5 && NF>=7 {printf "%-12s : %6s / %6s fichiers\n", $1, $6, $7 }'    
    
    #alertes espaces
    depasse_espace=$(repquota /home | awk 'NR>5 && $2 > $3 {print $1}')
    if [ -n "$depasse_espace" ]; then
        echo "Espace /home : $depasse_espace"
    else
        echo "Espace /home : Aucun dépassement"
    fi
    
    # Alertes inodes
    depasse_inodes=$(repquota /data | awk 'NR>5 && $6 > $7 {print $1}')
    if [ -n "$depasse_inodes" ]; then
        echo "Inodes /data : $depasse_inodes"
    else
        echo "Inodes /data : Aucun dépassement"
    fi
}

setup_cron() 
{
    # Obtenir le chemin absolu du script
    script_path=$(realpath "$0")
    
    # Ajouter la tâche cron pour exécution tous les dimanches à 22h
    (crontab -l 2>/dev/null; echo "0 22 * * 0 $script_path") | crontab -
    echo "Tâche cron ajoutée : exécution tous les dimanches à 22h"
}

# Vérifier si on veut configurer le cron
if [ "$1" = "--setup-cron" ]; then
    setup_cron
    exit 0
fi
take_users_groups
enable_quota
add_quota_block_disk
add_quota_inodes
send_mail
rapport_quota
setup_cron
