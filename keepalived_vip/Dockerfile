FROM ghcr.io/home-assistant/base:3.24@sha256:79952bf1e1155b2b2480898792a3168a133bc4c094ed5c0bf343fc2a0d06f858

RUN apk add --no-cache keepalived=2.3.4-r2

COPY run.sh check.sh /
RUN chmod 0755 /run.sh /check.sh

CMD ["/run.sh"]
