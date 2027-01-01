{ SPDX-License-Identifier: GPL-2.0-or-later }
unit ULocalLook;

{$mode delphi}{$H+}
{$codepage utf8}

interface

type
  TStageColor = record
    R, G, B: single;
  end;

const
  HostMenuIndex = 8;
  StageBase: TStageColor = (R: 0.039; G: 0.059; B: 0.086);
  StageHeader: TStageColor = (R: 0.067; G: 0.094; B: 0.137);
  StageSurface: TStageColor = (R: 0.086; G: 0.125; B: 0.188);
  StageBorder: TStageColor = (R: 0.157; G: 0.216; B: 0.306);
  StageSelected: TStageColor = (R: 0.169; G: 0.106; B: 0.063);
  StageText: TStageColor = (R: 0.961; G: 0.973; B: 0.988);
  StageMuted: TStageColor = (R: 0.620; G: 0.690; B: 0.780);
  StageAccent: TStageColor = (R: 1.000; G: 0.541; B: 0.122);
  StageSecondary: TStageColor = (R: 0.122; G: 0.831; B: 1.000);
  StageLaneHeight = 133;
  StageChartLeft = 36;
  StageChartRight = 764;
  StageChartSpacing = 10;
  StageLyricX = 58;
  StageLyricWidth = 684;
  StageLyricsHeight = 98;
  StageLyricsY = 600 - StageLyricsHeight;
  StageDuetHeight = 66;
  StageDuetLyricsY = 600 - 2 * StageDuetHeight;

  StageInk: TStageColor = (R: 0.090; G: 0.047; B: 0.016);

function LocalLookEnabled: boolean;
function LocalIsSpanish: boolean;
function LocalText(const Spanish, English: UTF8String): UTF8String;
function LocalPerformanceLook: boolean;
function LocalSelectorLook: boolean;
function StageSelectorKeyAt(X, Y: integer): cardinal;
procedure DrawLocalSelector(const Detail: UTF8String; HasSongs: boolean);
procedure DrawLocalSongSearch;
function StageLaneY(Index: integer): integer;
function StagePlayerAccent(Index: integer): TStageColor;
procedure DrawLocalSongBar(const Title, Artist, Clock: UTF8String; Progress: real);
procedure DrawLocalPerformanceBar(const Title, Artist, Clock: UTF8String; Progress: real);
procedure DrawLocalChartGuides(Top: integer);
procedure DrawLocalPlayerBadges(Index: integer; const Name: UTF8String; Score: integer; ShowScore: boolean);
procedure DrawLocalLyricsArea(Duet: boolean);
procedure DrawLocalCountdownBar(X, Y, W, H: single; RemainingMS, TotalMS: integer);
procedure DrawLocalNowPlayingBar(Playing: boolean; const Title, Artist: UTF8String);
procedure DrawLocalResumeCountdown(RemainingMS, TotalMS: integer);
function ScoreRatingIndex(Score: integer): integer;
function ScoreRatingText(Rating: integer): UTF8String;
procedure DrawLocalResults(const Title, Artist: UTF8String; Progress: single);
procedure StageFill(X, Y, W, H: single; const Color: TStageColor);
procedure StageRoundedFill(X, Y, W, H, Radius: single; const Color: TStageColor; Opacity: single = 1);
procedure StageCard(X, Y, W, H: single; const Fill, Border: TStageColor);
procedure StageGlassCard(X, Y, W, H: single; const Fill, Border: TStageColor;
                         FillAlpha, BorderAlpha: single);
procedure DrawStageLogo(X, Y, W, H: single);
procedure DrawHomeBackdrop;
procedure StageLabel(X, Y, Width, Size: single; const Value: UTF8String;
                     const Color: TStageColor; Bold: boolean = false);
procedure StageBackdrop(const Section: UTF8String);
procedure DrawLocalHome(Selected: integer);
function LocalHomeAt(X, Y: real): integer;
procedure RequestHostPanel;
procedure DrawLocalPopupCheck(const Message, YesLabel, NoLabel: UTF8String; Selected: integer);
function LocalPopupCheckAt(X, Y: real): integer;
function LocalPopupCheckMessage(const Key, Fallback: UTF8String): UTF8String;
function LocalPopupYesLabel: UTF8String;
function LocalPopupNoLabel: UTF8String;
procedure DrawLocalStatMain(TotalSongs, SungSongs, VidSongs, Players: integer;
  const TopSong, TopArtist, BestSinger: UTF8String; BestAvg: integer;
  const RecordHolder: UTF8String; RecordScore: integer; Selected: integer);
function LocalStatMainAt(X, Y: real): integer;
procedure DrawLocalStatDetail(StatType: integer; Reversed: boolean; Page, TotalPages: integer;
  const Lines: array of UTF8String; Selected: integer);
function LocalStatDetailAt(X, Y: real): integer;
procedure DrawLocalOptions(const DescIDs: array of integer; Selected: integer);
function LocalOptionsAt(Count: integer; X, Y: real): integer;
procedure DrawLocalAbout(ShowCredits: boolean; const CreditsText: UTF8String; Selected: integer);
function LocalAboutAt(X, Y: real): integer;
procedure DrawLocalOptionHeader(const Title, Subtitle, Hint: UTF8String);
procedure DrawLocalOptionSlide(LabelX, BoxX, Y, BoxW, H: single;
  const LabelText, ValueText: UTF8String; Selected, HasPrev, HasNext: boolean);
procedure DrawLocalOptionButton(X, Y, W, H: single; const Caption: UTF8String; Selected: boolean);
procedure DrawLocalEdit(Selected: integer);
function LocalEditAt(X, Y: real): integer;

implementation

uses
  Math, SDL2, SysUtils, UCommon, UGraphic, UIni, ULanguage, UNote, UParty, URenderer, UScreenSong,
  ULocalLobby, UPathUtils, USong, UText, UThemes, UUnicodeUtils;

function LocalLookEnabled: boolean;
begin
  Result := (Screens = 1) and (GetEnvironmentVariable('KARAFLOW_LOBBY_DIR') <> '');
end;

function LocalIsSpanish: boolean;
begin
  Result := (Ini.Language >= 0) and (Ini.Language < Length(ILanguage)) and
    SameText(ILanguage[Ini.Language], 'Spanish');
end;

function LocalText(const Spanish, English: UTF8String): UTF8String;
begin
  if LocalIsSpanish then Result := Spanish else Result := English;
end;

function LocalPerformanceLook: boolean;
begin
  Result := LocalLookEnabled and (PlayersPlay in [1, 2]) and
    (ScreenSong.Mode = smNormal) and not Party.bPartyGame;
end;

function LocalSelectorLook: boolean;
begin
  Result := LocalLookEnabled and (ScreenSong.Mode = smNormal) and
    not Party.bPartyGame and (ITheme[Ini.Theme] = 'Modern');
end;

const
  SelectorControlX = 404;
  SelectorControlY = 548;
  SelectorControlWidth = 112;
  SelectorControlHeight = 33;
  SelectorControlStep = 124;
  SelectorKeys: array[0..2] of cardinal = (SDLK_J, SDLK_M, SDLK_P);

function StageSelectorKeyAt(X, Y: integer): cardinal;
var I, Left: integer;
begin
  Result := 0;
  if (Y < SelectorControlY) or (Y >= SelectorControlY + SelectorControlHeight) then Exit;
  for I := 0 to High(SelectorKeys) do
  begin
    Left := SelectorControlX + I * SelectorControlStep;
    if (X >= Left) and (X < Left + SelectorControlWidth) then Exit(SelectorKeys[I]);
  end;
end;

function StageLaneY(Index: integer): integer;
begin
  if PlayersPlay = 1 then Exit(210);
  Result := 101 + Index * 168;
end;

function StagePlayerAccent(Index: integer): TStageColor;
var Color: TRGB;
begin
  Color := GetPlayerColor(Ini.SingColor[Index]);
  // Keep the pitch lane hue visible on the dark surface.
  Result.R := 0.48 + 0.52 * Color.R;
  Result.G := 0.48 + 0.52 * Color.G;
  Result.B := 0.48 + 0.52 * Color.B;
end;

procedure StageFill(X, Y, W, H: single; const Color: TStageColor);
begin
  Renderer.DrawQuad(X, Y, 0, W, H, Color.R, Color.G, Color.B, 1);
end;

procedure DrawRoundedBand(X, Y, W, H, Radius, Top, Bottom: single;
                          const Color: TStageColor; Opacity: single);
