# Music Assistant Helm Chart

![Downloads](https://img.shields.io/github/downloads/tonylea/helm-chart-music-assistant/total)

Deploys [Music Assistant](https://www.music-assistant.io), a music library manager that streams to networked speakers, from its official image [`ghcr.io/music-assistant/server`](https://github.com/music-assistant/server), the one its install docs use.

Music Assistant doesn't support Kubernetes: its docs ask for a standalone Docker container or the Home Assistant app.
This chart runs it the way those docs require, with layer 2 access to the players' network, either through a Multus macvlan attachment (the default) or the host network.

It runs one replica with the `Recreate` update strategy, because SQLite holds an exclusive lock on its databases and two pods can't share them.
Music Assistant keeps everything in `/data`: its SQLite databases, settings, cache, thumbnails and log.
That volume needs block storage (`ReadWriteOnce`), because SQLite's locks and write-ahead log don't work reliably on NFS or SMB.
Music folders are mounted read-only, and can be on any storage, network shares included.

The pod runs as UID and GID 1000 with every capability dropped.
It has no privileges for mounting SMB or NFS shares from inside the container: mount shares as Kubernetes volumes through `music` instead.

## Values

| Value | Default |
| --- | --- |
| `image.repository` | `ghcr.io/music-assistant/server` |
| `image.tag` | the chart's `appVersion` |
| `image.pullPolicy` | `IfNotPresent` |
| `network.mode` | `multus`; or `host` |
| `network.multus.name` | none; required in `multus` mode, the NetworkAttachmentDefinition to attach |
| `network.multus.namespace` | the release namespace |
| `network.multus.interface` | `net1` |
| `network.multus.extra` | `{}`; further keys for the network selection element, such as `ips` or `mac` |
| `logLevel` | `info` |
| `timezone` | `Europe/London` |
| `persistence.data.existingClaim` | none; the chart creates a claim |
| `persistence.data.storageClass` | none; the cluster's default |
| `persistence.data.size` | `1Gi` |
| `music` | `[]`; each entry has `name`, `mountPath` and `volume`, a Kubernetes volume source |
| `resources` | `{}` |
| `nodeSelector` | `{}` |
| `affinity` | `{}` |
| `httpRoute.enabled` | `false` |
| `httpRoute.parentRefs` | `[]`; required when `httpRoute.enabled` is set |
| `httpRoute.hostnames` | `[]` |

`logLevel` stays at `info` because upstream advises against debug logging for daily use, and `info` logs the stream server's published IP at start.
The data volume holds up to 500 MB of thumbnails by default, a cache database and two 10 MB logs, plus the library database, which grows with the library.

## Fixed settings

- **Published IP, in `multus` mode.**
  Before each start, an init container sets the stream server's published IP (Settings, Core, Stream server) to the IPv4 address of the Multus interface.
  Music Assistant otherwise publishes the address of the default route, the cluster network, which players can't reach.
  It reads the address from the interface, so it works with static, Whereabouts or DHCP addressing.
  A change made in the web UI is replaced at the next start.
- **Web server port, 8095.**
  The Service, the HTTPRoute and the probes use it.

## Requirements

- In `multus` mode, Multus and a NetworkAttachmentDefinition (macvlan, for example) on the players' layer 2 network, on every node the pod can run on.
- In `host` mode, nodes on the players' layer 2 network.
- A storage class with block storage, or an existing `ReadWriteOnce` claim.
- The Gateway API's `HTTPRoute` CRD when `httpRoute.enabled` is set.

On the first install there is no settings file yet, so the init container writes one holding only the published IP, and Music Assistant builds the rest on start.
Create the first admin user at `/setup` within 15 minutes of the first start: after that, Music Assistant closes the setup page until a restart.

## Usage

```sh
helm repo add music-assistant https://tonylea.github.io/helm-chart-music-assistant
helm install music-assistant music-assistant/music-assistant --values my-values.yaml
```

```yaml
network:
  multus:
    name: iot
    extra:
      ips: ["192.168.50.10/24"]

persistence:
  data:
    storageClass: longhorn

music:
  - name: library
    mountPath: /media/music
    volume:
      nfs:
        server: nas.example.com
        path: /music

httpRoute:
  enabled: true
  parentRefs:
    - name: internal
      namespace: traefik
  hostnames:
    - music-assistant.example.com
```

## Development

Pull requests run:

- `helm lint --strict`, and the rendered chart checked by kubeconform against Kubernetes 1.37.
- helm-unittest's tests in `tests/`.
- An install with chart-testing in a kind cluster, in `host` mode from `ci/kind-values.yaml`, as kind has no Multus.

Commits follow Conventional Commits.
Releases are versioned and tagged automatically from `main`, and published to the Helm repository on this repo's GitHub Pages.
