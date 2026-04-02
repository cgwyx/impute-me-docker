FROM rocker/shiny:4.0.1
MAINTAINER Lasse Folkersen, lassefolkersen@impute.me

ARG DEBIAN_FRONTEND=noninteractive

# ============================================================
# STAGE 1: System packages and R packages (root, cached)
# ============================================================

# Install shiny (missing from base image) + other R-packages
# Use frozen 2020 CRAN snapshot compatible with R 4.0.1
ENV CRAN_REPO=https://packagemanager.posit.co/cran/__linux__/focal/2020-06-18
RUN R -e "install.packages(c( \
'shiny', \
'DT', \
'igraph',  \
'jsonlite', \
'openxlsx', \
'R.utils', \
'visNetwork', \
'docstring' \
),dependencies=TRUE, repos = Sys.getenv('CRAN_REPO'))"

#Install basic non-problematic apt-get apps
RUN apt-get update && apt-get -y install \
wget \
git \
sed \
tar \
unzip \
vim \
curl \
vcftools \
gawk

#Install kandinsky package, plus the remotes-package that is needed to get it
RUN R -e "install.packages(c( \
'remotes' \
),dependencies=TRUE, repos = Sys.getenv('CRAN_REPO'))"
RUN R -e "remotes::install_github('gsimchoni/kandinsky')"

#Install gmailr - makes some trouble if installed together with the other R-packages
RUN R -e "install.packages(c( \
 'gmailr' \
 ),dependencies=TRUE)"

#configure the shiny_server.conf
RUN sed -i 's=run_as shiny=run_as ubuntu=' /etc/shiny-server/shiny-server.conf && \
sed -i 's=site_dir /srv/shiny-server=site_dir /imputeme/code/impute-me/=' /etc/shiny-server/shiny-server.conf && \
sed -i 's=log_dir /var/log/shiny-server=log_dir /home/ubuntu/=' /etc/shiny-server/shiny-server.conf && \
sed -i 's=directory_index on=directory_index off=' /etc/shiny-server/shiny-server.conf

#Install cron stuff using the supercronic app (needs root to install, then can run as user)
ENV SUPERCRONIC_URL=https://github.com/aptible/supercronic/releases/download/v0.1.11/supercronic-linux-amd64 \
SUPERCRONIC=supercronic-linux-amd64 \
SUPERCRONIC_SHA1SUM=a2e2d47078a8dafc5949491e5ea7267cc721d67c
RUN curl -fsSLO "$SUPERCRONIC_URL" \
&& echo "${SUPERCRONIC_SHA1SUM}  ${SUPERCRONIC}" | sha1sum -c - \
&& chmod +x "$SUPERCRONIC" \
&& mv "$SUPERCRONIC" "/usr/local/bin/${SUPERCRONIC}" \
&& ln -s "/usr/local/bin/${SUPERCRONIC}" /usr/local/bin/supercronic

# ============================================================
# STAGE 2: Create user + minimal dirs for downloads (cached)
# Changes below here do NOT invalidate download cache
# ============================================================

RUN useradd ubuntu && \
mkdir /home/ubuntu && \
mkdir /imputeme && \
mkdir /imputeme/prs_dir && \
mkdir /imputeme/programs && \
chown ubuntu /home/ubuntu && \
chown ubuntu -R /imputeme && \
chown ubuntu /var/lib/shiny-server
USER ubuntu
WORKDIR /home/ubuntu

# ============================================================
# STAGE 3: Heavy downloads (ubuntu user, rarely changes)
# These layers are expensive - keep them stable
# ============================================================

#get impute2
WORKDIR /imputeme/programs
RUN wget https://mathgen.stats.ox.ac.uk/impute/impute_v2.3.2_x86_64_static.tgz && \
gunzip impute_v2.3.2_x86_64_static.tgz && \
tar -xvf impute_v2.3.2_x86_64_static.tar && \
rm impute_v2.3.2_x86_64_static.tar

#get impute2 dynamic (necessary to run in dockers on windows-machines)
WORKDIR /imputeme/programs
RUN wget https://mathgen.stats.ox.ac.uk/impute/impute_v2.3.2_x86_64_dynamic.tgz && \
gunzip impute_v2.3.2_x86_64_dynamic.tgz && \
tar -xvf impute_v2.3.2_x86_64_dynamic.tar && \
rm impute_v2.3.2_x86_64_dynamic.tar

