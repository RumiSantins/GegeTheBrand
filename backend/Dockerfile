FROM litestream/litestream:0.3.13 AS litestream

FROM python:3.11-slim

WORKDIR /app

COPY --from=litestream /usr/local/bin/litestream /usr/local/bin/litestream

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Create static and data folders
RUN mkdir -p /app/static/uploads /app/data

COPY . .
RUN sed -i 's/\r$//' /app/start.sh && chmod +x /app/start.sh

ENV PORT=8080
EXPOSE 8080

CMD ["/app/start.sh"]
