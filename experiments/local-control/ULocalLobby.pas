{ SPDX-License-Identifier: GPL-2.0-or-later }
unit ULocalLobby;

{$mode delphi}{$H+}
{$codepage utf8}

interface

uses UMenu;

procedure LobbyOpen;
procedure LobbyClose;
function LobbyEnabled: boolean;
procedure ShowLobby(InviteOnly: boolean);
function InLobby: boolean;
procedure LobbyAfterResults(Active: boolean);
procedure StopLobbyMusic;
function HasGuestQr: boolean;
function DrawGuestQr(X, Y, Width, Height: single): boolean;
function DrawPrivateHostQr(X, Y, Width, Height: single): boolean;

implementation

uses Classes, SysUtils, DateUtils, Math, fpjson, jsonparser, SDL2, UDisplay, UGraphic,
  ULocalLook, UMusic, UPath, URenderer, USong, USongs;

type
  TScreenLocalLobby = class(TMenu)
  private
    InviteOnly: boolean;
    QrTexture: TTexture;
    LoadedName: UTF8String;
    procedure SyncQr;
  public
    destructor Destroy; override;
    procedure OnHide; override;
    function ParseInput(PressedKey: cardinal; CharCode: UCS4Char; PressedDown: boolean): boolean; override;
    function Draw: boolean; override;
  end;

  TLobbyRow = record
    Title, Artist, Variant: UTF8String;
  end;

const
  LobbyClipSeconds = 15.0;
  LobbyEmptyClipSeconds = 30.0;
  LobbyVolume = 0.55;
  LobbyStallMS = 2000;

var
  ScreenLocalLobby: TScreenLocalLobby;
  DirectoryName, QrName, MusicTitle, MusicArtist, LastMusicPath: UTF8String;
  GuestQrTexture, HostQrTexture: TTexture;
  LoadedGuestQr, HostQrName, LoadedHostQr: UTF8String;
  Rows: array[0..4] of TLobbyRow;
  RowCount, Countdown, CountdownTotal, LastCountdown, LastCountdownTotal, LastCountdownMS: integer;
  Deadline, NextPoll, CountdownEndTick, MusicUntil, MusicMovedAt, RetryMusicAt: QWord;
  MusicLastPos: real;
  Online, MusicPlaying, CountdownTracked: boolean;

function SafeImage(const Name: UTF8String): boolean;
var I: integer;
begin
  Result := false;
  if (Length(Name) <> 27) or (Copy(Name, 1, 7) <> 'invite-') or
     (Copy(Name, 24, 4) <> '.png') then Exit;
  for I := 8 to 23 do
    if not (Name[I] in ['0'..'9', 'a'..'f']) then Exit;
  Result := true;
end;

procedure Poll;
var
  Stream: TFileStream;
  TextData: RawByteString;
  Root, Data, Row: TJSONData;
  Obj, Song: TJSONObject;
  List: TJSONArray;
  Name: UTF8String;
  UntilTime, NowTime: Int64;
  I, RawCountdownMS, TargetMS: integer;
  NowTick, TargetEnd: QWord;
