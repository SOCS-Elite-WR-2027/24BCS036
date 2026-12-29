FROM python:3.12-slim

WORKDIR /app

COPY db.py provision_admin.py server.py ./

ENV HOST=0.0.0.0
ENV PORT=8081
ENV BB_DB_PATH=/var/data/breakdown_buddy.db

EXPOSE 8081

CMD ["python", "server.py"]
