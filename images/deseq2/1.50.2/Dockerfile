FROM jupyter/datascience-notebook:latest

USER root

# Install system libraries required by R packages
RUN apt-get update && apt-get install -y --no-install-recommends \
    libxml2-dev \
    libcurl4-openssl-dev \
    libssl-dev \
    libfontconfig1-dev \
    libfreetype6-dev \
    libpng-dev \
    libtiff5-dev \
    libjpeg-dev \
    libharfbuzz-dev \
    libfribidi-dev \
    libgit2-dev \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

USER ${NB_UID}

# Install BiocManager, then Bioconductor packages
RUN R -e "\
  install.packages('BiocManager', repos='https://cloud.r-project.org'); \
  BiocManager::install(c('DESeq2', 'apeglm', 'ashr', 'EnhancedVolcano'), \
                        ask = FALSE, update = TRUE); \
"