begin
  if DirectoryName = '' then Exit;
  NowTick := GetTickCount64;
  if NowTick < NextPoll then Exit;
  NextPoll := NowTick + 500;
  Online := false;
  Countdown := -1;
  RawCountdownMS := -1;
  RowCount := 0;
  QrName := '';
  HostQrName := '';
  Root := nil;
  try
    try
      Stream := TFileStream.Create(DirectoryName + '/lobby.json', fmOpenRead or fmShareDenyNone);
      try
        if (Stream.Size < 2) or (Stream.Size > 16384) then Exit;
        SetLength(TextData, Stream.Size);
        Stream.ReadBuffer(TextData[1], Length(TextData));
      finally
        Stream.Free;
      end;
      Root := GetJSON(TextData);
      if not (Root is TJSONObject) then Exit;
      Obj := TJSONObject(Root);
      NowTime := DateTimeToUnix(Now, false);
      UntilTime := Obj.Get('until', Int64(0));
      if (UntilTime < NowTime) or (UntilTime > NowTime + 10) then Exit;
      Data := Obj.Find('rows');
      if not (Data is TJSONArray) then Exit;
      List := TJSONArray(Data);
      if List.Count > Length(Rows) then Exit;
      for I := 0 to List.Count - 1 do
      begin
        Row := List.Items[I];
        if not (Row is TJSONObject) then Exit;
        Song := TJSONObject(Row);
        Rows[I].Title := Song.Get('title', '');
        Rows[I].Artist := Song.Get('artist', '');
        Rows[I].Variant := Song.Get('variant', '');
      end;
      RowCount := List.Count;
      Countdown := Obj.Get('countdown', -1);
      CountdownTotal := EnsureRange(Obj.Get('countdownTotal', 15), 1, 60);
      RawCountdownMS := Obj.Get('countdownMs', -1);
      Online := Obj.Get('online', false);
      Name := Obj.Get('qr', '');
      if SafeImage(Name) then QrName := Name;
      Name := Obj.Get('hostQr', '');
      if Online and SafeImage(Name) then HostQrName := Name;
    except
      // Missing or malformed snapshots are equivalent to a disconnected service.
    end;
  finally
    Root.Free;
    if Online and (Countdown >= 0) then
    begin
      if RawCountdownMS >= 0 then
      begin
        TargetMS := EnsureRange(RawCountdownMS, 0, CountdownTotal * 1000);
        TargetEnd := NowTick + QWord(TargetMS);
        if (not CountdownTracked) or (CountdownTotal <> LastCountdownTotal) or
           (TargetMS > LastCountdownMS) or
           ((TargetMS <> LastCountdownMS) and (Abs(Int64(TargetEnd) - Int64(CountdownEndTick)) > 350)) then
          CountdownEndTick := TargetEnd;
        LastCountdownMS := TargetMS;
      end
      else
      begin
        TargetMS := EnsureRange(Countdown, 0, CountdownTotal) * 1000;
        if (not CountdownTracked) or (CountdownTotal <> LastCountdownTotal) or
           (Countdown <> LastCountdown) then
          CountdownEndTick := NowTick + QWord(TargetMS);
        LastCountdownMS := TargetMS;
      end;
      CountdownTracked := true;
      LastCountdown := Countdown;
      LastCountdownTotal := CountdownTotal;
    end
    else
    begin
      CountdownTracked := false;
      CountdownEndTick := 0;
      LastCountdown := -1;
      LastCountdownMS := -1;
    end;
  end;
end;

procedure LobbyOpen;
begin
  DirectoryName := GetEnvironmentVariable('KARAFLOW_LOBBY_DIR');
  if DirectoryName <> '' then ScreenLocalLobby := TScreenLocalLobby.Create;
end;

procedure LobbyClose;
begin
  StopLobbyMusic;
  FreeAndNil(GuestQrTexture);
  LoadedGuestQr := '';
  FreeAndNil(HostQrTexture);
  LoadedHostQr := '';
  FreeAndNil(ScreenLocalLobby);
  DirectoryName := '';
end;

function LobbyEnabled: boolean;
begin
  Result := Assigned(ScreenLocalLobby) and (Screens = 1);
end;

function InLobby: boolean;
begin
  Result := Assigned(ScreenLocalLobby) and (Display.CurrentScreen = @ScreenLocalLobby);
end;

procedure ShowLobby(InviteOnly: boolean);
begin
  if not LobbyEnabled then Exit;
  ScreenLocalLobby.InviteOnly := InviteOnly;
  Display.FadeTo(@ScreenLocalLobby);
end;

procedure StopLobbyMusic;
begin
  if not MusicPlaying then Exit;
  MusicPlaying := false;
  AudioPlayback.Stop;
  AudioPlayback.Close;
  MusicTitle := '';
  MusicArtist := '';
end;

function PlayLobbyClip(Song: TSong; const FileName: IPath): boolean;
var
  AudioLength, TrackStart, TrackEnd, PreviewStart, ClipStart, ClipLength, MaxClipSeconds: real;
  NowTick: QWord;