const CornerSteps = 8;
var I, Used: integer;
    LastY, Offset: single;
    Mesh: TTriangleList;

  function Inset(Row: single): single;
  var Distance: single;
  begin
    Distance := Max(Radius - Row, Row - (H - Radius));
    if Distance <= 0 then Exit(0);
    Result := Radius - Sqrt(Max(0, Sqr(Radius) - Sqr(Distance)));
  end;

  procedure AddTriangle(AX, AY, BX, BY, CX, CY: single);
  begin
    with Mesh[Used] do
    begin
      X1 := AX;
      Y1 := AY;
      X2 := BX;
      Y2 := BY;
      X3 := CX;
      Y3 := CY;
      Z := 0;
      ColR := Color.R;
      ColG := Color.G;
      ColB := Color.B;
      Alpha := Opacity;
    end;
    Inc(Used);
  end;

  procedure Slice(Row: single);
  var UpperInset, LowerInset: single;
  begin
    Row := Min(Row, Bottom);
    if Row <= LastY then Exit;
    UpperInset := Inset(LastY);
    LowerInset := Inset(Row);
    AddTriangle(X + UpperInset, Y + LastY, X + W - UpperInset, Y + LastY,
      X + W - LowerInset, Y + Row);
    AddTriangle(X + UpperInset, Y + LastY, X + W - LowerInset, Y + Row,
      X + LowerInset, Y + Row);
    LastY := Row;
  end;

begin
  if (W <= 0) or (H <= 0) or (Opacity <= 0) then Exit;
  Top := EnsureRange(Top, 0, H);
  Bottom := EnsureRange(Bottom, Top, H);
  if Bottom <= Top then Exit;
  Radius := EnsureRange(Radius, 0, Min(W, H) / 2);
  if Radius < 0.5 then
  begin
    Renderer.DrawQuad(X, Y + Top, 0, W, Bottom - Top, Color.R, Color.G, Color.B, Opacity);
    Exit;
  end;

  SetLength(Mesh, 4 * CornerSteps + 4);
  Used := 0;
  LastY := Top;
  for I := 1 to CornerSteps do
  begin
    Offset := Radius * (1 - Cos(I * Pi / (2 * CornerSteps)));
    Slice(Offset);
  end;
  for I := CornerSteps downto 0 do
  begin
    Offset := Radius * (1 - Cos(I * Pi / (2 * CornerSteps)));
    Slice(H - Offset);
  end;
  Slice(Bottom);
  // Keep the vertex count aligned with the renderer's four-vertex slots.
  while (Used mod 4) <> 0 do AddTriangle(X, Y, X, Y, X, Y);
  SetLength(Mesh, Used);
  Renderer.DrawTriangles(Mesh);
end;

procedure StageRoundedFill(X, Y, W, H, Radius: single; const Color: TStageColor; Opacity: single);
begin
  DrawRoundedBand(X, Y, W, H, Radius, 0, H, Color, Opacity);
end;

procedure StageCard(X, Y, W, H: single; const Fill, Border: TStageColor);
begin
  StageRoundedFill(X, Y, W, H, 11, Border);
  StageRoundedFill(X + 1, Y + 1, W - 2, H - 2, 10, Fill);
end;

procedure DrawVideoOverlayCard(X, Y, W, H: single; const Fill: TStageColor; Opacity: single);
begin
  StageRoundedFill(X, Y, W, H, 10, Fill, Opacity);
end;

procedure StageLabel(X, Y, Width, Size: single; const Value: UTF8String;
                     const Color: TStageColor; Bold: boolean);
var Line: UTF8String;
begin
  SetFontFamily(0);
  if Bold then SetFontStyle(1) else SetFontStyle(0);
  SetFontSize(Size);
  SetFontItalic(false);
  SetFontReflection(false, 0);
  SetFontColor(Color.R, Color.G, Color.B, 1);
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

procedure DrawStageLogo(X, Y, W, H: single);
var
  Icon: TTexture;
  Ratio, Width, Height: single;
begin
  Ratio := (RenderW / RenderH) * (ScreenH / ScreenW);
  Width := Min(W, H * Ratio);
  Height := Width / Ratio;
  Icon := Renderer.GetTexture(ResourcesPath.Append('icons/ultrastardx-icon.png'),
    TEXTURE_TYPE_TRANSPARENT);
  try
    Icon.X := X + (W - Width) / 2;
    Icon.Y := Y + (H - Height) / 2;
    Icon.W := Width;
    Icon.H := Height;
    Icon.Z := 0;
    Renderer.DrawTexture(Icon);
  finally
    Icon.Free;
  end;
end;

procedure StageBackdrop(const Section: UTF8String);
begin
  Renderer.SetClearColor(StageBase.R, StageBase.G, StageBase.B, 1);
  Renderer.ClearFrameBuffer(CLEAR_COLOR or CLEAR_DEPTH);
  StageFill(0, 0, 800, 81, StageHeader);
  DrawStageLogo(32, 15, 42, 49);
  StageLabel(79, 24, 220, 22, 'KaraFlow', StageText, true);
  StageLabel(558, 31, 206, 16, Section, StageSecondary);
  StageFill(36, 80, 728, 1, StageBorder);
end;

procedure DrawLocalSongBar(const Title, Artist, Clock: UTF8String; Progress: real);
begin
  StageFill(0, 0, 800, 81, StageHeader);
  DrawStageLogo(32, 15, 42, 49);
  StageLabel(82, 8, 565, 32, Title, StageText, true);
  StageLabel(83, 47, 565, 19, Artist, StageMuted);
  if Clock <> '' then StageLabel(657, 23, 106, 28, Clock, StageText, true);
  StageRoundedFill(36, 79, 728, 2, 1, StageBorder);
  if Progress > 0 then StageRoundedFill(36, 79, 728 * EnsureRange(Progress, 0.0, 1.0), 2, 1, StageAccent);
end;

procedure DrawLocalSelector(const Detail: UTF8String; HasSongs: boolean);
const
  LabelsEs: array[0..2] of UTF8String = ('Buscar', 'Menú', 'Listas');
  LabelsEn: array[0..2] of UTF8String = ('Search', 'Menu', 'Playlists');
  Letters: array[0..2] of UTF8String = ('J', 'M', 'P');
var I, X: integer;
begin
  DrawLocalSongBar(LocalText('Canciones', 'Songs'), Detail, '', 0);
  StageFill(0, 536, 800, 64, StageHeader);
  StageFill(36, 536, 728, 1, StageBorder);
  if not HasSongs then Exit;
  StageLabel(36, 555, 355, 17,
    LocalText('Intro  Elegir     Alt + A–Z  Ir a letra', 'Enter  Select     Alt + A–Z  Jump to letter'),
    StageMuted);
  for I := 0 to High(Letters) do
  begin
    X := SelectorControlX + I * SelectorControlStep;
    StageCard(X, SelectorControlY, SelectorControlWidth, SelectorControlHeight, StageSurface, StageBorder);
    StageLabel(X + 11, SelectorControlY + 6, 16, 16, Letters[I], StageSecondary, true);
    StageLabel(X + 32, SelectorControlY + 6, 76, 17, LocalText(LabelsEs[I], LabelsEn[I]), StageText, true);
  end;
end;

procedure DrawLocalSongSearch;
begin
  StageCard(246, 0, 308, 163, StageHeader, StageBorder);
  StageRoundedFill(258, 3, 284, 2, 1, StageAccent);
  StageCard(253, 80, 294, 39, StageBase, StageBorder);
end;

procedure DrawLocalPerformanceBar(const Title, Artist, Clock: UTF8String; Progress: real);
const
  QrBarHeight = 84;
  QrProgressY = 82;
  QrMaxSize = 74;
var
  ArtistX, Ratio, QrW, QrH, QrX, QrY: single;
  QrTextW, QrTextX, SepX, ClockW, ClockX, InfoW: single;
  QrHeading, QrSub: UTF8String;
  SavedDepth: boolean;
