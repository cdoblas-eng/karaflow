// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0

mod catalog;
mod engine;
mod http;
mod room;
mod song_sources;
mod suggestions;

use clap::Parser;
use qrcode::{Color, QrCode};
use sha2::{Digest, Sha256};
use std::{
    io::{self, Write},
    net::Ipv4Addr,
    path::{Path, PathBuf},
    sync::{Arc, Mutex},
    time::{Duration, Instant},
};
use tokio::{
    net::TcpListener,
    signal::unix::{SignalKind, signal},
    sync::watch,
};

#[derive(Parser)]
#[command(version, about = "Servidor local de Karaflow")]
struct Args {
    profile: PathBuf,
    #[arg(long, default_value_t = 8765)]
    port: u16,
    #[arg(long)]
    guest_address: Option<Ipv4Addr>,
    #[arg(long, default_value_t = 8766)]
    guest_port: u16,
    #[arg(long, requires = "guest_address")]
    remote_host: bool,
    #[arg(long, conflicts_with = "guest_address")]
    public_guest_host: Option<String>,
    #[arg(long, requires = "public_guest_host")]
    public_remote_port: Option<u16>,
    #[arg(long)]
    suggestions_db: Option<PathBuf>,
    #[arg(long, requires_all = ["song_worker", "song_python"])]
    song_library: Option<PathBuf>,
    #[arg(long, requires = "song_library")]
    song_worker: Option<PathBuf>,
    #[arg(long, requires = "song_library")]
    song_python: Option<PathBuf>,
    #[arg(long, requires = "song_library")]
    song_repository: Vec<String>,
}

#[tokio::main]
async fn main() {
    if let Err(error) = run(Args::parse()).await {
        eprintln!("Karaflow: {error}");
        std::process::exit(1);
    }
}

async fn run(args: Args) -> Result<(), Box<dyn std::error::Error>> {
    let mut interrupt = signal(SignalKind::interrupt())?;
    let mut terminate = signal(SignalKind::terminate())?;
    let guest = if let Some(address) = args.guest_address {
        if !address.is_private() {
            return Err(
                io::Error::other("--guest-address debe ser una IPv4 privada de la LAN").into(),
            );
        }
        Some(TcpListener::bind((address, args.guest_port)).await?)
    } else if args.public_guest_host.is_some() {
        Some(TcpListener::bind((Ipv4Addr::LOCALHOST, args.guest_port)).await?)
    } else {
        None
    };
    let host = TcpListener::bind((Ipv4Addr::LOCALHOST, args.port)).await?;
    let mobile_tcp = args
        .guest_address
        .filter(|_| args.remote_host)
        .map(|address| (address, 0))
        .or(args
            .public_remote_port
            .map(|port| (Ipv4Addr::LOCALHOST, port)));
    let mobile = if let Some(endpoint) = mobile_tcp {
        let listener = TcpListener::bind(endpoint).await?;
        let https = args.public_remote_port.is_some();
        let authority = if https {
            args.public_guest_host.clone().unwrap()
        } else {
            listener.local_addr()?.to_string()
        };
        let token = room::token();
        let url = if https {
            format!("https://{authority}/anfitrion/#{token}")
        } else {
            format!("http://{authority}/#{token}")
        };
        let invite = Arc::new(http::PrivateInvite {
            qr: qr_image(&url).ok(),
            url,
        });
        Some((listener, authority, https, Arc::<str>::from(token), invite))
    } else {
        None
    };
    let guest_address = guest
        .as_ref()
        .map(|listener| listener.local_addr().map(|addr| addr.to_string()))
        .transpose()?;
    let guest_authority = args.public_guest_host.clone().or(guest_address);
    if let Some(name) = &args.public_guest_host
        && (name.len() > 253
            || !name.contains('.')
            || name.split('.').any(|label| {
                label.is_empty()
                    || label.len() > 63
                    || label.starts_with('-')
                    || label.ends_with('-')
                    || !label
                        .bytes()
                        .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == b'-')
            }))
    {
        return Err(
            io::Error::other("--public-guest-host debe ser un nombre DNS en minúsculas").into(),
        );
    }
    let public = args.public_guest_host.is_some();
    let authority = host.local_addr()?.to_string();
    let engine = engine::Engine::new(args.profile.clone());
    let room = room::Room::new(
        engine,
        guest_authority
            .as_ref()
            .map(|addr| format!("{}://{addr}", if public { "https" } else { "http" })),
    );
    let qr = room
        .invite_url()
        .and_then(|url| qr_image(url).ok())
        .map(Arc::new);
    let room = Arc::new(Mutex::new(room));
    let suggestions_path = match args.suggestions_db {
        Some(path) => path,
        None => suggestions::Store::default_path()?,
    };
    let suggestions = Arc::new(suggestions::Store::open(suggestions_path)?);
    let song_sources = args.song_library.map(|library| {
        Arc::new(song_sources::Sources {
            python: args.song_python.unwrap(),
            script: args.song_worker.unwrap(),
            profile: args.profile.clone(),
            library,
            repositories: args.song_repository,
            operation: Mutex::new(()),
        })
    });
    let site = http::Site {
        host: true,
        authority: authority.clone(),
        https: false,
        room: room.clone(),
        qr: qr.clone(),
        suggestions,
        song_sources,
        remote_token: None,
        private_invite: mobile.as_ref().map(|(_, _, _, _, invite)| invite.clone()),
    };
    let private_invite = site.private_invite.clone();
    let (stop, watch) = watch::channel(false);
    let mut servers = tokio::task::JoinSet::new();
    servers.spawn(serve(host, site.clone(), watch.clone()));
    if let Some((listener, authority, https, token, _)) = mobile {
        servers.spawn(serve(
            listener,
            http::Site {
                authority,
                https,
                remote_token: Some(token),
                qr: None,
                private_invite: None,
                ..site.clone()
            },
            watch.clone(),
        ));
    }
    if let (Some(listener), Some(authority)) = (guest, guest_authority) {
        servers.spawn(serve(
            listener,
            http::Site {
                host: false,
                authority,
                https: public,
                qr: None,
                private_invite: None,
                ..site
            },
            watch.clone(),
        ));
    }
    let publisher = tokio::spawn(publish(room, args.profile, qr, private_invite, watch));
    println!("http://{authority}");
    io::stdout().flush()?;
    tokio::select! {
        _ = interrupt.recv() => {}
        _ = terminate.recv() => {}
        _ = servers.join_next() => {}
    }
    let _ = stop.send(true);
    publisher.await?;
    let _ = tokio::time::timeout(Duration::from_secs(2), servers.join_all()).await;
    Ok(())
}