begin
  Result := false;
  if not FileName.IsFile or not AudioPlayback.Open(FileName, nil) then Exit;
  AudioLength := AudioPlayback.Length;
  if (AudioLength <= 0) or IsNan(AudioLength) or IsInfinite(AudioLength) then
  begin
    AudioPlayback.Close;
    Exit;
  end;

  Song.GetPreviewRange(AudioLength, PreviewStart, TrackEnd);
  TrackStart := EnsureRange(Song.Start, 0.0, AudioLength);
  if TrackStart >= TrackEnd then TrackStart := 0;
  if (Song.PreviewStart > 0) and (PreviewStart = Song.PreviewStart) then
    ClipStart := PreviewStart
  else
    ClipStart := (TrackStart + TrackEnd) / 2;
  if RowCount = 0 then MaxClipSeconds := LobbyEmptyClipSeconds
  else MaxClipSeconds := LobbyClipSeconds;
  ClipStart := Min(ClipStart, Max(TrackStart, TrackEnd - MaxClipSeconds));
  ClipLength := Min(MaxClipSeconds, TrackEnd - ClipStart);

  AudioPlayback.Position := ClipStart;
  AudioPlayback.SetVolume(LobbyVolume);
  AudioPlayback.Play;
  MusicTitle := Song.Title;
  MusicArtist := Song.Artist;
  LastMusicPath := FileName.ToUTF8;
  MusicPlaying := true;
  NowTick := GetTickCount64;
  MusicUntil := NowTick + Round(ClipLength * 1000);
  MusicLastPos := AudioPlayback.Position;
  MusicMovedAt := NowTick;
  Result := true;
end;

procedure StartLobbyMusic;
var
  I, First: integer;
  Song, Previous: TSong;
  FileName: IPath;
begin
  if (Songs = nil) or (Songs.SongList.Count = 0) then Exit;
  First := Random(Songs.SongList.Count);
  Previous := nil;
  for I := 0 to Songs.SongList.Count - 1 do
  begin
    Song := TSong(Songs.SongList[(First + I) mod Songs.SongList.Count]);
    if not Song.Audio.IsSet then Continue;
    FileName := Song.Path.Append(Song.Audio);
    if FileName.ToUTF8 = LastMusicPath then Previous := Song
    else if PlayLobbyClip(Song, FileName) then Exit;
  end;
  if Assigned(Previous) then PlayLobbyClip(Previous, Previous.Path.Append(Previous.Audio));
end;

procedure UpdateLobbyMusic;
var
  NowTick: QWord;
  CurrentPos: real;
begin
  if not InLobby or Assigned(Display.NextScreen) then
  begin
    StopLobbyMusic;
    RetryMusicAt := 0;
    Exit;
  end;
  NowTick := GetTickCount64;
  if MusicPlaying then
  begin
    CurrentPos := AudioPlayback.Position;
    if not IsNan(CurrentPos) and not IsInfinite(CurrentPos) and
       (Abs(CurrentPos - MusicLastPos) >= 0.05) then
    begin
      MusicLastPos := CurrentPos;
      MusicMovedAt := NowTick;
    end;
    if (NowTick >= MusicUntil) or AudioPlayback.Finished or
       (NowTick >= MusicMovedAt + LobbyStallMS) then
      StopLobbyMusic;
  end;
  if not MusicPlaying and (NowTick >= RetryMusicAt) then
  begin
    StartLobbyMusic;
    if not MusicPlaying then RetryMusicAt := GetTickCount64 + 5000;
  end;
end;

procedure LobbyAfterResults(Active: boolean);
begin
  if not LobbyEnabled or not Active then
  begin
    Deadline := 0;
    Exit;
  end;
  if Deadline = 0 then Deadline := GetTickCount64 + 5000;
  Poll;
  if Online and (GetTickCount64 >= Deadline) then
  begin
    ShowLobby(false);
    Deadline := 0;
  end;
end;

procedure TScreenLocalLobby.OnHide;
begin
  StopLobbyMusic;
  inherited;
end;

destructor TScreenLocalLobby.Destroy;
begin
  FreeAndNil(QrTexture);
  inherited;
end;

