FROM gcr.io/cloud-sql-connectors/cloud-sql-proxy:2.14.3 AS proxy

FROM alpine:3.20
RUN apk add --no-cache ca-certificates
COPY --from=proxy /cloud-sql-proxy /cloud-sql-proxy
COPY cloud-sql-proxy-entrypoint.sh /proxy-entrypoint.sh
RUN chmod +x /proxy-entrypoint.sh
ENTRYPOINT ["/proxy-entrypoint.sh"]
