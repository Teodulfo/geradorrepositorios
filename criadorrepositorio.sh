#!/bin/bash -x

# Carrega informaçoes da distribuiçao instalada
source /etc/os-release

### Variáveis ###
sleversion=SLE15SP7
servicePack=sp7
bbxml="BBXML-sle15sp7-2.0.0-4.1.noarch.rpm"
bbrepomanagerconf="BBrepomanager-conf-sle15sp7-0.2.3-3.21.1.sle1500.noarch.rpm"



#criar-link(){
#        # Criar link dos repositórios para diretório cache
#        if [ $VERSION != "15-SP7" ] && [ ! -e /srv/www/cache/$sleversion/$arquivoRepositorio ];then
#                ln –sf "$cacherepo/$arquivoRepositorio"   "/srv/www/cache/$sleversion/$arquivoRepositorio" || exit 1
#        fi
#        return 0
#}

#Instalação do Create Repo
zypper in -y https://zypper.intranet.bb.com.br/sle/15sp5/SLE-Module-Basesystem-x86_64/x86_64/createrepo_c-0.16.0-3.3.1.x86_64.rpm \
https://zypper.intranet.bb.com.br/sle/15sp5/SLE-Module-Basesystem-x86_64/x86_64/libcreaterepo_c0-0.16.0-3.3.1.x86_64.rpm \
https://zypper.intranet.bb.com.br/sle/15sp5/SLE-Module-Basesystem-x86_64/x86_64/libmodulemd2-2.13.0-150400.1.8.x86_64.rpm


#  Por causa da diferença do particionamento do disto, os equipamentos com SP5 e SP6 pode não possuir estaço de disco 
#  suficiente, desta forma  o diretorio de trabalho será diferente para estas versoes.
if [ $VERSION == "15-SP7" ];then
        cacherepo="/srv/www/cache/$sleversion"
        [ ! -e $cacherepo ] && mkdir -p $cacherepo

else    
        cacherepo="/home/$sleversion"
        [ ! -e $cacherepo ] && mkdir -p $cacherepo
        [ ! -L /srv/www/cache/$sleversion ] && rm -r /srv/www/cache/$sleversion
        [ ! -e /srv/www/cache/$sleversion ] && ln -sf $cacherepo /srv/www/cache/.
fi

### Instalação do BBxml  ###
# Removendo a estrutura antiga  
[ ! -e /srv/www/repo-$sleversion/sistema ] || rm –rf  /srv/www/repo-$sleversion/sistema/* 

# Remove pacote antigo
bbxmlinstalado=$(echo $bbxml | sed 's|-[0-9].*||')
bbxmlinstalado=$(rpm -q ${bbxmlinstalado})
rpm -e --nodeps "$bbxmlinstalado"

# Baixar o arquivo BBXML  
cd /tmp
wget -c https://pkgserver.desenv.bb.com.br/repo/BB:/common/SLE_15_SP7/noarch/$bbxml  || exit 1

# Instalar o BBXML 
rpm -ivh $bbxml && rm $bbxml



# BBxml Desejado
pacote_instalado=$(echo $bbxml | sed 's/\.rpm//')
[ $(rpm -q $pacote_instalado 2>&1 > /dev/null ; echo $?) -eq 0 ] || exit 1


### Instalaçao do BBrepomanger-conf 
bbrepoinstalado=$(echo $bbrepomanagerconf |  sed 's|-[0-9].*||')
bbrepoinstalado=$(rpm -q ${bbrepoinstalado})
rpm -e --nodeps "$bbrepoinstalado"


# Baixar o bbrepomanager-conf 
cd /tmp
wget https://pkgserver.desenv.bb.com.br/repo/BB:/TMF:/15-SP7/SLE_15_SP7/noarch/"$bbrepomanagerconf"

#Instalar o BBrepomanager-conf 
rpm -ivh /tmp/"$bbrepomanagerconf" && rm /tmp/"$bbrepomanagerconf"

# Verificar se o pacote do BBrepomananger-conf está instalado
pacote_instalado=$(echo $bbrepomanagerconf | sed 's/\.rpm//')
[ $(rpm -q $pacote_instalado 2>&1 > /dev/null ; echo $?) -eq 0 ] || exit 1



### Baixando pacotes de repositório em /home a partir do BBrepomanager-conf

for linha in $(sed 's/\ /%/g ; /^$/d ' /etc/BBrepomanager/$sleversion.sha1sum) 
do
        arquivoRepositorio=$(echo $linha | cut -f2 -d%)
        sha=$(echo $linha | cut -f1 -d%)

        # Verifica se existe Arquivo arquivoRepositorio no local e descarta se estiver incorreto
        if [ -e $cacherepo/$arquivoRepositorio ];then
                # Testa sha1
                sha1arqbaixado=$(sha1sum $cacherepo/$arquivoRepositorio | awk '{print $1}') 
                if [ "$sha" != "$sha1arqbaixado"  ] ;then
                        rm $cacherepo/$arquivoRepositorio
                else    
                        #criar-link
                        continue
                fi
        fi 
        
        # Configura URL conforme suas origens
        arquivoRepositorio_externo=$(echo $arquivoRepositorio | cut -f1 -d-)
        if [ "$arquivoRepositorio_externo" == "packagehub" -o "$arquivoRepositorio_externo" == "backports" -o "$arquivoRepositorio_externo" == "install"  ];then
                #link_servidor="http://10.24.80.133:58375/repo-sle15sp7"
                link_servidor="https://install.dispositivos.bb.com.br/appliances/sle/15/sp7"
        else
                link_servidor="https://pkgserver.desenv.bb.com.br/bundle/$servicePack"
        fi            

        # Baixa dos Arquivos Repositórios
        cd $cacherepo

        wget -c $link_servidor/$arquivoRepositorio  || exit 1


        #criar-link
        
done

# Criar estrutura para atualização (update)

repos=('tmf' 'tds' 'tcc' 'taa')

for ((cont=0; cont<${#repos[@]}; cont++))
        do 
        [ -e /srv/www/repo-sle15${servicePack}/updates/${repos[$cont]}/noarch ] || mkdir -p /srv/www/repo-sle15${servicePack}/updates/${repos[$cont]}/noarch
        [ -e /srv/www/repo-sle15${servicePack}/updates/${repos[$cont]}/x86_64 ] || mkdir -p /srv/www/repo-sle15${servicePack}/updates/${repos[$cont]}/x86_64      
        chown -R wwwrun.www  /srv/www/repo-sle15${servicePack}/updates/${repos[$cont]}/noarch /srv/www/repo-sle15${servicePack}/updates/${repos[$cont]}/x86_64

        createrepo  /srv/www/repo-sle15${servicePack}/updates/${repos[$cont]} || exit 1
    done


### Executar o bbrepoman para criação e ativação dos repositórios
bbrepoman extrair $sleversion 
bbrepoman extrair $sleversion 

# verificar os repositórios
bbrepoman verificar $sleversion  

### Resultado experado: 
# Desejado: apresentar linha com o IP do mesmo terminal que está sendo instalado: slptool findsrvs service:repos.s15sp7 
servidor_slp_on=$(slptool findsrvs service:repos.s15sp7  | grep -c $(hostname -I))
if [ $servidor_slp_on -ne 1 ];then
   exit 1
fi