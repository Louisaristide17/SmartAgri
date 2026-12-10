# Interface web SmartAgri : fichiers statiques servis par nginx
FROM nginx:1.27-alpine

COPY docker/nginx.conf /etc/nginx/conf.d/default.conf
COPY . /usr/share/nginx/html
RUN rm -rf /usr/share/nginx/html/docker /usr/share/nginx/html/Dockerfile

EXPOSE 80