async fn serve(
    listener: TcpListener,
    site: http::Site,
    mut stop: watch::Receiver<bool>,
) -> io::Result<()> {
    axum::serve(listener, http::router(site))
        .with_graceful_shutdown(async move {
            let _ = stop.wait_for(|stopped| *stopped).await;
        })
        .await
}

struct Publisher {
    path: PathBuf,
    qr: Option<Arc<http::Qr>>,
    private_invite: Option<Arc<http::PrivateInvite>>,
    owns: bool,
}

impl Publisher {
    fn update(&mut self, room: &mut room::Room) -> io::Result<()> {
        if !self.path.join("session").is_file() {
            return Ok(());
        }
        let name = self
            .qr
            .as_ref()
            .map(|qr| qr.name.as_str())
            .unwrap_or_default();
        let private_qr = self
            .private_invite
            .as_ref()
            .and_then(|invite| invite.qr.as_ref());
        if !self.owns {
            for qr in [self.qr.as_deref(), private_qr].into_iter().flatten() {
                atomic(&self.path, &qr.name, &qr.png)?;
            }
        }
        self.owns = true;
        let mut lobby = room.lobby(name);
        lobby["hostQr"] = serde_json::json!(private_qr.map_or("", |qr| qr.name.as_str()));
        let payload = serde_json::to_vec(&lobby)?;
        atomic(&self.path, "lobby.json", &payload)
    }
}

impl Drop for Publisher {
    fn drop(&mut self) {
        if self.owns {
            let _ = std::fs::remove_file(self.path.join("lobby.json"));
            if let Some(qr) = &self.qr {
                let _ = std::fs::remove_file(self.path.join(&qr.name));
            }
            if let Some(qr) = self
                .private_invite
                .as_ref()
                .and_then(|invite| invite.qr.as_ref())
            {
                let _ = std::fs::remove_file(self.path.join(&qr.name));
            }
        }
    }
}

async fn publish(
    room: Arc<Mutex<room::Room>>,
    profile: PathBuf,
    qr: Option<Arc<http::Qr>>,
    private_invite: Option<Arc<http::PrivateInvite>>,
    mut stop: watch::Receiver<bool>,
) {
    let mut pub_state = Publisher {
        path: profile,
        qr,
        private_invite,
        owns: false,
    };
    let mut last_publish = None::<Instant>;
    let mut timer = tokio::time::interval(Duration::from_millis(250));
    timer.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Skip);
    loop {
        tokio::select! {
            _ = stop.changed() => break,
            _ = timer.tick() => {
                let room = room.clone();
                let should_publish = last_publish.is_none_or(|last| last.elapsed() >= Duration::from_millis(500));
                let result = tokio::task::spawn_blocking(move || {
                    let mut room = room.lock().unwrap();
                    room.tick();
                    if should_publish {
                        let _ = pub_state.update(&mut room);
                    }
                    pub_state
                }).await;
                let Ok(state) = result else { break; };
                pub_state = state;
                if should_publish { last_publish = Some(Instant::now()); }
            }
        }
    }
}

fn atomic(path: &Path, name: &str, data: &[u8]) -> io::Result<()> {
    let mut file = tempfile::Builder::new()
        .prefix(".lobby-")
        .tempfile_in(path)?;
    file.write_all(data)?;
    file.persist(path.join(name))?;
    Ok(())
}

fn qr_image(invite: &str) -> Result<http::Qr, Box<dyn std::error::Error>> {
    let code = QrCode::new(invite)?;
    let modules = code.width();
    let scale = 6;
    let size = (modules + 8) * scale;
    let colors = code.to_colors();
    let mut pixels = vec![255; size * size];
    for y in 0..modules {
        for x in 0..modules {
            if colors[y * modules + x] != Color::Dark {
                continue;
            }
            for row in (y + 4) * scale..(y + 5) * scale {
                let left = row * size + (x + 4) * scale;
                pixels[left..left + scale].fill(0);
            }
        }
    }
    let mut png = Vec::new();
    {
        let mut encoder = png::Encoder::new(&mut png, size as u32, size as u32);
        encoder.set_color(png::ColorType::Grayscale);
        encoder.write_header()?.write_image_data(&pixels)?;
    }
    let digest = hex::encode(&Sha256::digest(invite)[..8]);
    Ok(http::Qr {
        name: format!("invite-{digest}.png"),
        png,
    })
}
