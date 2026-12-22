{ SPDX-License-Identifier: GPL-2.0-or-later }
unit ULocalWire;

{$mode delphi}{$H+}
interface

const
  MaxCatalogBytes = 8 * 1024 * 1024;
  MaxCatalogSongs = 8192;

type
  TKey = string[48];
  TCommand = record
    Request, Song: TKey;
    ReturnRun, StopRun: integer;
    StopCause, Navigation: TKey;
  end;
  TReply = record
    Code: TKey;
    Run: integer;
  end;
  TSnapshot = record
    Phase, Cause, Song, First, Second: TKey;
    Run, LastRun: integer;
    PositionMS: int64;
  end;

function OpenWire: boolean;
procedure CloseWire;
function TakeCommand(out Command: TCommand): boolean;
procedure Publish(const State: TSnapshot; const Reply: TReply; const Catalog: RawByteString);

implementation

uses Classes, SysUtils, BaseUnix, Sockets;

type
  TWorker = class(TThread)
    Listener: cint;
    Secret: string;
    procedure Serve(FD: cint);
    procedure Execute; override;
  end;

var
  Worker: TWorker;
  Lock: TRTLCriticalSection;
  Snapshot: TSnapshot;
  CatalogSnapshot: RawByteString;
  Inbox: TCommand;
  Outbox: TReply;
  Slot: (empty, pending, taken, answered);

// No dynamic data, socket operations or waiting on the main thread.
function TakeCommand(out Command: TCommand): boolean;
begin
  Result := false;
  if TryEnterCriticalSection(Lock) = 0 then Exit;
  if Slot = pending then
  begin
    Command := Inbox;
    Slot := taken;
    Result := true;
  end;
  LeaveCriticalSection(Lock);
end;

procedure Publish(const State: TSnapshot; const Reply: TReply; const Catalog: RawByteString);
begin
  if TryEnterCriticalSection(Lock) = 0 then Exit;
  if (State.First = 'catalog') and (State.Second <> Snapshot.Second) then
    CatalogSnapshot := Catalog;
  Snapshot := State;
  if Slot = taken then
  begin
    Outbox := Reply;
    Slot := answered;
  end;
  LeaveCriticalSection(Lock);
end;

function ValidKey(const S: string): boolean;
var I: integer;
begin
  Result := false;
  if (Length(S) < 1) or (Length(S) > 48) then Exit;
  for I := 1 to Length(S) do
    if not (S[I] in ['a'..'z','A'..'Z','0'..'9','-','_']) then Exit;
  Result := true;
end;

function NonBlocking(FD: cint): boolean;
begin
  Result := fpFcntl(FD, F_SETFL, fpFcntl(FD, F_GETFL, 0) or O_NONBLOCK) = 0;
end;

procedure TWorker.Serve(FD: cint);
const
  MaxLine = 160;
  NoSigPipe = $1022; // Darwin SO_NOSIGPIPE
var
  Auth, Waiting: boolean;
  Deadline: QWord;
  Input, Line, Req, ID, StopCause, Navigation: string;
  Output, Payload: RawByteString;
  S: TSnapshot;
  Reply: TReply;
  LastSeen, N, I, Enabled, Offset, ReturnRun, StopRun: integer;
  Buffer: array[0..255] of byte;

  procedure ReadSnapshot;
  begin
    EnterCriticalSection(Lock);
    S := Snapshot;
    LeaveCriticalSection(Lock);
  end;

