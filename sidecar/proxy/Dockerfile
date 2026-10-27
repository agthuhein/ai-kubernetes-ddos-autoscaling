# Build a tiny static binary and put it in a scratch image.
FROM golang:1.24 AS build
WORKDIR /src
COPY go.mod .
COPY main.go .
RUN CGO_ENABLED=0 go build -ldflags="-s -w" -o /ddos-proxy .

FROM scratch
COPY --from=build /ddos-proxy /ddos-proxy
EXPOSE 8080 9000
ENTRYPOINT ["/ddos-proxy"]