begin
  if HasGuestQr then
  begin
    if (RenderW > 0) and (RenderH > 0) and (ScreenW > 0) and (ScreenH > 0) then
      Ratio := (RenderW / RenderH) * (ScreenH / ScreenW)
    else
      Ratio := 1;
    QrW := Min(QrMaxSize, QrMaxSize * Ratio);
    QrH := QrW / Ratio;
    QrX := 764 - QrW;
    QrY := (QrProgressY - QrH) / 2;

    QrHeading := LocalText('Pide canción', 'Request song');
    QrSub := LocalText('Escanea el QR', 'Scan the QR');
    SetFontFamily(0);
    SetFontItalic(false);
    SetFontReflection(false, 0);
    SetFontStyle(1);
    SetFontSize(15);
    QrTextW := TextWidth(QrHeading);
    SetFontStyle(0);
    SetFontSize(13);
    QrTextW := Min(132.0, Max(QrTextW, TextWidth(QrSub)));
    QrTextX := QrX - 12 - QrTextW;
    SepX := QrTextX - 14;

    ClockW := 0;
    ClockX := SepX;
    if Clock <> '' then
    begin
      SetFontStyle(1);
      SetFontSize(24);
      ClockW := Min(106.0, TextWidth(Clock));
      ClockX := SepX - 16 - ClockW;
      InfoW := Max(120.0, ClockX - 16 - 82);
    end
    else
      InfoW := Max(120.0, SepX - 16 - 82);

    SavedDepth := Renderer.DepthTest;
    Renderer.DepthTest := false;
    try
      Renderer.DrawQuad(0, 0, 0, 800, QrBarHeight, StageHeader.R, StageHeader.G, StageHeader.B, 0.88);
      StageFill(SepX, 14, 1, 54, StageBorder);
      StageRoundedFill(36, QrProgressY, 728, 2, 1, StageBorder);
      if Progress > 0 then
        StageRoundedFill(36, QrProgressY, 728 * EnsureRange(Progress, 0.0, 1.0), 2, 1, StageAccent);
      DrawStageLogo(32, 16, 42, 49);
      DrawGuestQr(QrX, QrY, QrW, QrH);
      if Artist <> '' then
      begin
        StageLabel(82, 10, InfoW, 28, Title, StageText, true);
        StageLabel(83, 47, InfoW, 18, Artist, StageMuted);
      end
      else
        StageLabel(82, 25, InfoW, 28, Title, StageText, true);
      if Clock <> '' then
        StageLabel(ClockX, 26, ClockW + 4, 24, Clock, StageText, true);
      StageLabel(QrTextX, 20, QrTextW + 4, 15, QrHeading, StageText, true);
      StageLabel(QrTextX, 44, QrTextW + 4, 13, QrSub, StageSecondary);
    finally
      Renderer.DepthTest := SavedDepth;
    end;
    Exit;
  end;

  Renderer.DrawQuad(0, 0, 0, 800, 42, StageHeader.R, StageHeader.G, StageHeader.B, 0.88);
  DrawStageLogo(31, 2, 30, 36);
  StageLabel(64, 6, 432, 25, Title, StageText, true);
  ArtistX := 76 + Min(TextWidth(Title), 432);
  StageLabel(ArtistX, 10, 663 - ArtistX, 18, Artist, StageMuted);
  if Clock <> '' then StageLabel(673, 8, 90, 22, Clock, StageText, true);
  StageRoundedFill(36, 40, 728, 2, 1, StageBorder);
  if Progress > 0 then StageRoundedFill(36, 40, 728 * EnsureRange(Progress, 0.0, 1.0), 2, 1, StageAccent);
end;

procedure DrawLocalChartGuides(Top: integer);
var I, Y: integer;
begin
  for I := 0 to 9 do
  begin
    Y := Top + I * StageChartSpacing;
    Renderer.DrawLine(StageChartLeft, Y, StageChartRight, Y, 0, 2,
      StageInk.R, StageInk.G, StageInk.B, 0.37);
    Renderer.DrawLine(StageChartLeft, Y, StageChartRight, Y, 0, 1,
      StageText.R, StageText.G, StageText.B, 0.36);
  end;
end;

function StagePlayerLabel(Index: integer): UTF8String;
begin
  Result := LocalText('JUGADOR ', 'PLAYER ') + IntToStr(Index + 1);
end;

procedure DrawLocalPlayerBadges(Index: integer; const Name: UTF8String; Score: integer; ShowScore: boolean);
var Y, NameWidth: integer;
    Accent: TStageColor;
    Tag: UTF8String;
begin
  Y := StageLaneY(Index);
  Accent := StagePlayerAccent(Index);
  Tag := 'P' + IntToStr(Index + 1);
  DrawVideoOverlayCard(36, Y, 32, 24, StageHeader, 0.86);
  StageLabel(43, Y + 2, 23, 16, Tag, Accent, true);
  if Name <> '' then
  begin
    SetFontFamily(0);
    SetFontStyle(1);
    SetFontSize(16);
    NameWidth := Min(176, Round(TextWidth(Name)) + 15);
    DrawVideoOverlayCard(73, Y, NameWidth, 24, StageHeader, 0.86);
    StageLabel(81, Y + 2, NameWidth - 14, 16, Name, StageText, true);
  end;
  if ShowScore then
  begin
    DrawVideoOverlayCard(664, Y - 4, 100, 31, StageHeader, 0.86);
    StageRoundedFill(669, Y + 1, 3, 21, 1.5, Accent);
    StageLabel(679, Y - 6, 81, 29, IntToStr(Score), Accent, true);
  end;
end;

procedure DrawLocalLyricsArea(Duet: boolean);
const CornerRadius = 11;
var I, Top, Y, Height: integer;
begin
  if Duet then Top := StageDuetLyricsY else Top := StageLyricsY;
  Height := 600 - Top;
  // Extend the shape below the visible area so only its top corners are rounded.
  DrawRoundedBand(0, Top, 800, Height + CornerRadius, CornerRadius, 0, Height, StageBase, 0.96);
  if not Duet then Exit;
  StageFill(36, Top + StageDuetHeight, 728, 1, StageBorder);
  for I := 0 to 1 do
  begin
    Y := Top + I * StageDuetHeight;
    StageRoundedFill(36, Y + 10, 3, StageDuetHeight - 20, 1.5, StagePlayerAccent(I));
    StageLabel(49, Y + 11, 34, 15, 'P' + IntToStr(I + 1), StagePlayerAccent(I), true);
  end;
end;

procedure DrawLocalCountdownBar(X, Y, W, H: single; RemainingMS, TotalMS: integer);
var
  Radius, Progress: single;
  SavedDepth: boolean;
begin
  if (W <= 0) or (H <= 0) then Exit;
  Radius := H / 2;
  Progress := EnsureRange(RemainingMS / Max(1, TotalMS), 0.0, 1.0);
  SavedDepth := Renderer.DepthTest;
  Renderer.DepthTest := false;
  try
    StageRoundedFill(X, Y, W, H, Radius, StageBorder);
    if Progress > 0 then
      StageRoundedFill(X, Y, W * Progress, H, Radius, StageAccent);
  finally
    Renderer.DepthTest := SavedDepth;
  end;
end;

procedure DrawLocalNowPlayingBar(Playing: boolean; const Title, Artist: UTF8String);
const
  BarX = 36;
  BarY = 536;
  BarW = 728;
  BarH = 46;
  RightEdge = BarX + BarW - 18;
var
  Badge, ArtistLine: UTF8String;
  BadgeW, SepX, TrackX, AvailW, RawTitleW, RawArtistW, TitleMaxW, ArtistX: single;
begin
  if Playing then
  begin
    StageCard(BarX, BarY, BarW, BarH, StageSurface, StageSecondary);
    StageRoundedFill(BarX + 7, BarY + 9, 3, BarH - 18, 1.5, StageSecondary);
    Badge := LocalText('SONANDO EN LA SALA', 'NOW PLAYING');
    SetFontFamily(0);
    SetFontStyle(1);
    SetFontSize(13);
    SetFontItalic(false);
    SetFontReflection(false, 0);
    BadgeW := TextWidth(Badge);
    StageLabel(BarX + 18, BarY + 15, BadgeW + 4, 13, Badge, StageSecondary, true);

    SepX := BarX + 18 + BadgeW + 14;
    StageFill(SepX, BarY + 11, 1, BarH - 22, StageBorder);
    TrackX := SepX + 14;
    AvailW := Max(80.0, RightEdge - TrackX);

    SetFontFamily(0);
    SetFontStyle(1);
    SetFontSize(18);
    SetFontItalic(false);
    SetFontReflection(false, 0);
    RawTitleW := TextWidth(Title);

    if Artist <> '' then
    begin
      ArtistLine := UTF8String('· ') + Artist;
      SetFontFamily(0);
      SetFontStyle(0);
      SetFontSize(16);
      SetFontItalic(false);
      SetFontReflection(false, 0);
      RawArtistW := TextWidth(ArtistLine);
      TitleMaxW := Max(AvailW * 0.52, AvailW - Min(RawArtistW + 12, AvailW * 0.44));
      StageLabel(TrackX, BarY + 11, TitleMaxW, 18, Title, StageText, true);
      ArtistX := TrackX + Min(RawTitleW, TitleMaxW) + 12;
      if RightEdge - ArtistX >= 36 then
        StageLabel(ArtistX, BarY + 13, RightEdge - ArtistX, 16, ArtistLine, StageMuted);
    end
    else
      StageLabel(TrackX, BarY + 11, AvailW, 18, Title, StageText, true);
  end
  else
  begin
    StageCard(BarX, BarY, BarW, BarH, StageSurface, StageBorder);
    StageLabel(BarX + 18, BarY + 14, BarW - 36, 15,
      LocalText('El anfitrión dirige la sesión desde su móvil.', 'The host runs the session from their phone.'),
      StageMuted);
  end;
end;

procedure DrawLocalResumeCountdown(RemainingMS, TotalMS: integer);
const
  CardW = 280;
  CardH = 224;
  CardX = (800 - CardW) div 2;
  CardY = (600 - CardH) div 2;
  BarX = CardX + 28;
  BarY = CardY + 174;
  BarW = CardW - 56;
  BarH = 6;
var
  SafeTotal, ClampedMS, Seconds: integer;
  Pulse, DigitSize, Width, DigitY: single;
  Title, Digit, Hint: UTF8String;
  SavedDepth: boolean;
