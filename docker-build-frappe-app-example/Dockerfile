# FROM frappe/erpnext:v16.29.0

# USER root

# RUN apt-get update && \
#     apt-get install -y git && \
#     rm -rf /var/lib/apt/lists/*

# COPY --chown=frappe:frappe docker-build/docker-entrypoint.sh /home/frappe/frappe-bench/docker-entrypoint.sh
# RUN chmod +x /home/frappe/frappe-bench/docker-entrypoint.sh

# # local, private apps copied from the wafidesk bench (build context is the wafidesk repo root)
# # staged outside apps/ so `bench get-app` can clone/link them into apps/<name> itself
# COPY --chown=frappe:frappe apps/hrms /home/frappe/staged-apps/hrms
# COPY --chown=frappe:frappe apps/wafierp_theme /home/frappe/staged-apps/wafierp_theme
# COPY --chown=frappe:frappe apps/bizpata /home/frappe/staged-apps/bizpata

# USER frappe

# WORKDIR /home/frappe/frappe-bench


# RUN rm -rf /home/frappe/staged-apps

# # hrms's frontend (PWA) build statically imports socketio_port from
# # common_site_config.json; without it present the vite build fails.
# RUN echo '{"socketio_port": 9000, "serve_default_site": true}' > sites/common_site_config.json
# RUN bench build

# ARG SITE_NAME=bizpata.local
# ENV SITE_NAME=${SITE_NAME}

# EXPOSE 8000
# CMD ["./docker-entrypoint.sh"]


# v2
FROM frappe/erpnext:version-16

USER root

RUN apt-get update && \
    apt-get install -y git pkg-config && \
    rm -rf /var/lib/apt/lists/*

COPY --chown=frappe:frappe docker-build/docker-entrypoint.sh /home/frappe/frappe-bench/docker-entrypoint.sh
RUN chmod +x /home/frappe/frappe-bench/docker-entrypoint.sh

# local, private apps copied from the wafidesk bench (build context is the wafidesk repo root)
# staged outside apps/ so `bench get-app` can clone/link them into apps/<name> itself
COPY --chown=frappe:frappe apps/hrms /home/frappe/staged-apps/hrms
COPY --chown=frappe:frappe apps/wafierp_theme /home/frappe/staged-apps/wafierp_theme
COPY --chown=frappe:frappe apps/bizpata /home/frappe/staged-apps/bizpata

# Copy apps.json manifest — documents all required apps & versions
COPY --chown=frappe:frappe docker-build/apps.json /home/frappe/frappe-bench/apps.json

USER frappe

WORKDIR /home/frappe/frappe-bench


# Install ALL apps from apps.json
RUN python3 <<'EOF'
import json, subprocess, os
apps = json.load(open('apps.json'))
for a in apps:
    name = a.get('name', '')
    lp = a.get('local_path')
    
    if lp:
        # Local app
        staged = f'/home/frappe/staged-apps/{name}'
        if os.path.isdir(staged):
            subprocess.run(['bench', 'get-app', staged, '--overwrite', '--skip-assets'], check=True)
            print(f'✓ {name} installed (local)')
    elif a.get('url'):
        # Remote app (frappe, erpnext)
        url = a['url']
        branch = a.get('branch', 'version-16')
        cmd = ['bench', 'get-app', '--overwrite', '--skip-assets', url, '--branch', branch]
        subprocess.run(cmd, check=True)
        print(f'✓ {name or url} installed from {url} ({branch})')
EOF


RUN rm -rf /home/frappe/staged-apps

# hrms's frontend (PWA) build statically imports socketio_port from
# common_site_config.json; without it present the vite build fails.
RUN echo '{"socketio_port": 9000, "serve_default_site": true}' > sites/common_site_config.json
RUN bench build

ARG SITE_NAME=bizpata.local
ENV SITE_NAME=${SITE_NAME}

EXPOSE 8000
CMD ["./docker-entrypoint.sh"]