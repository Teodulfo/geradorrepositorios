#!/bin/bash -x

for linha in `cat /etc/BBrepomanager/SLE15SP7.sha1sum`
do
        pacote=$(echo $linha | awk '{print $2}')
        basePacote=$(echo $pacote | grep 's/-[0-9]*//')

        for arquivos_antigos in `ls $basePacote-*.tar.gz | sed "/${pacote}/d"` 
        do      
                echo "rm $arquivos_antigos"
        done
done