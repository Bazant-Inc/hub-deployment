FROM golang:alpine3.22 AS build

WORKDIR /app

COPY go.mod go.sum ./

RUN go mod download

COPY . .

RUN CGO_ENABLED=0 GOOS=linux go build -ldflags "-s -w" -o /mongo-job .

FROM alpine:latest

RUN apk --no-cache add ca-certificates

COPY --from=build /mongo-job /mongo-job

CMD [ "/mongo-job" ]
