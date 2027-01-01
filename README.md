# ZomboidServer-arm

Run a Project Zomboid Build 42 dedicated server in Docker on an ARM64 machine.
Workshop mod management is in development.

## Docker quick start

Use an ARM64 host with Docker and the Compose plugin. Allow at least 12 GB of free disk and
enough RAM for the configured Java heap plus the JVM and Box64 overhead.

```bash
git clone https://github.com/1MrArk/ZomboidServer-arm.git
cd ZomboidServer-arm
```

Until the Docker changes reach `main`, run `git switch docker` before continuing.

```bash
cp .env.example .env
mkdir -p Zomboid zomboid-server backups
```

Set `ADMIN_PASSWORD` in `.env` before starting. Avoid spaces, quotes, and backslashes in that
password.

```bash
docker compose build
```

On Linux, give the container's `server` user write access to the three mounted directories.
Run `docker compose run --rm --no-deps --entrypoint id zomboid` to check its UID and GID.
If both are `1000` and your new directories have a different owner, run
`sudo chown 1000:1000 Zomboid zomboid-server backups`.

```bash
docker compose up -d
docker compose logs -f zomboid
```

On first startup, allow time for the game download. Use `docker compose down` to stop the server.
Compose leaves the mounted files on the host.

## Configuration

| `.env` setting | Default and behavior |
|---|---|
| `ADMIN_PASSWORD` | Required for startup. |
| `SERVER_NAME` | `My Project Zomboid Server`. Keep this name to reuse the existing configuration and world. |
| `SERVER_BRANCH` | `public`. Set this to a Steam branch to override it. |
| `SERVER_PUBLIC` | `false`. Set `true` to list the server in the public browser. |
| `SERVER_PASSWORD` | Blank. Leave this entry empty to clear the join password. |
| `RAM_GB` | `8`. Sets the maximum JVM heap in GB. |
| `PORT` | `16261`. The server also uses the next UDP port. |
| `RCON_PORT` | `27015`. Sets the TCP port for RCON. |
| `RCON_PASSWORD` | Blank. Leave this entry empty to clear the RCON password. |

Run `docker compose up -d` after editing `.env` to apply the new settings.

### Ports and player connections

Compose publishes UDP `16261` and `16262`. If you change `PORT`, update both UDP mappings in
`compose.yaml`. For remote players, allow the published game ports through any firewall or
router between the players and the server. If a player gets stuck on **Joining game…**, have
them enable **Use Steam Relay** in their saved server entry.

Compose also publishes RCON on TCP `27015`. Remove that mapping if you only need in-container
access, or prefix it with `127.0.0.1:` for host-local access. Update the container side of the
TCP mapping if you change `RCON_PORT`.

### Data on the host

| Directory | Contents |
|---|---|
| `./Zomboid/` | Server settings, worlds, player data, and mods. |
| `./zomboid-server/` | Game files that DepotDownloader fetches from Steam. |
| `./backups/` | Destination for planned backup support. |

Git ignores these directories and `.env`.

## Current Docker setup

Compose builds a local Ubuntu 22.04 image with Box64 and the ARM64 build of DepotDownloader.
The container runs as the non-root `server` user. At each startup, `init.sh` runs DepotDownloader
for the selected Steam branch, writes the JVM and server settings, and launches the x86-64 game
server through Box64. The entrypoint uses the shared JVM template in `templates/ProjectZomboid64.json`.

## Roadmap

- [x] Verify a clean build and first boot on ARM64, including write access on a fresh checkout.
- [ ] Test player joins and RCON.
- [ ] Test Box64 tuning and recovery from hung boots. Test whether Workshop mods need a
      case-insensitive filesystem overlay in the container.
- [ ] Add Workshop downloads for individual mods and collections, mod enable and disable controls,
      load order management, and scheduled mod updates.
- [ ] Add backup creation and restore, world reset, and RCON admin commands.
- [ ] Review the inherited installer, systemd units, and helper scripts. Keep the pieces the
      container needs and remove redundant code.

## Credits

| Author | Contribution |
|---|---|
| [1MrArk](https://github.com/1MrArk/ZomboidServer-arm) | Docker implementation, ARM64 Java wrapper, and container lifecycle and configuration |
| [kaanzapkinus](https://github.com/kaanzapkinus/ZomboidServer-arm) | Original ARM64 installer and JVM configuration |
| [Dyarven](https://github.com/Dyarven/zomboid-server-on-arm) | Earlier ARM server implementation |
| [Danixu](https://github.com/Danixu/project-zomboid-server-docker) | INI manipulation functions and server pre-configuration approach |
| [Navy-gif](https://github.com/Navy-gif/zomboid-container) | Reference for the Java environment and server launch |

The inherited `pzctl` workflow provides a reference for the roadmap. How those features will
work in Docker is still undecided.

The container uses [Box64](https://github.com/ptitSeb/box64) and
[DepotDownloader](https://github.com/SteamRE/DepotDownloader).

## License

The original project is licensed under the MIT License.

Portions of `init.sh` originate from [Danixu/project-zomboid-server-docker](https://github.com/Danixu/project-zomboid-server-docker?utm_source=chatgpt.com), licensed under GPL-3.0.
