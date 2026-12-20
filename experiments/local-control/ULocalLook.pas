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
  StageBase: TStageColor = (R: 0.051; G: 0.067; B: 0.102);
  StageHeader: TStageColor = (R: 0.075; G: 0.094; B: 0.145);
  StageSurface: TStageColor = (R: 0.107; G: 0.133; B: 0.198);
  StageBorder: TStageColor = (R: 0.205; G: 0.247; B: 0.350);
  StageSelected: TStageColor = (R: 0.159; G: 0.229; B: 0.173);
  StageText: TStageColor = (R: 0.969; G: 0.973; B: 1.0);
  StageMuted: TStageColor = (R: 0.690; G: 0.746; B: 0.840);
  StageAccent: TStageColor = (R: 0.780; G: 0.965; B: 0.557);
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

  StageInk: TStageColor = (R: 0.074; G: 0.102; B: 0.064);

function LocalLookEnabled: boolean;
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
function ScoreRatingIndex(Score: integer): integer;
function ScoreRatingText(Rating: integer): UTF8String;
procedure DrawLocalResults(const Title, Artist: UTF8String; Progress: single);
procedure StageFill(X, Y, W, H: single; const Color: TStageColor);
procedure StageRoundedFill(X, Y, W, H, Radius: single; const Color: TStageColor; Opacity: single = 1);
procedure StageCard(X, Y, W, H: single; const Fill, Border: TStageColor);
procedure StageLabel(X, Y, Width, Size: single; const Value: UTF8String;
                     const Color: TStageColor; Bold: boolean = false);
procedure StageBackdrop(const Section: UTF8String);
procedure DrawLocalHome(Selected: integer);
function LocalHomeAt(X, Y: real): integer;

implementation

uses
  Math, SDL2, SysUtils, UCommon, UGraphic, UIni, ULanguage, UNote, UParty, URenderer, UScreenSong,
  UPathUtils, USong, UText, UThemes, UUnicodeUtils;

function LocalLookEnabled: boolean;
begin
  Result := (Screens = 1) and (GetEnvironmentVariable('KARAFLOW_LOBBY_DIR') <> '');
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
  StageLabel(558, 31, 206, 16, Section, StageMuted);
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
  Labels: array[0..2] of UTF8String = ('Buscar', 'Menú', 'Listas');
  Letters: array[0..2] of UTF8String = ('J', 'M', 'P');
var I, X: integer;
begin
  DrawLocalSongBar('Canciones', Detail, '', 0);
  StageFill(0, 536, 800, 64, StageHeader);
  StageFill(36, 536, 728, 1, StageBorder);
  if not HasSongs then Exit;
  StageLabel(36, 555, 355, 17, 'Intro  Elegir     Alt + A–Z  Ir a letra', StageMuted);
  for I := 0 to High(Labels) do
  begin
    X := SelectorControlX + I * SelectorControlStep;
    StageCard(X, SelectorControlY, SelectorControlWidth, SelectorControlHeight, StageSurface, StageBorder);
    StageLabel(X + 11, SelectorControlY + 6, 16, 16, Letters[I], StageAccent, true);
    StageLabel(X + 32, SelectorControlY + 6, 76, 17, Labels[I], StageText, true);
  end;
end;

procedure DrawLocalSongSearch;
begin
  StageCard(246, 0, 308, 163, StageHeader, StageBorder);
  StageRoundedFill(258, 3, 284, 2, 1, StageAccent);
  StageCard(253, 80, 294, 39, StageBase, StageBorder);
end;

procedure DrawLocalPerformanceBar(const Title, Artist, Clock: UTF8String; Progress: real);
var ArtistX: single;
begin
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
  Result := 'JUGADOR ' + IntToStr(Index + 1);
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
  Labels: array[0..2] of UTF8String = ('Notas', 'Frases', 'Notas doradas');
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
  StageBackdrop('Fin de la canción');
  StageLabel(36, 98, 728, 43, 'Marcadores', StageText, true);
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
      StageLabel(X + 18, RowY + 3, 151, 18, Labels[Part], StageMuted);
      Value := Values[Part];
      StageLabel(X + 178, RowY, 66, 22, IntToStr(Value), StageText, true);
      StageFill(X, RowY + 29, 244, 1, StageBorder);
    end;
    StageLabel(X, 443, 244, 16, 'TOTAL', Accent, true);
    StageLabel(X, 466, 244, 62, IntToStr(Player[I].ScoreTotalInt), StageText, true);
  end;
  StageLabel(36, 559, 420, 16, 'Intro  Continuar', StageMuted);
end;

procedure HomeRect(Index: integer; out X, Y, W, H: integer);
begin
  if Index < 3 then
  begin
    W := 232;
    H := 119;
    X := 36 + Index * 248;
    Y := 286;
  end
  else
  begin
    W := 136;
    H := 56;
    X := 36 + (Index - 3) * 148;
    Y := 454;
  end;
end;

function LocalHomeAt(X, Y: real): integer;
var I, Left, Top, W, H: integer;
begin
  for I := 0 to 7 do
  begin
    HomeRect(I, Left, Top, W, H);
    if (X >= Left) and (X < Left + W) and (Y >= Top) and (Y < Top + H) then Exit(I);
  end;
  Result := -1;
end;

procedure DrawLocalHome(Selected: integer);
const
  Names: array[0..7] of UTF8String = ('Cantar', 'Party', 'Jukebox',
    'Estadísticas', 'Editor', 'Ajustes', 'Acerca de', 'Salir');
  Descriptions: array[0..2] of UTF8String = ('Karaoke libre', 'Competición por rondas', 'Reproducir la biblioteca');
var
  I, X, Y, W, H: integer;
  Color, Border: TStageColor;
begin
  StageBackdrop('Inicio');
  StageLabel(36, 113, 710, 52, 'Empieza a cantar', StageText, true);
  StageLabel(38, 182, 720, 20, 'Abre el mando privado en el panel del Mac para dirigir la sesión.', StageMuted);
  StageLabel(36, 248, 710, 17, 'MODOS DE KARAOKE', StageMuted, true);
  for I := 0 to High(Names) do
  begin
    HomeRect(I, X, Y, W, H);
    if I = Selected then
    begin
      StageCard(X, Y, W, H, StageSelected, StageAccent);
      StageRoundedFill(X + 7, Y + 7, 3, H - 14, 1.5, StageAccent);
      Color := StageAccent;
    end
    else
    begin
      Border := StageBorder;
      StageCard(X, Y, W, H, StageSurface, Border);
      Color := StageText;
    end;
    if I < 3 then
    begin
      StageLabel(X + 17, Y + 22, W - 34, 30, Names[I], Color, true);
      StageLabel(X + 17, Y + 65, W - 34, 17, Descriptions[I], StageMuted);
    end
    else StageLabel(X + 12, Y + 13, W - 24, 17, Names[I], Color, true);
  end;
end;

end.
