{ SPDX-License-Identifier: GPL-2.0-or-later }
unit ULocalControl;

{$mode delphi}{$H+}
interface

procedure LocalOpen;
procedure LocalClose;
procedure LocalReload;
procedure LocalTick;
procedure LocalPlaying;
procedure LocalEnd(const Reason: ShortString);

implementation

uses SysUtils, fgl, fpjson, ULocalLobby, ULocalWire, UGraphic, UDisplay, USong, USongs, UIni, UNote,
  UPlaylist, UMusic;

type
  TVariant = record
    ID: TKey;
    Path: UTF8String;
    Song: TSong;
  end;
  TTrackIDs = TFPGMap<UTF8String, TKey>;

var
  Enabled, Started, RealCatalog: boolean;
  Tracks: array of TVariant;
  CatalogPayload: RawByteString;
  History: array[1..64] of TCommand;
  Count, ResultRun: integer;
  State: TSnapshot;
  Reply: TReply;
  InitialPosition: int64;

function NewID: TKey;
var G: TGUID;
begin
  if CreateGUID(G) <> 0 then Exit('-');
  Result := Copy(GUIDToString(G), 2, 36);
end;

function SongKey(I: integer): UTF8String;
begin
  with CatSongs.Song[I] do
    Result := Path.Append(FileName).ToUTF8;
end;

procedure BuildCatalog;
var
  Projection: TJSONArray;
  PreviousIDs: TTrackIDs;
  Item: TJSONObject;
  Song: TSong;
  I, Match: integer;
  Revision: TKey;
begin
  State.First := 'catalog';
  State.Second := '-';
  CatalogPayload := '';
  Revision := NewID;
  if (Revision = '-') or (Songs.SongList.Count > MaxCatalogSongs) then
  begin
    SetLength(Tracks, 0);
    Exit;
  end;

  PreviousIDs := TTrackIDs.Create;
  Projection := TJSONArray.Create;
  try
    PreviousIDs.Sorted := true;
    for I := 0 to High(Tracks) do
      PreviousIDs.Add(Tracks[I].Path, Tracks[I].ID);
    SetLength(Tracks, Songs.SongList.Count);
    for I := 0 to High(Tracks) do
    begin
      Song := TSong(Songs.SongList[I]);
      Tracks[I].Song := Song;
      Tracks[I].Path := Song.Path.Append(Song.FileName).ToUTF8;
      if PreviousIDs.Find(Tracks[I].Path, Match) then
        Tracks[I].ID := PreviousIDs.Data[Match]
      else
        Tracks[I].ID := NewID;
      if Tracks[I].ID = '-' then
      begin
        SetLength(Tracks, 0);
        Exit;
      end;
      Item := TJSONObject.Create;
      Projection.Add(Item);
      Item.Add('id', Tracks[I].ID);
      Item.Add('title', Song.Title);
      Item.Add('artist', Song.Artist);
      Item.Add('edition', Song.Edition);
      Item.Add('language', Song.Language);
      Item.Add('genre', Song.Genre);
      Item.Add('creator', Song.Creator);
      Item.Add('year', Song.Year);
      Item.Add('duet', Song.isDuet);
    end;
    CatalogPayload := Projection.AsJSON;
    if Length(CatalogPayload) > MaxCatalogBytes then
    begin
      CatalogPayload := '';
      SetLength(Tracks, 0);
      Exit;
    end;
    State.Second := Revision;
  finally
    Projection.Free;
    PreviousIDs.Free;
  end;
end;

procedure LocalReload;
var I, J: integer;
begin
  if not Enabled then Exit;
  if RealCatalog then
  begin
    BuildCatalog;
    Exit;
  end;
  SetLength(Tracks, 2);
  State.First := '-';
  State.Second := '-';
  Tracks[0].Path := '';
  Tracks[1].Path := '';
  // Only the two fixtures. Catalog pointers and paths never cross the wire.
  if (Songs.SongList.Count <> 2) or (Length(CatSongs.Song) <> 2) then Exit;
  for I := 0 to 1 do
  begin
    if CatSongs.Song[I].Main then Exit;
    if CatSongs.Song[I].FileName.ToUTF8 = 'a.txt' then J := 0
    else if CatSongs.Song[I].FileName.ToUTF8 = 'b.txt' then J := 1
    else Exit;
    Tracks[J].Path := SongKey(I);
    Tracks[J].ID := NewID;
    if Tracks[J].ID = '-' then Exit;
  end;
  if (Tracks[0].Path = '') or (Tracks[1].Path = '') then Exit;
  State.First := Tracks[0].ID;
  State.Second := Tracks[1].ID;
end;

procedure LocalOpen;
begin
  Enabled := OpenWire;
  if not Enabled then Exit;
  RealCatalog := GetEnvironmentVariable('KARAFLOW_CATALOG') = '1';
  LobbyOpen;
  State.Cause := '-';
  State.Song := '-';
  Randomize;
  LocalReload;
end;

