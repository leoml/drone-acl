FROM python:3.11-alpine

RUN apk add --no-cache \
    bash \
    && pip install --no-cache-dir ansible-core==2.16.0

WORKDIR /drone

COPY ansible/ /drone/ansible/

ENTRYPOINT ["ansible-playbook", "/drone/ansible/playbook.yml", "-i", "/drone/ansible/inventory/hosts"]
