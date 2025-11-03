FROM golang:alpine3.22 AS builder

WORKDIR /src
COPY go.mod ./
RUN go mod download
COPY . .

RUN CGO_ENABLED=0 GOOS=linux go build -a -installsuffix cgo -o /app/builder main.go

FROM mcr.microsoft.com/azure-cli:latest

USER root

RUN tdnf install -y git

COPY --from=builder /app/builder /usr/local/bin/builder

ENTRYPOINT ["builder"]