procedure LocalClose;
begin
  Enabled := false;
  LobbyClose;
  CloseWire;
end;

function Unobstructed: boolean;
begin
  Result := not Assigned(Display.NextScreen) and not Assigned(Display.NextScreenWithCheck)
    and not Display.CheckOK
    and not ScreenPopupError.Visible and not ScreenPopupInfo.Visible
    and not ScreenPopupCheck.Visible and not ScreenPopupHelp.Visible
    and not ScreenPopupInsertUser.Visible and not ScreenPopupSendScore.Visible
    and not ScreenPopupScoreDownload.Visible;
end;

function Ready: boolean;
begin
  Result := ((Display.CurrentScreen = @ScreenSong) or InLobby) and Unobstructed
    and (ScreenSing <> nil) and (PlayersPlay = 2)
    and (Screens = 1) and (Ini.OnSongClick = 0) and (Ini.Tabs = 0)
    and (ScreenSong.Mode = smNormal) and ScreenSong.CanReloadSongs
    and (PlaylistMan.CurPlayList = -1) and (CatSongs.CatNumShow <> -2)
    and not ScreenSongMenu.Visible and not ScreenSongJumpto.Visible
    and (State.First <> '-') and (not RealCatalog or (Length(Tracks) > 0));
end;

function AtResults: boolean;
begin
  Result := (ResultRun > 0) and (State.Run = 0) and Unobstructed
    and ((Display.CurrentScreen = @ScreenScore) or (Display.CurrentScreen = @ScreenHighScores));
end;

procedure ReturnToSelector(Run: integer);
begin
  Reply.Code := 'not-ready';
  Reply.Run := 0;
  if (Run <> ResultRun) or (Run <> State.LastRun) or (State.Cause <> 'natural') then Exit;
  if AtResults then
  begin
    Display.CurrentScreen^.FadeTo(@ScreenSong);
    State.Phase := 'transition';
  end
  else if not Ready then Exit;
  Reply.Code := 'returned';
  Reply.Run := Run;
end;

procedure Start(const Command: TCommand);
var I, Target, VariantIndex: integer;
begin
  Reply.Run := 0;
  for I := 1 to Count do
    if History[I].Request = Command.Request then
    begin
      if History[I].Song <> Command.Song then Reply.Code := 'conflict'
      else
      begin
        Reply.Code := 'accepted';
        Reply.Run := I;
      end;
      Exit;
    end;
  Reply.Code := 'busy';
  if State.Run <> 0 then Exit;
  Reply.Code := 'not-ready';
  if not Ready then Exit;
  Reply.Code := 'limit';
  if Count = High(History) then Exit;
  Reply.Code := 'invalid-id';
  if Command.Song = '-' then Exit;
  VariantIndex := -1;
  for I := 0 to High(Tracks) do
    if Tracks[I].ID = Command.Song then
    begin
      VariantIndex := I;
      Break;
    end;
  if VariantIndex < 0 then Exit;
  Target := -1;
  for I := 0 to High(CatSongs.Song) do
    if not CatSongs.Song[I].Main and
       ((RealCatalog and (CatSongs.Song[I] = Tracks[VariantIndex].Song)) or
        (not RealCatalog and CatSongs.Song[I].Visible and
         (SongKey(I) = Tracks[VariantIndex].Path))) then
    begin
      Target := I;
      Break;
    end;
  if Target < 0 then Exit;
  ScreenSong.SelectSong(Target);
  Reply.Code := 'selection-failed';
  if (ScreenSong.Interaction <> Target) or not CatSongs.Song[Target].Visible or
     (RealCatalog and (CatSongs.Song[Target] <> Tracks[VariantIndex].Song)) or
     (not RealCatalog and (SongKey(Target) <> Tracks[VariantIndex].Path)) then Exit;
  ResultRun := 0;
  Inc(Count);
  History[Count] := Command;
  State.Run := Count;
  State.Song := Command.Song;
  State.Phase := 'loading';
  State.PositionMS := 0;
  Started := false;
  Reply.Code := 'accepted';
  Reply.Run := Count;
  StopLobbyMusic;
  ScreenSong.StopVideoPreview;
  ScreenSong.StartSong; // also stops audio preview
end;

procedure LocalPlaying;
begin
  ResultRun := 0;
  if State.Run = 0 then Exit;
  InitialPosition := Round(AudioPlayback.Position * 1000);
  Started := true;
end;

procedure LocalEnd(const Reason: ShortString);
begin
  // Only the main thread can consume the active run. First cause wins.
  if State.Run = 0 then Exit;
  if Reason = 'natural' then ResultRun := State.Run
  else ResultRun := 0;
  State.Cause := Reason;
  State.LastRun := State.Run;
  State.Run := 0;
  State.Song := '-';
  State.PositionMS := 0;
  Started := false;
end;