begin
  SafeTotal := Max(1, TotalMS);
  ClampedMS := EnsureRange(RemainingMS, 1, SafeTotal);
  Seconds := (ClampedMS + 999) div 1000;
  Pulse := ((ClampedMS - 1) mod 1000) / 1000.0;

  SavedDepth := Renderer.DepthTest;
  Renderer.DepthTest := false;
  try
    // Draw all translucent geometry before text because PrintText re-enables DepthTest.
    Renderer.DrawQuad(0, 0, 0, 800, 600, StageBase.R, StageBase.G, StageBase.B, 0.56);
    StageGlassCard(CardX, CardY, CardW, CardH, StageHeader, StageBorder, 0.95, 0.92);
    StageRoundedFill(CardX + 24, CardY + 3, CardW - 48, 3, 1.5, StageAccent);
    DrawLocalCountdownBar(BarX, BarY, BarW, BarH, ClampedMS, SafeTotal);

    Title := LocalText('REANUDANDO', 'RESUMING');
    SetFontFamily(0);
    SetFontStyle(1);
    SetFontSize(14);
    SetFontItalic(false);
    SetFontReflection(false, 0);
    Width := TextWidth(Title);
    StageLabel(CardX + (CardW - Width) / 2, CardY + 22, CardW - 32, 14, Title, StageSecondary, true);

    Digit := IntToStr(Seconds);
    DigitSize := 98 + 18 * Sqr(Pulse);
    SetFontFamily(0);
    SetFontStyle(ftBoldHighRes);
    SetFontItalic(false);
    SetFontReflection(false, 0);
    SetFontSize(DigitSize);
    SetFontColor(StageAccent.R, StageAccent.G, StageAccent.B, 1);
    Width := TextWidth(Digit);
    DigitY := (CardY + 105) - DigitSize * 0.56;
    SetFontPos(CardX + (CardW - Width) / 2, DigitY);
    PrintText(Digit);

    Hint := LocalText('Espacio · Pausar', 'Space · Pause');
    SetFontFamily(0);
    SetFontStyle(0);
    SetFontSize(13);
    SetFontItalic(false);
    SetFontReflection(false, 0);
    Width := TextWidth(Hint);
    StageLabel(CardX + (CardW - Width) / 2, CardY + 190, CardW - 32, 13, Hint, StageMuted);
  finally
    Renderer.DepthTest := SavedDepth;
  end;
end;

function ScoreRatingIndex(Score: integer): integer;
begin
  case Score of
    2010..4009: Result := 1;
    4010..5009: Result := 2;
    5010..6009: Result := 3;
    6010..7509: Result := 4;
    7510..8509: Result := 5;
    8510..9009: Result := 6;
    9010..10000: Result := 7;
  else
    Result := 0;
  end;
end;

function ScoreRatingText(Rating: integer): UTF8String;
const Keys: array[0..7] of string = (
  'SING_SCORE_TONE_DEAF', 'SING_SCORE_AMATEUR', 'SING_SCORE_WANNABE',
  'SING_SCORE_HOPEFUL', 'SING_SCORE_RISING_STAR', 'SING_SCORE_LEAD_SINGER',
  'SING_SCORE_SUPERSTAR', 'SING_SCORE_ULTRASTAR');
begin
  Result := Language.Translate(Keys[Rating]);
end;

procedure DrawLocalResults(const Title, Artist: UTF8String; Progress: single);
const
  LabelsEs: array[0..2] of UTF8String = ('Notas', 'Frases', 'Notas doradas');
  LabelsEn: array[0..2] of UTF8String = ('Notes', 'Line bonus', 'Golden notes');
  BarTop = 218;
  BarBottom = 539;
  BarWidth = 66;
  Gold: TStageColor = (R: 1; G: 0.815; B: 0.373);
var
  I, Part, X, BarX, RowY, Rating, Value, Cumulative, Offset, Height, FillHeight: integer;
  Values: array[0..2] of integer;
  Colors: array[0..2] of TStageColor;
  Accent: TStageColor;
  Badge: TTexture;
  Eased: single;
begin
  StageBackdrop(LocalText('Fin de la canción', 'Song finished'));
  StageLabel(36, 98, 728, 43, LocalText('Marcadores', 'Scores'), StageText, true);
  StageLabel(36, 153, 728, 26, Title, StageText, true);
  StageLabel(37, 185, 727, 18, Artist, StageMuted);

  Eased := 1 - Sqr(1 - EnsureRange(Progress, 0.0, 1.0));
  for I := 0 to PlayersPlay - 1 do
  begin
    if PlayersPlay = 1 then
    begin
      BarX := 433;
      X := 152;
    end
    else
    begin
      BarX := 328 + I * 78;
      X := 36 + I * 484;
    end;

    Accent := StagePlayerAccent(I);
    Colors[0].R := Accent.R * 0.77;
    Colors[0].G := Accent.G * 0.77;
    Colors[0].B := Accent.B * 0.77;
    Colors[1] := Accent;
    Colors[2] := Gold;
    Values[0] := Player[I].ScoreInt;
    Values[1] := Player[I].ScoreLineInt;
    Values[2] := Player[I].ScoreGoldenInt;

    StageCard(BarX, BarTop, BarWidth, BarBottom - BarTop, StageSurface, StageBorder);
    for Part := 1 to 3 do
      StageFill(BarX + 1, BarBottom - Round(Part * (BarBottom - BarTop) / 4),
        BarWidth - 2, 1, StageBorder);
    FillHeight := Round((BarBottom - BarTop - 2) * Eased *
      EnsureRange(Player[I].ScoreTotalInt, 0, 10000) / 10000);
    Cumulative := 0;
    Offset := 0;
    for Part := 0 to High(Values) do
    begin
      Inc(Cumulative, Values[Part]);
      Height := Round((BarBottom - BarTop - 2) * Eased * EnsureRange(Cumulative, 0, 10000) / 10000);
      if Height > Offset then
        DrawRoundedBand(BarX + 1, BarBottom - 1 - FillHeight, BarWidth - 2,
          FillHeight, 10, FillHeight - Height, FillHeight - Offset, Colors[Part], 1);
      Offset := Height;
    end;

    Rating := ScoreRatingIndex(Player[I].ScoreTotalInt);
    Badge := Tex_Score_Ratings[Rating];
    if Assigned(Badge) and not Badge.IsEmpty then
    begin
      Badge.X := X;
      Badge.Y := 223;
      Badge.W := 54;
      Badge.H := 54;
      Renderer.DrawTexture(Badge);
    end;
    StageLabel(X + 64, 234, 178, 14, StagePlayerLabel(I), Accent, true);
    StageLabel(X + 64, 252, 178, 19, ScoreRatingText(Rating), StageText, true);
    StageLabel(X, 287, 244, 30, Player[I].Name, StageText, true);

    for Part := 0 to High(Values) do
    begin
      RowY := 327 + Part * 34;
      StageRoundedFill(X, RowY + 9, 10, 10, 2.5, Colors[Part]);
      StageLabel(X + 18, RowY + 3, 151, 18, LocalText(LabelsEs[Part], LabelsEn[Part]), StageMuted);
      Value := Values[Part];
      StageLabel(X + 178, RowY, 66, 22, IntToStr(Value), StageText, true);
      StageFill(X, RowY + 29, 244, 1, StageBorder);
    end;
    StageLabel(X, 443, 244, 16, 'TOTAL', Accent, true);
    StageLabel(X, 466, 244, 62, IntToStr(Player[I].ScoreTotalInt), StageText, true);
  end;
  StageLabel(36, 559, 420, 16, LocalText('Intro  Continuar', 'Enter  Continue'), StageMuted);
end;

procedure StageGlassCard(X, Y, W, H: single; const Fill, Border: TStageColor;
                         FillAlpha, BorderAlpha: single);
begin
  StageRoundedFill(X, Y, W, H, 11, Border, BorderAlpha);
  StageRoundedFill(X + 1, Y + 1, W - 2, H - 2, 10, Fill, FillAlpha);
end;

procedure DrawHomeBackdrop;
var
  Bg, Mark: TTexture;
  Ratio, Width, Height: single;
begin
  Renderer.SetClearColor(StageBase.R, StageBase.G, StageBase.B, 1);
  Renderer.ClearFrameBuffer(CLEAR_COLOR or CLEAR_DEPTH);
  Bg := Renderer.GetTexture(ResourcesPath.Append('icons/karaflow-home-bg.jpg'),
    TEXTURE_TYPE_PLAIN);
  try
    Bg.X := 0;
    Bg.Y := 0;
    Bg.W := 800;
    Bg.H := 600;
    Bg.Z := 0;
    Bg.Alpha := 1;
    Renderer.DrawTexture(Bg);
  finally
    Bg.Free;
  end;
  Ratio := (RenderW / RenderH) * (ScreenH / ScreenW);
  Height := 470;
  Width := Height * Ratio;
  Mark := Renderer.GetTexture(ResourcesPath.Append('icons/karaflow-home-mark.png'),
    TEXTURE_TYPE_TRANSPARENT);
  try
    Mark.X := (800 - Width) / 2;
    Mark.Y := (600 - Height) / 2;
    Mark.W := Width;
    Mark.H := Height;
    Mark.Z := 0;
    Mark.Alpha := 0.22;
    Renderer.DrawTexture(Mark);
  finally
    Mark.Free;
  end;
end;

procedure RequestHostPanel;
var
  DirectoryName: string;
  Handle: THandle;
