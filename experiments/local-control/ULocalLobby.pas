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

implementation

uses Classes, SysUtils, DateUtils, fpjson, jsonparser, SDL2, UDisplay, UGraphic,
  UMusic, UNote, UPath, URenderer, USong, USongs, UText, UUnicodeUtils;

type
  TScreenLocalLobby = class(TMenu)
  private
    InviteOnly, PlayMusic: boolean;
    QrTexture: TTexture;
    LoadedName: UTF8String;
    procedure SyncQr;
  public
    destructor Destroy; override;
    procedure OnShowFinish; override;
    procedure OnHide; override;
    function ParseInput(PressedKey: cardinal; CharCode: UCS4Char; PressedDown: boolean): boolean; override;
    function Draw: boolean; override;
  end;

  TLobbyRow = record
    Title, Detail: UTF8String;
  end;

var
  ScreenLocalLobby: TScreenLocalLobby;
  DirectoryName, QrName: UTF8String;
  Rows: array[0..4] of TLobbyRow;
  RowCount, Countdown: integer;
  Deadline, NextPoll, MusicUntil: QWord;
  Online, MusicPlaying: boolean;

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
  I: integer;
  NowTick: QWord;
begin
  if DirectoryName = '' then Exit;
  NowTick := GetTickCount64;
  if NowTick < NextPoll then Exit;
  NextPoll := NowTick + 500;
  Online := false;
  Countdown := -1;
  RowCount := 0;
  QrName := '';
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
        Rows[I].Detail := Song.Get('artist', '') + UTF8String(' · ') + Song.Get('variant', '');
      end;
      RowCount := List.Count;
      Countdown := Obj.Get('countdown', -1);
      Online := Obj.Get('online', false);
      Name := Obj.Get('qr', '');
      if SafeImage(Name) then QrName := Name;
    except
      // Missing or malformed snapshots are equivalent to a disconnected service.
    end;
  finally
    Root.Free;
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
  ScreenLocalLobby.PlayMusic := false;
  Display.FadeTo(@ScreenLocalLobby);
end;

procedure StopLobbyMusic;
begin
  if not MusicPlaying then Exit;
  MusicPlaying := false;
  AudioPlayback.Stop;
  AudioPlayback.SetVolume(1.0);
end;

procedure StartLobbyMusic;
var
  I, First: integer;
  Song: TSong;
  FileName: IPath;
begin
  if (Songs = nil) or (Songs.SongList.Count = 0) then Exit;
  First := Random(Songs.SongList.Count);
  for I := 0 to Songs.SongList.Count - 1 do
  begin
    Song := TSong(Songs.SongList[(First + I) mod Songs.SongList.Count]);
    if (Song = CurrentSong) and (I < Songs.SongList.Count - 1) then Continue;
    if not Song.Audio.IsSet then Continue;
    FileName := Song.Path.Append(Song.Audio);
    if not FileName.IsFile then Continue;
    if not AudioPlayback.Open(FileName, nil) then Continue;
    AudioPlayback.SetVolume(0.20);
    AudioPlayback.Play;
    MusicPlaying := true;
    MusicUntil := GetTickCount64 + 10000;
    Exit;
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
    ScreenLocalLobby.PlayMusic := true;
    Deadline := 0;
  end;
end;

procedure TScreenLocalLobby.OnShowFinish;
begin
  inherited;
  if PlayMusic then StartLobbyMusic;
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

procedure TScreenLocalLobby.SyncQr;
var FullName: IPath;
begin
  if LoadedName = QrName then Exit;
  FreeAndNil(QrTexture);
  LoadedName := '';
  if QrName = '' then Exit;
  FullName := Path(DirectoryName + '/' + QrName);
  if not FullName.IsFile then Exit;
  QrTexture := Renderer.LoadTexture(FullName);
  LoadedName := QrName;
end;

procedure LabelText(X, Y, Width, Size: single; const Value: UTF8String;
                    R, G, B: single);