function TScreenLocalLobby.ParseInput(PressedKey: cardinal; CharCode: UCS4Char; PressedDown: boolean): boolean;
begin
  Result := true;
  if not PressedDown then Exit;
  case PressedKey of
    SDLK_ESCAPE, SDLK_BACKSPACE, SDLK_RETURN:
      begin
        StopLobbyMusic;
        FadeTo(@ScreenSong);
      end;
    SDLK_I: InviteOnly := not InviteOnly;
  end;
end;

procedure SyncLocalQr(var Texture: TTexture; var LoadedName: UTF8String; const Name: UTF8String);
var FullName: IPath;
begin
  if LoadedName = Name then Exit;
  FreeAndNil(Texture);
  LoadedName := '';
  if Name = '' then Exit;
  FullName := Path(DirectoryName + '/' + Name);
  if not FullName.IsFile then Exit;
  Texture := Renderer.LoadTexture(FullName);
  LoadedName := Name;
end;

procedure TScreenLocalLobby.SyncQr;
begin
  SyncLocalQr(QrTexture, LoadedName, QrName);
end;

function HasGuestQr: boolean;
begin
  Poll;
  if Online then
    SyncLocalQr(GuestQrTexture, LoadedGuestQr, QrName)
  else
    SyncLocalQr(GuestQrTexture, LoadedGuestQr, '');
  Result := Assigned(GuestQrTexture) and not GuestQrTexture.IsEmpty;
end;

function DrawGuestQr(X, Y, Width, Height: single): boolean;
begin
  Result := HasGuestQr;
  if not Result then Exit;
  GuestQrTexture.X := X;
  GuestQrTexture.Y := Y;
  GuestQrTexture.W := Width;
  GuestQrTexture.H := Height;
  GuestQrTexture.Z := 0;
  Renderer.DrawTexture(GuestQrTexture);
end;

function DrawPrivateHostQr(X, Y, Width, Height: single): boolean;
begin
  Poll;
  SyncLocalQr(HostQrTexture, LoadedHostQr, HostQrName);
  Result := Assigned(HostQrTexture) and not HostQrTexture.IsEmpty;
  if not Result then Exit;
  HostQrTexture.X := X;
  HostQrTexture.Y := Y;
  HostQrTexture.W := Width;
  HostQrTexture.H := Height;
  Renderer.DrawTexture(HostQrTexture);
end;

function TScreenLocalLobby.Draw: boolean;
var I, Y, QrSize, QrX, QrY, Seconds, RemainingMS, TotalMS: integer;
    NowTick: QWord;
    Section, Detail: UTF8String;
    Timed: boolean;