begin
  DirectoryName := GetEnvironmentVariable('KARAFLOW_LOBBY_DIR');
  if DirectoryName = '' then Exit;
  Handle := FileCreate(IncludeTrailingPathDelimiter(DirectoryName) + 'open-host-panel');
  if Handle <> THandle(-1) then FileClose(Handle);
end;

procedure HomeRect(Index: integer; out X, Y, W, H: integer);
begin
  case Index of
    0:
    begin
      X := 36;
      Y := 140;
      W := 428;
      H := 268;
    end;
    1:
    begin
      X := 482;
      Y := 140;
      W := 282;
      H := 125;
    end;
    2:
    begin
      X := 482;
      Y := 283;
      W := 282;
      H := 125;
    end;
    HostMenuIndex:
    begin
      X := 482;
      Y := 12;
      W := 282;
      H := 116;
    end;
  else
    W := 136;
    H := 54;
    X := 36 + (Index - 3) * 148;
    Y := 478;
  end;
end;

function LocalHomeAt(X, Y: real): integer;
var I, Left, Top, W, H: integer;
begin
  for I := 0 to HostMenuIndex do
  begin
    HomeRect(I, Left, Top, W, H);
    if (X >= Left) and (X < Left + W) and (Y >= Top) and (Y < Top + H) then Exit(I);
  end;
  Result := -1;
end;

procedure DrawLocalHome(Selected: integer);
const
  NamesEs: array[0..7] of UTF8String = ('Cantar', 'Party', 'Reproductor',
    'Estadísticas', 'Editor', 'Ajustes', 'Acerca de', 'Salir');
  NamesEn: array[0..7] of UTF8String = ('Sing', 'Party', 'Jukebox',
    'Stats', 'Editor', 'Settings', 'About', 'Quit');
  DescriptionsEs: array[0..2] of UTF8String = (
    'Karaoke libre · 1 o 2 micrófonos',
    'Competición por rondas',
    'Reproducir la biblioteca');
  DescriptionsEn: array[0..2] of UTF8String = (
    'Free karaoke · 1 or 2 microphones',
    'Round-based competition',
    'Play through your library');
  QrMaxSize = 104;
var
  I, X, Y, W, H: integer;
  Color: TStageColor;
  Ratio, QrX, QrW, QrH, TextWidth: single;
begin
  DrawHomeBackdrop;

  // Integrated top-left brand (no top bar, no divider)
  StageGlassCard(36, 30, 44, 44, StageHeader, StageBorder, 0.88, 0.75);
  DrawStageLogo(39, 33, 38, 38);
  StageLabel(92, 28, 260, 24, 'KaraFlow', StageText, true);
  StageLabel(92, 56, 260, 15, LocalText('Empieza a cantar', 'Start singing'), StageSecondary, true);

  HomeRect(HostMenuIndex, X, Y, W, H);
  Ratio := (RenderW / RenderH) * (ScreenH / ScreenW);
  QrW := Min(QrMaxSize, QrMaxSize * Ratio);
  QrH := QrW / Ratio;
  QrX := X + W - 8 - QrW;
  TextWidth := QrX - X - 30;
  if Selected = HostMenuIndex then
    StageGlassCard(X, Y, W, H, StageSelected, StageAccent, 0.88, 1.0)
  else
    StageGlassCard(X, Y, W, H, StageHeader, StageBorder, 0.90, 0.75);
  StageLabel(X + 20, 32, TextWidth, 18, LocalText('Menú anfitrión', 'Host menu'), StageText, true);
  if DrawPrivateHostQr(QrX, Y + (H - QrH) / 2, QrW, QrH) then
    StageLabel(X + 20, 60, TextWidth, 14, LocalText('Escanea con tu móvil', 'Scan with your phone'), StageSecondary)
  else
    StageLabel(X + 20, 60, TextWidth, 14, LocalText('QR no disponible', 'QR unavailable'), StageMuted);
  StageLabel(X + 20, 86, TextWidth, 14, LocalText('Abrir en el Mac', 'Open on Mac'), StageAccent, true);

  for I := 0 to High(NamesEs) do
  begin
    HomeRect(I, X, Y, W, H);
    if I = Selected then
    begin
      StageGlassCard(X, Y, W, H, StageSelected, StageAccent, 0.88, 1.0);
      StageRoundedFill(X + 7, Y + 8, 3, H - 16, 1.5, StageAccent);
      Color := StageAccent;
    end
    else
    begin
      StageGlassCard(X, Y, W, H, StageSurface, StageBorder, 0.78, 0.68);
      Color := StageText;
    end;
    if I = 0 then
    begin
      StageLabel(X + 24, Y + 24, W - 44, 14, LocalText('PRINCIPAL', 'FEATURED'), StageSecondary, true);
      StageLabel(X + 24, Y + 52, W - 44, 44, LocalText(NamesEs[I], NamesEn[I]), Color, true);
      StageLabel(X + 24, Y + H - 44, W - 44, 17, LocalText(DescriptionsEs[I], DescriptionsEn[I]), StageMuted);
    end
    else if I < 3 then
    begin
      StageLabel(X + 20, Y + 24, W - 36, 28, LocalText(NamesEs[I], NamesEn[I]), Color, true);
      StageLabel(X + 20, Y + 66, W - 36, 16, LocalText(DescriptionsEs[I], DescriptionsEn[I]), StageMuted);
    end
    else StageLabel(X + 14, Y + 14, W - 26, 16, LocalText(NamesEs[I], NamesEn[I]), Color, true);
  end;
end;

function LocalPopupCheckMessage(const Key, Fallback: UTF8String): UTF8String;
begin
  if (Key = 'MSG_QUIT_USDX') and LocalIsSpanish then Exit('¿Quieres salir de KaraFlow?');
  Result := Fallback;
end;

function LocalPopupYesLabel: UTF8String;
begin
  Result := Language.Translate('SONG_MENU_YES');
end;

function LocalPopupNoLabel: UTF8String;
begin
  Result := Language.Translate('SONG_MENU_NO');
end;

procedure PopupCheckButtonRect(Index: integer; out X, Y, W, H: integer);
begin
  W := 180;
  H := 52;
  Y := 342;
  if Index = 0 then X := 212 else X := 408;
end;

function LocalPopupCheckAt(X, Y: real): integer;
var I, Left, Top, W, H: integer;
begin
  for I := 0 to 1 do
  begin
    PopupCheckButtonRect(I, Left, Top, W, H);
    if (X >= Left) and (X < Left + W) and (Y >= Top) and (Y < Top + H) then Exit(I);
  end;
  Result := -1;
end;

procedure DrawLocalPopupCheck(const Message, YesLabel, NoLabel: UTF8String; Selected: integer);
var
  I, X, Y, W, H: integer;
  Caption: UTF8String;
  Color: TStageColor;
  LabelX: single;
begin
  Renderer.DrawQuad(0, 0, 0, 800, 600, StageBase.R, StageBase.G, StageBase.B, 0.72);
  StageGlassCard(180, 174, 440, 248, StageHeader, StageBorder, 0.96, 0.92);
  StageRoundedFill(204, 177, 392, 3, 1.5, StageSecondary);
  StageLabel(212, 198, 376, 14, LocalText('CONFIRMACIÓN', 'CONFIRMATION'), StageSecondary, true);
  StageLabel(212, 236, 376, 26, Message, StageText, true);

  for I := 0 to 1 do
  begin
    PopupCheckButtonRect(I, X, Y, W, H);
    if I = 0 then Caption := YesLabel else Caption := NoLabel;
    if I = Selected then
    begin
      StageGlassCard(X, Y, W, H, StageSelected, StageAccent, 0.94, 1.0);
      StageRoundedFill(X + 7, Y + 8, 3, H - 16, 1.5, StageAccent);
      Color := StageAccent;
    end
    else
    begin
      StageGlassCard(X, Y, W, H, StageSurface, StageBorder, 0.86, 0.75);
      Color := StageText;
    end;
    SetFontFamily(0);
    SetFontStyle(1);
    SetFontSize(19);
    LabelX := X + Max(16.0, (W - TextWidth(Caption)) / 2);
    StageLabel(LabelX, Y + 13, W - 24, 19, Caption, Color, true);
  end;
end;

procedure DrawAmbientHeader(const Section, Hint: UTF8String);
var
  PillW, PillX: single;
begin
  StageGlassCard(36, 30, 44, 44, StageHeader, StageBorder, 0.88, 0.75);
  DrawStageLogo(39, 33, 38, 38);
  StageLabel(92, 28, 340, 24, 'KaraFlow', StageText, true);
  StageLabel(92, 56, 340, 15, Section, StageSecondary, true);
  if Hint <> '' then
  begin
    SetFontFamily(0);
    SetFontStyle(0);
    SetFontSize(14);
    PillW := Min(320.0, Max(136.0, TextWidth(Hint) + 28));
    PillX := 764 - PillW;
    StageGlassCard(PillX, 36, PillW, 32, StageHeader, StageBorder, 0.76, 0.65);
    StageLabel(PillX + 14, 43, PillW - 28, 14, Hint, StageMuted);
  end;