#get the reference from 1kgenomes
WORKDIR /imputeme/programs
RUN wget https://mathgen.stats.ox.ac.uk/impute/ALL_1000G_phase1integrated_v3_impute.tgz && \
gunzip ALL_1000G_phase1integrated_v3_impute.tgz && \
tar xf ALL_1000G_phase1integrated_v3_impute.tar && \
rm ALL_1000G_phase1integrated_v3_impute.tar  && \
wget https://mathgen.stats.ox.ac.uk/impute/ALL_1000G_phase1integrated_v3_annotated_legends.tgz && \
gunzip ALL_1000G_phase1integrated_v3_annotated_legends.tgz && \
tar xf ALL_1000G_phase1integrated_v3_annotated_legends.tar && \
rm ALL_1000G_phase1integrated_v3_annotated_legends.tar  && \
mv ALL_1000G_phase1integrated_v3_annotated_legends/* ALL_1000G_phase1integrated_v3_impute/  && \
rmdir ALL_1000G_phase1integrated_v3_annotated_legends

#link to the X-chr
WORKDIR /imputeme/programs/ALL_1000G_phase1integrated_v3_impute
RUN ln -s genetic_map_chrX_nonPAR_combined_b37.txt genetic_map_chrX_combined_b37.txt && \
ln -s ALL_1000G_phase1integrated_v3_chrX_nonPAR_impute.hap.gz ALL_1000G_phase1integrated_v3_chrX_impute.hap.gz && \
ln -s ALL_1000G_phase1integrated_v3_chrX_nonPAR_impute.legend.gz ALL_1000G_phase1integrated_v3_chrX_impute.legend.gz

#get shapeit2 v2.r904
WORKDIR /imputeme/programs
RUN wget https://mathgen.stats.ox.ac.uk/genetics_software/shapeit/shapeit.v2.r904.glibcv2.17.linux.tar.gz && \
tar -zxvf shapeit.v2.r904.glibcv2.17.linux.tar.gz && \
rm shapeit.v2.r904.glibcv2.17.linux.tar.gz

#Get gtools (original URL dead, using Wayback Machine archive)
WORKDIR /imputeme/programs
RUN wget "https://web.archive.org/web/2024/http://www.well.ox.ac.uk/~cfreeman/software/gwas/gtool_v0.7.5_x86_64.tgz" -O gtool_v0.7.5_x86_64.tgz && \
tar zxvf gtool_v0.7.5_x86_64.tgz && \
rm gtool_v0.7.5_x86_64.tgz

#Get plink (1.9)
WORKDIR /imputeme/programs
RUN wget http://s3.amazonaws.com/plink1-assets/plink_linux_x86_64_20200103.zip && \
unzip plink_linux_x86_64_20200103.zip

#Get plink (2.0)
WORKDIR /imputeme/programs
RUN mkdir plink2 && \
cd plink2 && \
wget http://s3.amazonaws.com/plink2-assets/alpha6/plink2_linux_avx2_20241222.zip && \
unzip plink2_linux_avx2_20241222.zip && \
rm plink2_linux_avx2_20241222.zip

# ============================================================
# STAGE 4: App code + local config (changes here are cheap)
# ============================================================

#copy the local code (original GitHub repo has been migrated/emptied)
COPY --chown=ubuntu:ubuntu . /imputeme/code/impute-me/

#Create directories expected by the app
RUN mkdir -p /home/ubuntu/misc_files && \
mkdir -p /home/ubuntu/imputations && \
mkdir -p /home/ubuntu/data && \
mkdir -p /home/ubuntu/srv && \
ln -s /imputeme/code/impute-me /home/ubuntu/srv/impute-me

# Create local configuration file (required by functions.R)
RUN echo 'maxImputations <- 3' > /home/ubuntu/misc_files/configuration.R && \
echo 'maxImputationsInQueue <- 3' >> /home/ubuntu/misc_files/configuration.R && \
echo 'serverRole <- "Hub"' >> /home/ubuntu/misc_files/configuration.R && \
echo 'hubAddress <- "localhost"' >> /home/ubuntu/misc_files/configuration.R && \
echo 'email_password <- ""' >> /home/ubuntu/misc_files/configuration.R && \
echo 'email_address <- ""' >> /home/ubuntu/misc_files/configuration.R && \
echo 'routinely_delete_this <- "never"' >> /home/ubuntu/misc_files/configuration.R && \
echo 'placeholder@example.com' > /home/ubuntu/misc_files/accepted_emails.txt && \
touch /home/ubuntu/misc_files/submission_log.txt

#Set ll to give long lists
RUN echo "alias ll='ls -lh'" > /home/ubuntu/.bashrc

#Customize the R opening slightly
RUN echo ".First <- function(){" > /home/ubuntu/.Rprofile && \
echo "cat('\n   Welcome to impute.me!\n\n')" >> /home/ubuntu/.Rprofile && \
echo "source('/imputeme/code/impute-me/functions.R')" >> /home/ubuntu/.Rprofile && \
echo "}" >> /home/ubuntu/.Rprofile

#Write a crontab to open using supercronic, once the docker is running
RUN echo "*/5 * * * * Rscript /imputeme/code/impute-me/imputeme/imputation_cron_job.R > /home/ubuntu/\`date +\%Y\%m\%d\%H\%M\%S\`-impute-cron.log 2>&1" > /imputeme/programs/supercronic.txt && \
echo "*/7 * * * * Rscript /imputeme/code/impute-me/imputeme/vcf_handling_cron_job.R > /home/ubuntu/\`date +\%Y\%m\%d\%H\%M\%S\`-vcf-cron.log 2>&1" >> /imputeme/programs/supercronic.txt && \
echo "00 20 * * * Rscript /imputeme/code/impute-me/imputeme/deletion_cron_job.R > /home/ubuntu/\`date +\%Y\%m\%d\%H\%M\%S\`-delete-cron.log 2>&1" >> /imputeme/programs/supercronic.txt

#Expose the 3838 port
EXPOSE 3838

#set work dir to home folder
WORKDIR /home/ubuntu

#final command
CMD shiny-server
