#!/bin/sh

currentdate=$(date '+%Y%m%d%H%M')
log=/var/log/swarm/update_$currentdate.log

downloadcompose() {
    cd $1-compose
    images=$(cat compose.yaml | grep image: | cut -d ":" -f2,3)
    for image in $images; do
        echo "Downloading $image into beelink" | tee -a $log
        docker image pull $image
    done
    docker compose up -d | tee -a $log
    cd ../
}

images=$(docker service ls --format "{{.Name}},{{.Image}}")

for image in $images; do
    service=$(echo $image | cut -d "," -f1)
    repo=$(echo $image | cut -d "," -f2)

    machine=$(docker service ps $service --format {{.Node}} | head -n1)
    if [ "$machine" = beelink ]; then
        echo "Downloading $repo into beelink" | tee -a $log
        docker image pull $repo
    else
        echo "Downloading $repo via ssh into $machine" | tee -a $log
        ssh javi@$machine.local "docker image pull $repo"
    fi
    echo "Updating service $service" | tee -a $log
    docker service update --force $service
done

downloadcompose jellyfin
downloadcompose ollama

echo "Prune beelink" | tee -a $log
docker container prune -f && docker image prune -f | tee -a $log
echo "Prune rpi5" | tee -a $log
ssh javi@rpi5.local 'docker container prune -f && docker image prune -f' | tee -a $log
echo "Prune raspberrypi" | tee -a $log
ssh javi@raspberrypi.local 'docker container prune -f && docker image prune -f' | tee -a $log