procedure ControlRun(Run: integer; const Action: TKey);
begin
  Reply.Run := 0;
  if State.LastRun = Run then
  begin
    if State.Cause = Action then
    begin
      Reply.Code := 'stopped';
      Reply.Run := Run;
    end
    else Reply.Code := 'stale-run';
    Exit;
  end;
  Reply.Code := 'stale-run';
  if State.Run <> Run then Exit;
  Reply.Code := 'stop-blocked';
  if not Started or not Unobstructed or (Display.CurrentScreen <> @ScreenSing) or
     ScreenSing.FadeOut then Exit;

  if (Action = 'pause') or (Action = 'resume') then
  begin
    if (State.Phase <> 'playing') and (State.Phase <> 'paused') and (State.Phase <> 'resuming') then Exit;
    if Action = 'pause' then
    begin
      if not ScreenSing.Paused then ScreenSing.Pause
      else ScreenSing.CancelResumeCountdown;
    end
    else if ScreenSing.Paused and not ScreenSing.ResumeCountdownActive then
      ScreenSing.StartResumeCountdown;
    if ScreenSing.ResumeCountdownActive then State.Phase := 'resuming'
    else if ScreenSing.Paused then State.Phase := 'paused'
    else State.Phase := 'playing';
    Reply.Code := State.Phase;
    Reply.Run := Run;
    Exit;
  end;
  LocalEnd(Action);
  ScreenSing.Finish;
  Reply.Code := 'stopped';
  Reply.Run := Run;
end;

procedure Navigate(const Action: TKey);
begin
  Reply.Run := 0;
  Reply.Code := 'not-ready';
  if (State.Run <> 0) or not Unobstructed or (ScreenSong.Mode <> smNormal) then Exit;
  if Action = 'setup' then
  begin
    if Display.CurrentScreen = @ScreenMain then
    begin
      if Songs.SongList.Count = 0 then Exit;
      Ini.Players := 1; // USDX's index for two players
      PlayersPlay := 2;
      ScreenName.Goto_SingScreen := false;
      Display.CurrentScreen^.FadeTo(@ScreenName);
    end
    else if Display.CurrentScreen <> @ScreenName then Exit;
  end
  else if Action = 'confirm' then
  begin
    if Display.CurrentScreen = @ScreenName then ScreenName.ConfirmLocalPlayers
    else if not Ready then Exit;
  end
  else if Action = 'lobby' then
  begin
    if not Ready or not LobbyEnabled then Exit;
    if not InLobby then ShowLobby(false);
  end
  else Exit;
  Reply.Code := 'navigated';
end;

procedure QueueCatalogReload;
begin
  Reply.Run := 0;
  Reply.Code := 'not-ready';
  if not RealCatalog or (State.Run <> 0) or not Unobstructed then Exit;
  if not ((Display.CurrentScreen = @ScreenMain) or
    ((InLobby or (Display.CurrentScreen = @ScreenSong)) and
    ScreenSong.CanReloadSongs and not ScreenSongMenu.Visible and
    not ScreenSongJumpto.Visible)) then Exit;
  RequestSongReload;
  Reply.Code := 'reload-queued';
end;

procedure LocalTick;
var Command: TCommand;
begin
  if not Enabled then Exit;
  if State.Run = 0 then
  begin
    if Ready then
    begin
      if InLobby then State.Phase := 'lobby'
      else State.Phase := 'ready';
    end
    else if AtResults then State.Phase := 'results'
    else if Unobstructed and (Display.CurrentScreen = @ScreenMain) then State.Phase := 'home'
    else if Unobstructed and (Display.CurrentScreen = @ScreenName) and (ScreenSong.Mode = smNormal) then
      State.Phase := 'players'
    else if (ResultRun > 0) and
      ((Display.NextScreen = @ScreenScore) or (Display.NextScreen = @ScreenHighScores) or
       (Display.NextScreen = @ScreenSong)) then State.Phase := 'transition'
    else State.Phase := 'unavailable';
  end
  else if Started then
  begin
    if Display.CurrentScreen = @ScreenSing then ScreenSing.UpdateResumeCountdown;
    if ScreenSing.ResumeCountdownActive then State.Phase := 'resuming'
    else if ScreenSing.Paused then State.Phase := 'paused'
    else
    begin
      State.PositionMS := Round(AudioPlayback.Position * 1000);
      if State.PositionMS > InitialPosition then State.Phase := 'playing'
      else State.Phase := 'loading';
    end;
  end;
  if TakeCommand(Command) then
  begin
    if Command.Navigation = 'reload' then QueueCatalogReload
    else if Command.Navigation <> '' then Navigate(Command.Navigation)
    else if Command.StopRun > 0 then ControlRun(Command.StopRun, Command.StopCause)
    else if Command.ReturnRun > 0 then ReturnToSelector(Command.ReturnRun)
    else Start(Command);
  end;
  LobbyAfterResults(Unobstructed and (ScreenSong.Mode = smNormal) and
    ((Display.CurrentScreen = @ScreenScore) or (Display.CurrentScreen = @ScreenHighScores)));
  Publish(State, Reply, CatalogPayload);
end;
end.