begin
  Poll;
  UpdateLobbyMusic;
  SyncQr;
  Timed := Online and (Countdown >= 0);
  TotalMS := Max(1, CountdownTotal) * 1000;
  if Timed and CountdownTracked then
  begin
    NowTick := GetTickCount64;
    if NowTick < CountdownEndTick then
      RemainingMS := EnsureRange(integer(CountdownEndTick - NowTick), 0, TotalMS)
    else
      RemainingMS := 0;
  end
  else
    RemainingMS := 0;
  if RemainingMS > 0 then
    Seconds := EnsureRange((RemainingMS + 999) div 1000, 0, CountdownTotal)
  else
    Seconds := 0;
  if not Online then Section := LocalText('Servicio desconectado', 'Service offline')
  else if RowCount = 0 then Section := LocalText('Cola vacía', 'Queue empty')
  else Section := LocalText('Peticiones en cola', 'Queued requests');
  StageBackdrop(Section);
  if InviteOnly then
  begin
    StageLabel(36, 105, 728, 43, LocalText('Invita al karaoke', 'Invite to karaoke'), StageText, true);
    QrSize := 286;
    QrX := 257;
    QrY := 175;
  end
  else
  begin
    StageLabel(36, 105, 472, 48, LocalText('Sala de espera', 'Waiting room'), StageText, true);
    if RowCount > 0 then
    begin
      StageCard(36, 179, 456, 134, StageSelected, StageBorder);
      StageLabel(52, 190, 258, 16, LocalText('SIGUIENTE TURNO', 'NEXT UP'), StageAccent, true);
      StageLabel(52, 220, 310, 29, Rows[0].Title, StageText, true);
      StageLabel(52, 257, 314, 18, Rows[0].Artist, StageMuted);
      StageLabel(52, 278, 415, 14, Rows[0].Variant, StageMuted);
      if Timed then
      begin
        StageLabel(377, 212, 104, 37, Format('%.2d s', [Seconds]), StageAccent, true);
        DrawLocalCountdownBar(52, 297, 420, 6, RemainingMS, TotalMS);
      end;
      if RowCount > 1 then
      begin
        StageLabel(36, 330, 456, 16, LocalText('DESPUÉS', 'UP NEXT'), StageMuted, true);
        for I := 1 to RowCount - 1 do
        begin
          Y := 355 + (I - 1) * 44;
          StageLabel(44, Y + 5, 28, 16, IntToStr(I + 1), StageMuted);
          StageLabel(81, Y, 411, 19, Rows[I].Title, StageText, true);
          Detail := Rows[I].Artist;
          if Rows[I].Variant <> '' then Detail := Detail + UTF8String(' · ') + Rows[I].Variant;
          StageLabel(81, Y + 20, 411, 15, Detail, StageMuted);
          if I < RowCount - 1 then StageFill(36, Y + 37, 456, 1, StageBorder);
        end;
      end;
    end
    else
    begin
      StageCard(36, 179, 456, 134, StageSurface, StageBorder);
      StageLabel(52, 192, 420, 15, LocalText('COLA VACÍA', 'QUEUE EMPTY'), StageMuted, true);
      if Online then
      begin
        StageLabel(52, 224, 420, 24, LocalText('Todavía no hay peticiones.', 'No song requests yet.'), StageText, true);
        StageLabel(52, 260, 420, 16, LocalText('Escanea el QR con tu móvil para pedir una canción.', 'Scan the QR with your phone to request a song.'), StageMuted);
      end
      else
      begin
        StageLabel(52, 224, 420, 24, LocalText('Servicio desconectado.', 'Service offline.'), StageText, true);
        StageLabel(52, 260, 420, 16, LocalText('Abre el servicio de KaraFlow para recibir peticiones.', 'Start the KaraFlow service to receive requests.'), StageMuted);
      end;
    end;
    StageCard(516, 179, 248, 333, StageSurface, StageBorder);
    QrSize := 216;
    QrX := 532;
    QrY := 196;
  end;
  if Assigned(QrTexture) and not QrTexture.IsEmpty then
  begin
    QrTexture.X := QrX;
    QrTexture.Y := QrY;
    QrTexture.W := QrSize;
    QrTexture.H := QrSize;
    Renderer.DrawTexture(QrTexture);
    if InviteOnly then
    begin
      StageLabel(258, 471, 320, 21, LocalText('Pide tu canción', 'Request your song'), StageText, true);
      StageLabel(258, 500, 320, 16, LocalText('Escanea con tu móvil en la misma Wi-Fi', 'Scan with your phone on the same Wi-Fi'), StageMuted);
    end
    else
    begin
      StageLabel(532, 425, 218, 23, LocalText('Pide tu canción', 'Request your song'), StageText, true);
      StageLabel(532, 461, 218, 16, LocalText('Escanea con tu móvil', 'Scan with your phone'), StageMuted);
      StageLabel(532, 483, 218, 15, LocalText('Usa la misma Wi-Fi', 'Join the same Wi-Fi'), StageMuted);
    end;
  end
  else StageLabel(QrX, QrY + 28, 216, 18, LocalText('QR no disponible', 'QR unavailable'), StageMuted);
  if InviteOnly and Timed then
  begin
    StageLabel(554, 111, 208, 26, Format(LocalText('Siguiente en %d s', 'Next in %d s'), [Seconds]), StageAccent, true);
    DrawLocalCountdownBar(554, 146, 208, 6, RemainingMS, TotalMS);
  end;
  DrawLocalNowPlayingBar(MusicPlaying, MusicTitle, MusicArtist);
  Result := true;
end;

end.
