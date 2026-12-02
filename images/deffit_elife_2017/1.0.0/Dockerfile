FROM mambaorg/micromamba:2.9.0-debian12-slim@sha256:edce84d758b6c3029cebdf2777d9cdfdd6e44f9eee0a31c6a09a7df14be17fd2

LABEL software="deffit_elife_2017" \
      software.version="1.0.0" \
      about.summary="Python 2.7 environment for the Deffit et al. eLife 2017 analysis notebooks" \
      about.url="https://github.com/byee4/deffit_elife_2017" \
      about.publication="https://doi.org/10.7554/eLife.28625" \
      about.tags="Genomics,RNA-editing,Jupyter"

# environment.lock.txt is `conda list --explicit --md5` of the TSCC env
# deffit_elife_2017_py27 that re-ran both notebooks (python 2.7.18,
# pandas 0.20.3, gffutils 0.9, tqdm 4.19.9, ipywidgets 7.6.3, pybedtools 0.8.1,
# samtools 1.6). Explicit URLs skip solving, so the image matches that env.
# matplotlib 2.2.3 defaults to the TkAgg backend, and the env's Tk links the
# system libX11 (not in the lockfile).
USER root
RUN apt-get update \
    && apt-get install -y --no-install-recommends libx11-6 \
    && rm -rf /var/lib/apt/lists/*
USER $MAMBA_USER

COPY --chown=$MAMBA_USER:$MAMBA_USER environment.lock.txt /tmp/environment.lock.txt
RUN micromamba install -y -n base -f /tmp/environment.lock.txt \
    && micromamba clean --all --yes \
    && rm /tmp/environment.lock.txt

ENV PATH=/opt/conda/bin:$PATH
RUN python -c "import pandas, gffutils, pybedtools, tqdm, ipywidgets, matplotlib_venn, seaborn; assert pandas.__version__ == '0.20.3'" \
    && samtools --version \
    && bedtools --version \
    && jupyter nbconvert --version \
    && jupyter kernelspec list | grep -q python2

WORKDIR /work
CMD ["/bin/bash"]