end;

procedure StageWrappedText(X, Y, Width, Size, LineHeight: single; const Value: UTF8String;
                           const Color: TStageColor; MaxLines: integer);
var
  Rest, WordStr, Line, Candidate: UTF8String;
  SpacePos, LineIdx: integer;
begin
  SetFontFamily(0);
  SetFontStyle(0);
  SetFontSize(Size);
  Rest := Trim(Value);
  Line := '';
  LineIdx := 0;
  while (Rest <> '') and (LineIdx < MaxLines) do
  begin
    SpacePos := Pos(' ', Rest);
    if SpacePos > 0 then
    begin
      WordStr := Copy(Rest, 1, SpacePos - 1);
      Rest := TrimLeft(Copy(Rest, SpacePos + 1, Length(Rest)));
    end
    else
    begin
      WordStr := Rest;
      Rest := '';
    end;
    if WordStr = '' then Continue;
    if Line = '' then Candidate := WordStr else Candidate := Line + ' ' + WordStr;
    if (TextWidth(Candidate) <= Width) or (Line = '') then
      Line := Candidate
    else
    begin
      StageLabel(X, Y + LineIdx * LineHeight, Width, Size, Line, Color);
      Inc(LineIdx);
      Line := WordStr;
    end;
  end;
  if (Line <> '') and (LineIdx < MaxLines) then
  begin
    if (Rest <> '') then Line := Line + UTF8String('…');
    StageLabel(X, Y + LineIdx * LineHeight, Width, Size, Line, Color);
  end;
end;

procedure StatMainButtonRect(Index: integer; out X, Y, W, H: integer);
begin
  X := 502;
  W := 262;
  H := 64;
  if Index < 4 then Y := 118 + Index * 76
  else Y := 458;
end;

function LocalStatMainAt(X, Y: real): integer;
var I, Left, Top, W, H: integer;
begin
  for I := 0 to 4 do
  begin
    StatMainButtonRect(I, Left, Top, W, H);
    if (X >= Left) and (X < Left + W) and (Y >= Top) and (Y < Top + H) then Exit(I);
  end;
  Result := -1;
end;

procedure DrawLocalStatMain(TotalSongs, SungSongs, VidSongs, Players: integer;
  const TopSong, TopArtist, BestSinger: UTF8String; BestAvg: integer;
  const RecordHolder: UTF8String; RecordScore: integer; Selected: integer);
const
  LabelsEs: array[0..4] of UTF8String = (
    'Mejores puntuaciones',
    'Mejores cantantes',
    'Canciones más cantadas',
    'Grupos más cantados',
    'Volver al inicio');
  LabelsEn: array[0..4] of UTF8String = (
    'Best scores',
    'Best singers',
    'Most sung songs',
    'Most sung bands',
    'Back to home');
  SubsEs: array[0..4] of UTF8String = (
    'Ranking de récords',
    'Media por jugador',
    'Favoritas de la sala',
    'Artistas más pedidos',
    'Regresar al menú principal');
  SubsEn: array[0..4] of UTF8String = (
    'Top score records',
    'Average per player',
    'Room favorites',
    'Most requested artists',
    'Return to main menu');
var
  I, X, Y, W, H: integer;
  Color: TStageColor;
  SongLine, SingerLine, RecordLine: UTF8String;
begin
  DrawHomeBackdrop;
  DrawAmbientHeader(LocalText('Estadísticas', 'Stats'), LocalText('Esc  Volver', 'Esc  Back'));

  // Left summary card
  StageGlassCard(36, 118, 448, 404, StageHeader, StageBorder, 0.86, 0.78);
  StageRoundedFill(56, 121, 408, 3, 1.5, StageSecondary);
  StageLabel(58, 138, 404, 14, LocalText('RESUMEN DE LA BIBLIOTECA', 'LIBRARY SUMMARY'), StageSecondary, true);

  // 3 compact metric tiles
  StageGlassCard(58, 168, 126, 78, StageSurface, StageBorder, 0.85, 0.70);
  StageLabel(70, 178, 102, 28, IntToStr(TotalSongs), StageText, true);
  StageLabel(70, 214, 102, 13, LocalText('Canciones', 'Songs'), StageMuted);

  StageGlassCard(196, 168, 126, 78, StageSurface, StageBorder, 0.85, 0.70);
  StageLabel(208, 178, 102, 28, IntToStr(SungSongs), StageAccent, true);
  StageLabel(208, 214, 102, 13, LocalText('Cantadas', 'Sung'), StageMuted);

  StageGlassCard(334, 168, 126, 78, StageSurface, StageBorder, 0.85, 0.70);
  StageLabel(346, 178, 102, 28, IntToStr(VidSongs), StageSecondary, true);
  StageLabel(346, 214, 102, 13, LocalText('Con vídeo', 'With video'), StageMuted);

  // Highlight rows
  if (TopSong <> '') and (TopSong <> '-') then
    SongLine := TopSong + UTF8String(' · ') + TopArtist
  else
    SongLine := LocalText('Todavía sin canciones registradas', 'No songs sung yet');
  StageLabel(58, 268, 404, 13, LocalText('CANCIÓN MÁS CANTADA', 'MOST SUNG SONG'), StageMuted, true);
  StageLabel(58, 288, 404, 18, SongLine, StageText, true);
  StageFill(58, 318, 404, 1, StageBorder);

  if (BestSinger <> '') and (BestSinger <> '-') then
    SingerLine := BestSinger + UTF8String(' (') + IntToStr(BestAvg) +
      LocalText(' pts de media)', ' avg pts)')
  else
    SingerLine := LocalText('Todavía sin cantantes (', 'No singers yet (') + IntToStr(Players) + ')';
  StageLabel(58, 334, 404, 13, LocalText('MEJOR CANTANTE', 'BEST SINGER'), StageMuted, true);
  StageLabel(58, 354, 404, 18, SingerLine, StageText, true);
  StageFill(58, 384, 404, 1, StageBorder);

  if (RecordHolder <> '') and (RecordHolder <> '-') and (RecordScore > 0) then
    RecordLine := RecordHolder + UTF8String(' · ') + IntToStr(RecordScore) + UTF8String(' pts')
  else
    RecordLine := LocalText('Sin récord todavía', 'No high score yet');
  StageLabel(58, 400, 404, 13, LocalText('RÉCORD DE PUNTUACIÓN', 'HIGH SCORE'), StageMuted, true);
  StageLabel(58, 420, 404, 20, RecordLine, StageAccent, true);

  // Right navigation cards
  for I := 0 to 4 do
  begin
    StatMainButtonRect(I, X, Y, W, H);
    if I = Selected then
    begin
      StageGlassCard(X, Y, W, H, StageSelected, StageAccent, 0.90, 1.0);
      StageRoundedFill(X + 7, Y + 8, 3, H - 16, 1.5, StageAccent);
      Color := StageAccent;
    end
    else
    begin
      StageGlassCard(X, Y, W, H, StageSurface, StageBorder, 0.80, 0.70);
      Color := StageText;
    end;
    StageLabel(X + 18, Y + 12, W - 32, 18, LocalText(LabelsEs[I], LabelsEn[I]), Color, true);
    StageLabel(X + 18, Y + 36, W - 32, 13, LocalText(SubsEs[I], SubsEn[I]), StageMuted);
  end;
end;

procedure StatDetailButtonRect(Index: integer; out X, Y, W, H: integer);
begin
  W := 170;
  H := 46;
  Y := 520;
  X := 36 + Index * 186;
end;

function LocalStatDetailAt(X, Y: real): integer;
var I, Left, Top, W, H: integer;
begin
  for I := 0 to 3 do
  begin
    StatDetailButtonRect(I, Left, Top, W, H);
    if (X >= Left) and (X < Left + W) and (Y >= Top) and (Y < Top + H) then Exit(I);
  end;
  Result := -1;
end;

procedure DrawLocalStatDetail(StatType: integer; Reversed: boolean; Page, TotalPages: integer;
  const Lines: array of UTF8String; Selected: integer);
const
  TitlesEs: array[0..3] of UTF8String = (
    'Mejores puntuaciones',
    'Mejores cantantes',
    'Canciones más cantadas',
    'Grupos más cantados');
  TitlesEn: array[0..3] of UTF8String = (
    'Best scores',
    'Best singers',
    'Most sung songs',
    'Most sung bands');
  ButtonsEs: array[0..3] of UTF8String = (
    'Siguiente', 'Anterior', 'Invertir orden', 'Volver');
  ButtonsEn: array[0..3] of UTF8String = (
    'Next', 'Previous', 'Reverse order', 'Back');
var
  I, X, Y, W, H, Shown: integer;
  Title, PageHint, Caption: UTF8String;
  Color: TStageColor;
  LabelX: single;