begin
  Enabled := 1;
  if not NonBlocking(FD) or
    (fpSetSockOpt(FD, SOL_SOCKET, NoSigPipe, @Enabled, SizeOf(Enabled)) <> 0) then Exit;
  Auth := false;
  Waiting := false;
  LastSeen := 0;
  Input := '';
  Output := '';
  Offset := 1;
  Deadline := GetTickCount64 + 3000;
  while not Terminated do
  begin
    if (not Auth or (Output <> '') or (Input <> '')) and (GetTickCount64 > Deadline) then Exit;
    if Output <> '' then
    begin
      N := fpSend(FD, @Output[Offset], Length(Output) - Offset + 1, 0);
      if N > 0 then
      begin
        Inc(Offset, N);
        if Offset > Length(Output) then
        begin
          Output := '';
          Offset := 1;
        end;
      end
      else if (N = 0) or (fpgeterrno <> ESysEAGAIN) then Exit
      else Sleep(5);
      Continue;
    end;
    if Waiting then
    begin
      EnterCriticalSection(Lock);
      if Slot = answered then
      begin
        Reply := Outbox;
        Slot := empty;
        Waiting := false;
      end;
      LeaveCriticalSection(Lock);
      if Waiting then Sleep(4)
      else Output := Reply.Code + ' ' + IntToStr(Reply.Run) + #10;
      Continue;
    end;
    ReadSnapshot;
    if Auth and (S.LastRun > LastSeen) then
    begin
      LastSeen := S.LastRun;
      Output := 'ended ' + IntToStr(LastSeen) + ' ' + S.Cause + #10;
      Deadline := GetTickCount64 + 3000;
      Continue;
    end;
    I := Pos(#10, Input);
    if I = 0 then
    begin
      if Length(Input) > MaxLine then Exit;
      N := fpRecv(FD, @Buffer[0], SizeOf(Buffer), 0);
      if N > 0 then
      begin
        if Input = '' then Deadline := GetTickCount64 + 3000;
        SetString(Line, PAnsiChar(@Buffer[0]), N);
        Input := Input + Line;
      end
      else if (N = 0) or (fpgeterrno <> ESysEAGAIN) then Exit
      else Sleep(5);
      Continue;
    end;
    if I > MaxLine + 1 then Exit;
    Line := Copy(Input, 1, I-1);
    Delete(Input, 1, I);
    Deadline := GetTickCount64 + 3000;
    if not Auth then
    begin
      if Line <> 'auth ' + Secret then Exit;
      Auth := true;
      LastSeen := S.LastRun; // reconnects recover via status, never replay a close
      Output := 'ok 1' + #10;
    end
    else if Line = 'status' then
      Output := Format('state %s %d %s %d %d %s %s %s'#10,
        [S.Phase, S.Run, S.Song, S.PositionMS, S.LastRun, S.Cause, S.First, S.Second])
    else if Copy(Line, 1, 8) = 'catalog ' then
    begin
      ID := Copy(Line, 9, MaxLine);
      Payload := '';
      EnterCriticalSection(Lock);
      if (Snapshot.First = 'catalog') and (Snapshot.Second <> '-') and
         (ID = Snapshot.Second) then Payload := CatalogSnapshot;
      LeaveCriticalSection(Lock);
      if Payload = '' then Output := 'stale-catalog 0'#10
      else Output := 'catalog ' + ID + ' ' + IntToStr(Length(Payload)) + #10 + Payload;
      Payload := '';
    end
    else if (Copy(Line, 1, 6) = 'start ') or (Copy(Line, 1, 7) = 'return ') or
            (Copy(Line, 1, 5) = 'skip ') or (Copy(Line, 1, 7) = 'cancel ') or
            (Copy(Line, 1, 6) = 'pause ') or (Copy(Line, 1, 7) = 'resume ') or
            (Line = 'setup') or (Line = 'confirm') or (Line = 'lobby') or (Line = 'reload') then
    begin
      ReturnRun := 0;
      StopRun := 0;
      StopCause := '';
      Navigation := '';
      Req := '';
      ID := '';
      if (Line = 'setup') or (Line = 'confirm') or (Line = 'lobby') or (Line = 'reload') then
        Navigation := Line
      else if Copy(Line, 1, 7) = 'return ' then
      begin
        ReturnRun := StrToIntDef(Copy(Line, 8, MaxLine), 0);
        if ReturnRun <= 0 then Exit;
      end
      else if Copy(Line, 1, 6) <> 'start ' then
      begin
        I := Pos(' ', Line);
        StopCause := Copy(Line, 1, I-1);
        if StopCause = 'skip' then StopCause := 'skipped'
        else if StopCause = 'cancel' then StopCause := 'cancelled';
        StopRun := StrToIntDef(Copy(Line, I+1, MaxLine), 0);
        if StopRun <= 0 then Exit;
      end
      else
      begin
        Delete(Line, 1, 6);
        I := Pos(' ', Line);
        if I = 0 then Exit;
        Req := Copy(Line, 1, I-1);
        ID := Copy(Line, I+1, MaxLine);
        if not ValidKey(Req) or not ValidKey(ID) then Exit;
      end;
      EnterCriticalSection(Lock);
      if Slot = empty then
      begin
        Inbox.Request := Req;
        Inbox.Song := ID;
        Inbox.ReturnRun := ReturnRun;
        Inbox.StopRun := StopRun;
        Inbox.StopCause := StopCause;
        Inbox.Navigation := Navigation;
        Slot := pending;
        Waiting := true;
      end;
      LeaveCriticalSection(Lock);
      if not Waiting then Output := 'busy 0'#10;
    end
    else Output := 'invalid 0'#10;
  end;
end;

procedure TWorker.Execute;
var FD: cint;
begin
  while not Terminated do
  begin
    FD := fpAccept(Listener, nil, nil);
    if FD < 0 then
    begin
      Sleep(10);
      Continue;
    end;
    try
      Serve(FD);
    finally
      fpClose(FD);
    end;
  end;
end;

function OpenWire: boolean;
var
  FD: cint;
  Address: TInetSockAddr;
  Len: TSockLen;
  Token: string;
begin
  Result := false;
  FD := StrToIntDef(GetEnvironmentVariable('KARAFLOW_FD'), -1);
  Token := GetEnvironmentVariable('KARAFLOW_TOKEN');
  if (FD < 3) or (Length(Token) <> 64) then Exit;
  Len := SizeOf(Address);
  if (fpGetSockName(FD, @Address, @Len) <> 0) or (Address.sin_family <> AF_INET)
    or (NetAddrToStr(Address.sin_addr) <> '127.0.0.1') or not NonBlocking(FD) then Exit;
  InitCriticalSection(Lock);
  Snapshot.Phase := 'loading';
  Snapshot.Song := '-';
  Snapshot.Cause := '-';
  Snapshot.First := '-';
  Snapshot.Second := '-';
  Worker := TWorker.Create(true);
  Worker.Listener := FD;
  Worker.Secret := Token;
  Worker.Start;
  Result := true;
end;

procedure CloseWire;
begin
  if Worker = nil then Exit;
  Worker.Terminate;
  Worker.WaitFor;
  fpClose(Worker.Listener);
  FreeAndNil(Worker);
  DoneCriticalSection(Lock);
end;
end.