var Line: UTF8String;
begin
  SetFontFamily(0);
  SetFontStyle(0);
  SetFontSize(Size);
  SetFontItalic(false);
  SetFontReflection(false, 0);
  SetFontColor(R, G, B, 1);
  Line := Value;
  if TextWidth(Line) > Width then
  begin
    while (LengthUTF8(Line) > 0) and (TextWidth(Line + UTF8String('…')) > Width) do
      Line := UTF8Copy(Line, 1, LengthUTF8(Line) - 1);
    Line := Line + UTF8String('…');
  end;
  SetFontPos(X, Y);
  PrintText(Line);
end;

function TScreenLocalLobby.Draw: boolean;
var I, Y, QrSize, QrX, QrY, Seconds: integer;
begin
  Poll;
  if MusicPlaying and ((GetTickCount64 >= MusicUntil) or AudioPlayback.Finished or not Online) then
    StopLobbyMusic;
  SyncQr;
  // This screen has no themed background to clear the previous screen's buffers.
  Renderer.SetClearColor(0.055, 0.085, 0.12, 1);
  Renderer.ClearFrameBuffer(CLEAR_COLOR or CLEAR_DEPTH);
  LabelText(44, 37, 690, 18, 'KARAFLOW  /  KARAOKE LOCAL', 0.49, 0.92, 0.76);
  if InviteOnly then
  begin
    LabelText(44, 75, 710, 38, 'QR de invitación', 1, 1, 1);
    QrSize := 330;
    QrX := 235;
    QrY := 133;
  end
  else
  begin
    LabelText(44, 75, 422, 38, 'Sala de espera', 1, 1, 1);
    LabelText(44, 139, 410, 23, 'Próximas canciones', 0.72, 0.82, 0.91);
    if RowCount = 0 then
    begin
      if Online then LabelText(44, 190, 385, 22, 'Todavía no hay peticiones.', 1, 1, 1)
      else LabelText(44, 190, 385, 22, 'Servicio web desconectado.', 1, 1, 1);
    end;
    for I := 0 to RowCount - 1 do
    begin
      Y := 181 + I * 68;
      Renderer.DrawQuad(44, Y - 3, 0, 412, 60, 0.095, 0.145, 0.19, 1);
      LabelText(55, Y + 6, 43, 23, Format('%.2d', [I + 1]), 0.49, 0.92, 0.76);
      LabelText(91, Y + 4, 351, 22, Rows[I].Title, 1, 1, 1);
      LabelText(91, Y + 31, 351, 16, Rows[I].Detail, 0.72, 0.82, 0.91);
    end;
    QrSize := 264;
    QrX := 491;
    QrY := 168;
  end;
  if Assigned(QrTexture) and not QrTexture.IsEmpty then
  begin
    QrTexture.X := QrX;
    QrTexture.Y := QrY;
    QrTexture.W := QrSize;
    QrTexture.H := QrSize;
    Renderer.DrawTexture(QrTexture);
    if InviteOnly then
      LabelText(221, 484, 470, 21, 'Escanea para pedir una canción', 1, 1, 1)
    else
      LabelText(489, 454, 265, 17, 'Escanea para pedir una canción', 1, 1, 1);
  end
  else
    LabelText(QrX, QrY + 28, 265, 19, 'Invitación no disponible', 0.72, 0.82, 0.91);
  if Online and (Countdown >= 0) then
  begin
    if InviteOnly then Y := 511 else Y := 74;
    Seconds := Countdown;
    if Seconds > 10 then Seconds := 10;
    Renderer.DrawQuad(491, Y, 0, 264, 52, 0.095, 0.20, 0.20, 1);
    if Seconds > 0 then
    begin
      LabelText(504, Y + 13, 144, 18, 'SIGUIENTE EN', 0.72, 0.82, 0.91);
      LabelText(664, Y + 1, 78, 35, Format('%.2d s', [Seconds]), 0.49, 0.92, 0.76);
      Renderer.DrawQuad(491, Y + 48, 0, 264 * Seconds / 10, 4, 0.49, 0.92, 0.76, 1);
    end
    else LabelText(504, Y + 12, 237, 22, 'Preparando siguiente…', 0.49, 0.92, 0.76);
  end;
  LabelText(44, 556, 708, 17, 'Esc  Volver al selector     I  Cambiar vista', 0.72, 0.82, 0.91);
  Result := true;
end;

end.