begin
  DrawHomeBackdrop;
  if (StatType >= 0) and (StatType <= 3) then
    Title := LocalText(TitlesEs[StatType], TitlesEn[StatType])
  else
    Title := LocalText('Estadísticas', 'Stats');
  if Reversed then Title := Title + LocalText(' · Inverso', ' · Reversed');
  if TotalPages > 0 then
    PageHint := Format(LocalText('Página %d de %d', 'Page %d of %d'), [Page + 1, TotalPages])
  else
    PageHint := LocalText('Sin registros', 'No entries');
  DrawAmbientHeader(Title, PageHint);

  StageGlassCard(36, 114, 728, 386, StageHeader, StageBorder, 0.86, 0.78);
  StageRoundedFill(56, 117, 688, 3, 1.5, StageSecondary);

  Shown := 0;
  for I := 0 to High(Lines) do
  begin
    if Trim(Lines[I]) = '' then Continue;
    Y := 136 + Shown * 35;
    if Y > 466 then Break;
    StageLabel(58, Y + 4, 684, 17, Lines[I], StageText, Shown = 0);
    if Shown < 9 then StageFill(58, Y + 32, 684, 1, StageBorder);
    Inc(Shown);
  end;
  if Shown = 0 then
    StageLabel(58, 282, 684, 20,
      LocalText('Todavía no hay datos registrados en este ranking.', 'No entries recorded in this ranking yet.'),
      StageMuted);

  for I := 0 to 3 do
  begin
    StatDetailButtonRect(I, X, Y, W, H);
    Caption := LocalText(ButtonsEs[I], ButtonsEn[I]);
    if I = Selected then
    begin
      StageGlassCard(X, Y, W, H, StageSelected, StageAccent, 0.90, 1.0);
      StageRoundedFill(X + 7, Y + 8, 3, H - 16, 1.5, StageAccent);
      Color := StageAccent;
    end
    else
    begin
      StageGlassCard(X, Y, W, H, StageSurface, StageBorder, 0.80, 0.70);
      Color := StageText;
    end;
    SetFontFamily(0);
    SetFontStyle(1);
    SetFontSize(16);
    LabelX := X + Max(14.0, (W - TextWidth(Caption)) / 2);
    StageLabel(LabelX, Y + 12, W - 24, 16, Caption, Color, true);
  end;
end;

procedure OptionCardRect(Index: integer; out X, Y, W, H: integer);
var Col, Row: integer;
begin
  Col := Index mod 3;
  Row := Index div 3;
  W := 232;
  H := 82;
  X := 36 + Col * 248;
  Y := 120 + Row * 98;
end;

function LocalOptionsAt(Count: integer; X, Y: real): integer;
var I, Left, Top, W, H: integer;
begin
  for I := 0 to Count - 1 do
  begin
    OptionCardRect(I, Left, Top, W, H);
    if (X >= Left) and (X < Left + W) and (Y >= Top) and (Y < Top + H) then Exit(I);
  end;
  Result := -1;
end;

procedure OptionMeta(DescID: integer; out Title, Subtitle: UTF8String);
begin
  case DescID of
    OPTIONS_DESC_INDEX_GAME:
      begin Title := LocalText('Juego', 'Game'); Subtitle := LocalText('Idioma, dificultad y modos', 'Language, difficulty & modes'); end;
    OPTIONS_DESC_INDEX_GRAPHICS:
      begin Title := LocalText('Gráficos', 'Graphics'); Subtitle := LocalText('Pantalla, resolución y vídeo', 'Display, resolution & video'); end;
    OPTIONS_DESC_INDEX_SOUND:
      begin Title := LocalText('Sonido', 'Sound'); Subtitle := LocalText('Volumen, música y efectos', 'Volume, music & effects'); end;
    OPTIONS_DESC_INDEX_INPUT:
      begin Title := LocalText('Entrada', 'Input'); Subtitle := LocalText('Teclado, ratón y mandos', 'Keyboard, mouse & controllers'); end;
    OPTIONS_DESC_INDEX_LYRICS:
      begin Title := LocalText('Letras', 'Lyrics'); Subtitle := LocalText('Fuente, estilo y efectos', 'Font, style & effects'); end;
    OPTIONS_DESC_INDEX_THEMES:
      begin Title := LocalText('Temas', 'Themes'); Subtitle := LocalText('Apariencia y diseño', 'Appearance & layout'); end;
    OPTIONS_DESC_INDEX_RECORD:
      begin Title := LocalText('Micrófonos', 'Record'); Subtitle := LocalText('Dispositivos y canales de voz', 'Audio input & voice channels'); end;
    OPTIONS_DESC_INDEX_ADVANCED:
      begin Title := LocalText('Avanzado', 'Advanced'); Subtitle := LocalText('Sincronización y ajustes', 'Sync & technical settings'); end;
    OPTIONS_DESC_INDEX_NETWORK:
      begin Title := LocalText('Red', 'Network'); Subtitle := LocalText('Marcadores y perfiles online', 'Online scores & profiles'); end;
    OPTIONS_DESC_INDEX_WEBCAM:
      begin Title := LocalText('Cámara', 'Webcam'); Subtitle := LocalText('Fondo de webcam en directo', 'Live webcam background'); end;
    OPTIONS_DESC_INDEX_JUKEBOX:
      begin Title := LocalText('Reproductor', 'Jukebox'); Subtitle := LocalText('Reproducción de biblioteca', 'Library playback'); end;
    OPTIONS_DESC_INDEX_BACK:
      begin Title := LocalText('Volver', 'Back'); Subtitle := LocalText('Guardar e ir al inicio', 'Save & return home'); end;
  else
    Title := LocalText('Ajuste', 'Option');
    Subtitle := '';
  end;
end;

procedure DrawLocalOptions(const DescIDs: array of integer; Selected: integer);
var
  I, X, Y, W, H: integer;
  Title, Subtitle: UTF8String;
  Color: TStageColor;
begin
  DrawHomeBackdrop;
  DrawAmbientHeader(LocalText('Ajustes', 'Settings'), LocalText('Esc  Guardar y volver', 'Esc  Save & back'));

  for I := 0 to High(DescIDs) do
  begin
    OptionCardRect(I, X, Y, W, H);
    OptionMeta(DescIDs[I], Title, Subtitle);
    if I = Selected then
    begin
      StageGlassCard(X, Y, W, H, StageSelected, StageAccent, 0.90, 1.0);
      StageRoundedFill(X + 7, Y + 8, 3, H - 16, 1.5, StageAccent);
      Color := StageAccent;
    end
    else
    begin
      StageGlassCard(X, Y, W, H, StageSurface, StageBorder, 0.80, 0.70);
      Color := StageText;
    end;
    StageLabel(X + 18, Y + 16, W - 32, 20, Title, Color, true);
    StageLabel(X + 18, Y + 46, W - 32, 13, Subtitle, StageMuted);
  end;

  StageLabel(36, 540, 728, 15,
    LocalText('↑ ↓ ← →  Navegar     Intro  Abrir     Esc  Guardar y volver',
              '↑ ↓ ← →  Navigate     Enter  Open     Esc  Save & back'),
    StageMuted);
end;

procedure AboutButtonRect(Index: integer; out X, Y, W, H: integer);
begin
  W := 220;
  H := 48;
  Y := 516;
  if Index = 0 then X := 36 else X := 272;
end;

function LocalAboutAt(X, Y: real): integer;
var I, Left, Top, W, H: integer;
begin
  for I := 0 to 1 do
  begin
    AboutButtonRect(I, Left, Top, W, H);
    if (X >= Left) and (X < Left + W) and (Y >= Top) and (Y < Top + H) then Exit(I);
  end;
  Result := -1;
end;

procedure DrawLocalAbout(ShowCredits: boolean; const CreditsText: UTF8String; Selected: integer);
var
  I, X, Y, W, H: integer;
  Caption: UTF8String;
  Color: TStageColor;
  LabelX: single;
begin
  DrawHomeBackdrop;
  DrawAmbientHeader(LocalText('Acerca de', 'About'), LocalText('Esc  Volver', 'Esc  Back'));

  StageGlassCard(36, 118, 728, 376, StageHeader, StageBorder, 0.86, 0.78);
  StageRoundedFill(56, 121, 688, 3, 1.5, StageSecondary);

  if not ShowCredits then
  begin
    StageGlassCard(62, 148, 84, 84, StageSurface, StageBorder, 0.88, 0.78);
    DrawStageLogo(68, 154, 72, 72);
    StageLabel(166, 154, 560, 34, 'KaraFlow', StageText, true);
    StageLabel(166, 198, 560, 17,
      LocalText('Karaoke local con cola móvil por QR sobre UltraStar Deluxe',
                'Local karaoke with QR mobile queue powered by UltraStar Deluxe'),
      StageSecondary, true);

    StageWrappedText(62, 256, 676, 17, 26,
      LocalText(
        'KaraFlow conecta UltraStar Deluxe con una web local en tu red Wi-Fi para organizar sesiones de karaoke desde el salón. Los invitados buscan canciones y piden turno desde el móvil, mientras el anfitrión controla la cola desde su mando privado.',
        'KaraFlow connects UltraStar Deluxe with a local web app on your Wi-Fi network for living-room karaoke sessions. Guests browse songs and request turns from their phones while the host manages the queue from a private remote.'),
      StageText, 4);

    StageFill(62, 382, 676, 1, StageBorder);
    StageLabel(62, 400, 676, 14, LocalText('LICENCIAS', 'LICENSES'), StageSecondary, true);
    StageWrappedText(62, 424, 676, 14, 22,
      LocalText(
        'Motor UltraStar Deluxe y parches bajo GNU GPL v2 o posterior. Web local, lanzador y diseño de KaraFlow bajo PolyForm Noncommercial 1.0.0. Tipografía Plus Jakarta Sans bajo SIL OFL 1.1.',
        'UltraStar Deluxe engine and patches under GNU GPL v2 or later. Local web app, launcher, and KaraFlow design under PolyForm Noncommercial 1.0.0. Plus Jakarta Sans typeface under SIL OFL 1.1.'),
      StageMuted, 3);
  end
  else
  begin
    StageLabel(62, 142, 676, 14, LocalText('CRÉDITOS DEL MOTOR', 'ENGINE CREDITS'), StageSecondary, true);
    StageLabel(62, 166, 676, 26, LocalText('Comunidad UltraStar Deluxe', 'UltraStar Deluxe Community'), StageText, true);
    StageWrappedText(62, 212, 676, 15, 24, CreditsText, StageMuted, 11);
  end;

  for I := 0 to 1 do
  begin
    AboutButtonRect(I, X, Y, W, H);
    if I = 0 then
    begin
      if ShowCredits then Caption := LocalText('Ver información', 'Show overview')
      else Caption := LocalText('Ver créditos', 'Show credits');
    end
    else Caption := LocalText('Volver al inicio', 'Back to home');
    if I = Selected then
    begin
      StageGlassCard(X, Y, W, H, StageSelected, StageAccent, 0.90, 1.0);
      StageRoundedFill(X + 7, Y + 8, 3, H - 16, 1.5, StageAccent);
      Color := StageAccent;
    end
    else
    begin
      StageGlassCard(X, Y, W, H, StageSurface, StageBorder, 0.80, 0.70);
      Color := StageText;
    end;
    SetFontFamily(0);
    SetFontStyle(1);
    SetFontSize(16);
    LabelX := X + Max(14.0, (W - TextWidth(Caption)) / 2);
    StageLabel(LabelX, Y + 13, W - 24, 16, Caption, Color, true);
  end;
end;

procedure DrawLocalOptionHeader(const Title, Subtitle, Hint: UTF8String);
var
  PillW, PillX: single;
begin
  StageGlassCard(36, 20, 44, 44, StageHeader, StageBorder, 0.88, 0.75);
  DrawStageLogo(39, 23, 38, 38);
  StageLabel(92, 18, 420, 26, Title, StageText, true);
  StageLabel(92, 50, 420, 14, Subtitle, StageSecondary, true);
  if Hint <> '' then
  begin
    SetFontFamily(0);
    SetFontStyle(0);
    SetFontSize(14);
    PillW := Min(280.0, Max(120.0, TextWidth(Hint) + 28));
    PillX := 764 - PillW;
    StageGlassCard(PillX, 26, PillW, 32, StageHeader, StageBorder, 0.76, 0.65);
    StageLabel(PillX + 14, 33, PillW - 28, 14, Hint, StageMuted);
  end;
  StageGlassCard(36, 86, 728, 408, StageHeader, StageBorder, 0.86, 0.78);
  StageRoundedFill(56, 89, 688, 3, 1.5, StageSecondary);
end;

procedure DrawLocalOptionSlide(LabelX, BoxX, Y, BoxW, H: single;
  const LabelText, ValueText: UTF8String; Selected, HasPrev, HasNext: boolean);
var
  LabelColor, ValueColor: TStageColor;
  TextY: single;
begin
  if Selected then
  begin
    LabelColor := StageText;
    ValueColor := StageAccent;
    StageGlassCard(BoxX, Y, BoxW, H, StageSelected, StageAccent, 0.90, 1.0);
    StageRoundedFill(BoxX + 6, Y + 6, 3, H - 12, 1.5, StageAccent);
  end
  else
  begin
    LabelColor := StageMuted;
    ValueColor := StageText;
    StageGlassCard(BoxX, Y, BoxW, H, StageSurface, StageBorder, 0.82, 0.72);
  end;
  TextY := Y + Max(2.0, (H - 18) / 2 - 1);
  StageLabel(LabelX, TextY, Max(40.0, BoxX - LabelX - 14), 17, LabelText, LabelColor, Selected);
  StageLabel(BoxX + 28, TextY, Max(40.0, BoxW - 56), 17, ValueText, ValueColor, true);
  if HasPrev then StageLabel(BoxX + 10, TextY - 2, 16, 19, '‹', StageAccent, true);
  if HasNext then StageLabel(BoxX + BoxW - 20, TextY - 2, 16, 19, '›', StageAccent, true);
end;

procedure DrawLocalOptionButton(X, Y, W, H: single; const Caption: UTF8String; Selected: boolean);
var
  Color: TStageColor;
  LabelX, TextY: single;
begin
  if Selected then
  begin
    StageGlassCard(X, Y, W, H, StageSelected, StageAccent, 0.90, 1.0);
    StageRoundedFill(X + 7, Y + 7, 3, H - 14, 1.5, StageAccent);
    Color := StageAccent;
  end
  else
  begin
    StageGlassCard(X, Y, W, H, StageSurface, StageBorder, 0.82, 0.72);
    Color := StageText;
  end;
  SetFontFamily(0);
  SetFontStyle(1);
  SetFontSize(16);
  LabelX := X + Max(16.0, (W - TextWidth(Caption)) / 2);
  TextY := Y + Max(2.0, (H - 18) / 2 - 1);
  StageLabel(LabelX, TextY, W - 28, 16, Caption, Color, true);
end;

procedure EditCardRect(Index: integer; out X, Y, W, H: integer);
begin
  Y := 304;
  H := 138;
  if Index = 0 then
  begin
    X := 36;
    W := 448;
  end
  else
  begin
    X := 502;
    W := 262;
  end;
end;

function LocalEditAt(X, Y: real): integer;
var I, Left, Top, W, H: integer;
begin
  for I := 0 to 1 do
  begin
    EditCardRect(I, Left, Top, W, H);
    if (X >= Left) and (X < Left + W) and (Y >= Top) and (Y < Top + H) then Exit(I);
  end;
  Result := -1;
end;

procedure DrawLocalEdit(Selected: integer);
var
  I, X, Y, W, H: integer;
  Title, Subtitle: UTF8String;
  Color: TStageColor;
begin
  DrawHomeBackdrop;
  DrawAmbientHeader('Editor', LocalText('Esc  Volver', 'Esc  Back'));

  StageGlassCard(36, 118, 728, 162, StageHeader, StageBorder, 0.86, 0.78);
  StageRoundedFill(56, 121, 688, 3, 1.5, StageSecondary);
  StageLabel(60, 140, 680, 14, LocalText('HERRAMIENTAS DE CANCIONES', 'SONG TOOLS'), StageSecondary, true);
  StageLabel(60, 164, 680, 28,
    LocalText('Prepara y ajusta tu biblioteca', 'Prepare and fine-tune your library'), StageText, true);
  StageWrappedText(60, 206, 680, 16, 24,
    LocalText(
      'Importa archivos MIDI para crear nuevas canciones de karaoke. Para ajustar notas, tiempos o letras de una canción existente, ábrela desde el selector de canciones y pulsa E.',
      'Import MIDI files to create new karaoke tracks. To edit notes, timing, or lyrics of an existing song, open it from the song selector and press E.'),
    StageMuted, 3);

  for I := 0 to 1 do
  begin
    EditCardRect(I, X, Y, W, H);
    if I = 0 then
    begin
      Title := LocalText('Convertir desde MIDI', 'Convert from MIDI');
      Subtitle := LocalText('Importar pistas MIDI y generar karaoke', 'Import MIDI tracks and generate karaoke');
    end
    else
    begin
      Title := LocalText('Volver al inicio', 'Back to home');
      Subtitle := LocalText('Regresar al menú principal', 'Return to main menu');
    end;

    if I = Selected then
    begin
      StageGlassCard(X, Y, W, H, StageSelected, StageAccent, 0.90, 1.0);
      StageRoundedFill(X + 7, Y + 8, 3, H - 16, 1.5, StageAccent);
      Color := StageAccent;
    end
    else
    begin
      StageGlassCard(X, Y, W, H, StageSurface, StageBorder, 0.80, 0.70);
      Color := StageText;
    end;
    if I = 0 then
      StageLabel(X + 22, Y + 22, W - 40, 13, LocalText('IMPORTADOR', 'IMPORTER'), StageSecondary, true);
    StageLabel(X + 22, Y + 44, W - 40, 24, Title, Color, true);
    StageLabel(X + 22, Y + 86, W - 40, 15, Subtitle, StageMuted);
  end;

  StageLabel(36, 536, 728, 15,
    LocalText('← →  Navegar     Intro  Abrir     Esc  Volver',
              '← →  Navigate     Enter  Open     Esc  Back'),
    StageMuted);
end;

end.
