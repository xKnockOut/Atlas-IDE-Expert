/// <summary>Erkennt Merge-Konfliktblöcke von Git und SVN im Text und löst sie auf (#1892).</summary>
/// <remarks>
/// Merge-Konfliktblöcke im Text (#1892): svn update und git merge schreiben bei einem Konflikt beide
/// Fassungen untereinander in die Datei, getrennt durch Marken (&lt;&lt;&lt;&lt;&lt;&lt;&lt; eigene, ||||||| Basis bei
/// Dreiwege, =======, &gt;&gt;&gt;&gt;&gt;&gt;&gt; andere). Erkennt die Blöcke (Git und SVN, CRLF/LF) und löst sie auf:
/// die eigene, die andere oder beide Fassungen; Zeilenenden bleiben, wie sie sind. Grundlage für Regel, Editor und
/// Formulare.</remarks>
unit Atlas.Common.Documents.ConflictMarkers;

interface

uses
  Atlas.Common.Documents.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Wahl beim Auflösen: eigene, andere oder beide Fassungen (eigene zuerst, ohne Basis).</summary>
  TConflictChoice = (Mine, Theirs, Both);

  /// <summary>Ein vollständiger Konfliktblock; Zeilen 0-basiert, Seiten ohne Zeilenumbruch.</summary>
  TConflictBlock = record
    StartLine: Integer;
    /// <summary>Zeile von "|||||||"; -1 ohne Basis (Zweiwege).</summary>
    BaseLine: Integer;
    SeparatorLine: Integer;
    EndLine: Integer;
    MineLabel: string;
    BaseLabel: string;
    TheirsLabel: string;
    Mine: TArray<string>;
    Base: TArray<string>;
    Theirs: TArray<string>;
  end;

  TConflictMarkers = class
  public
    /// <summary>Vollständige Blöcke in Reihenfolge; verschachtelte oder offene Marken zählen nicht.</summary>
    class function Find(const AText: string): TArray<TConflictBlock>; static;
    /// <summary>Zeilen (0-basiert) mit Marken, die zu keinem vollständigen Block gehören.</summary>
    class function StrayLines(const AText: string): TArray<Integer>; static;
    /// <summary>Enthält AText irgendeine Konfliktmarke?</summary>
    class function HasMarkers(const AText: string): Boolean; static;
    /// <summary>Block AIndex (in der Reihenfolge von Find) nach AChoice aufgelöst; außerhalb AText.</summary>
    class function Resolve(const AText: string; AIndex: Integer; AChoice: TConflictChoice): string; static;
    /// <summary>Alle Blöcke nach AChoice aufgelöst.</summary>
    class function ResolveAll(const AText: string; AChoice: TConflictChoice): string; static;
    /// <summary>AText mit der eigenen Fassung jedes Blocks ABlocks bei gleicher Länge: Marken, Basis und andere
    /// Fassung sind Leerzeichen, Zeilenumbrüche bleiben. Positionen im Ergebnis gelten also auch in AText; so liest
    /// der Parser eine Datei mit Konflikt. Ohne vollständigen Block AText und nil.</summary>
    class function OwnVersion(const AText: string; out ABlocks: TArray<TConflictBlock>): string; static;
    /// <summary>Bereich von ABlock: Anfang der ersten bis Ende der letzten Marke samt Bezeichnung.</summary>
    class function RangeOf(const ABlock: TConflictBlock): TTextRange; static;
    /// <summary>Änderungen, die ABlock nach AChoice auflösen: nur ganze Zeilen löschen, damit Lesezeichen und
    /// Zeilenenden der übrigen Zeilen bleiben.</summary>
    class function EditsFor(const ABlock: TConflictBlock; AChoice: TConflictChoice): TArray<TTextEdit>; static;
    /// <summary>Meldung zu ABlock mit beiden Bezeichnungen („Ungelöster Merge-Konflikt: "HEAD" gegen "x"“).</summary>
    class function Describe(const ABlock: TConflictBlock): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Common.Localization.Texts;

type
  /// <summary>Texte der Meldung zu einem Konfliktblock in beiden Sprachen.</summary>
  TConflictText = (Unresolved, OwnVersion, OtherVersion, Quoted);

  TMarkerKind = (None, Start, Base, Separator, Finish);

  /// <summary>Ein Durchlauf über die Zeilen: sammelt vollständige Blöcke und verirrte Marken.</summary>
  TConflictScan = class
  private
    FLines: TArray<string>;
    FBlocks: TArray<TConflictBlock>;
    FStray: TArray<Integer>;
    FOpen: Integer;
    FBase: Integer;
    FSeparator: Integer;
    procedure Reset;
    procedure AddStray(ALine: Integer);
    procedure DropOpen;
    procedure Emit(AEndLine: Integer);
    procedure MarkBase(ALine: Integer);
    procedure MarkSeparator(ALine: Integer);
    procedure Step(ALine: Integer);
  public
    constructor Create(const AText: string);
    property Blocks: TArray<TConflictBlock> read FBlocks;
    property Stray: TArray<Integer> read FStray;
  end;

const
  cTexts: array[TConflictText] of TAtlasText = (
    (De: 'Ungelöster Merge-Konflikt: %s gegen %s'; En: 'Unresolved merge conflict: %s versus %s'),
    (De: 'eigene Fassung'; En: 'own version'),
    (De: 'andere Fassung'; En: 'other version'),
    (De: '"%s"'; En: '"%s"'));

  cMarkerLength = 7;
  /// <summary>Zeichen der Marken; #0 für None.</summary>
  cMarkers: array[TMarkerKind] of Char = (#0, '<', '|', '=', '>');

/// <summary>Art der Marke in ALine (sieben gleiche Zeichen am Zeilenanfang, danach Zeilenende oder Leerzeichen
/// und Bezeichnung) samt Bezeichnung; "=======" ohne Bezeichnung.</summary>
function MarkerOf(const ALine: string; out ALabel: string): TMarkerKind;
var
  mLine: string;
  mKind: TMarkerKind;
begin
  ALabel := '';
  mLine := TrimRight(ALine);
  for mKind := TMarkerKind.Start to High(TMarkerKind) do
  begin
    if mLine.StartsWith(StringOfChar(cMarkers[mKind], cMarkerLength)) then
    begin
      ALabel := Trim(Copy(mLine, cMarkerLength + 1, MaxInt));
      if (Length(mLine) = cMarkerLength) or ((mLine[cMarkerLength + 1] = ' ') and (mKind <> TMarkerKind.Separator)) then
      begin
        Exit(mKind);
      end;
    end;
  end;
  ALabel := '';
  Result := TMarkerKind.None;
end;

function KindOf(const ALine: string): TMarkerKind;
var
  mLabel: string;
begin
  Result := MarkerOf(ALine, mLabel);
end;

function LabelOf(const ALine: string): string;
begin
  MarkerOf(ALine, Result);
end;

/// <summary>Zeilen AFrom bis ATo (einschließlich) von ALines.</summary>
function Range(const ALines: TArray<string>; AFrom, ATo: Integer): TArray<string>;
begin
  Result := Copy(ALines, AFrom, ATo - AFrom + 1);
end;

/// <summary>Letzte Zeile der eigenen Fassung + 1 (Basis- bzw. Trennmarke).</summary>
function MineEnd(const ABlock: TConflictBlock): Integer;
begin
  Result := ABlock.SeparatorLine;
  if ABlock.BaseLine >= 0 then
  begin
    Result := ABlock.BaseLine;
  end;
end;

{ TConflictScan }

constructor TConflictScan.Create(const AText: string);
var
  mLine: Integer;
begin
  inherited Create;
  FLines := TTextLines.SplitLines(AText);
  Reset;
  for mLine := 0 to High(FLines) do
  begin
    Step(mLine);
  end;
  DropOpen;
  TArray.Sort<Integer>(FStray);
end;

procedure TConflictScan.Reset;
begin
  FOpen := -1;
  FBase := -1;
  FSeparator := -1;
end;

procedure TConflictScan.AddStray(ALine: Integer);
begin
  if ALine >= 0 then
  begin
    FStray := FStray + [ALine];
  end;
end;

procedure TConflictScan.DropOpen;
begin
  AddStray(FOpen);
  AddStray(FBase);
  AddStray(FSeparator);
  Reset;
end;

procedure TConflictScan.Emit(AEndLine: Integer);
var
  mBlock: TConflictBlock;
begin
  mBlock.StartLine := FOpen;
  mBlock.BaseLine := FBase;
  mBlock.SeparatorLine := FSeparator;
  mBlock.EndLine := AEndLine;
  mBlock.MineLabel := LabelOf(FLines[FOpen]);
  mBlock.TheirsLabel := LabelOf(FLines[AEndLine]);
  mBlock.Mine := Range(FLines, FOpen + 1, MineEnd(mBlock) - 1);
  mBlock.Theirs := Range(FLines, FSeparator + 1, AEndLine - 1);
  mBlock.BaseLabel := '';
  mBlock.Base := nil;
  if FBase >= 0 then
  begin
    mBlock.BaseLabel := LabelOf(FLines[FBase]);
    mBlock.Base := Range(FLines, FBase + 1, FSeparator - 1);
  end;
  FBlocks := FBlocks + [mBlock];
  Reset;
end;

procedure TConflictScan.MarkBase(ALine: Integer);
begin
  if (FBase >= 0) or (FSeparator >= 0) then
  begin
    AddStray(ALine);
  end
  else
  begin
    FBase := ALine;
  end;
end;

procedure TConflictScan.MarkSeparator(ALine: Integer);
begin
  if FSeparator >= 0 then
  begin
    AddStray(ALine);
  end
  else
  begin
    FSeparator := ALine;
  end;
end;

procedure TConflictScan.Step(ALine: Integer);
var
  mKind: TMarkerKind;
begin
  mKind := KindOf(FLines[ALine]);
  if mKind = TMarkerKind.Start then
  begin
    // Verschachtelt ist unzulässig: Der offene Block zählt nicht, der neue beginnt hier.
    DropOpen;
    FOpen := ALine;
  end
  else if mKind = TMarkerKind.Finish then
  begin
    if FSeparator >= 0 then
    begin
      Emit(ALine);
    end
    else
    begin
      AddStray(ALine);
    end;
  end
  // Basis- und Trennmarken außerhalb eines Blocks sind gewöhnlicher Text.
  else if (mKind = TMarkerKind.Base) and (FOpen >= 0) then
  begin
    MarkBase(ALine);
  end
  else if (mKind = TMarkerKind.Separator) and (FOpen >= 0) then
  begin
    MarkSeparator(ALine);
  end;
end;

procedure AddLines(ABuilder: TStringBuilder; const ALines: TArray<string>; AFrom, ATo: Integer);
var
  mLine: Integer;
begin
  for mLine := AFrom to ATo do
  begin
    ABuilder.Append(ALines[mLine]);
  end;
end;

/// <summary>AText mit ABlocks (aufsteigend, aus Find) nach AChoice aufgelöst; Zeilenenden bleiben.</summary>
function Rebuild(const AText: string; const ABlocks: TArray<TConflictBlock>; AChoice: TConflictChoice): string;
var
  mLines: TArray<string>;
  mBlock: TConflictBlock;
  mNext: Integer;
  mBuilder: TStringBuilder;
begin
  mLines := TTextLines.SplitKeepingBreaks(AText);
  mNext := 0;
  mBuilder := TStringBuilder.Create;
  try
    for mBlock in ABlocks do
    begin
      AddLines(mBuilder, mLines, mNext, mBlock.StartLine - 1);
      if AChoice <> TConflictChoice.Theirs then
      begin
        AddLines(mBuilder, mLines, mBlock.StartLine + 1, MineEnd(mBlock) - 1);
      end;
      if AChoice <> TConflictChoice.Mine then
      begin
        AddLines(mBuilder, mLines, mBlock.SeparatorLine + 1, mBlock.EndLine - 1);
      end;
      mNext := mBlock.EndLine + 1;
    end;
    AddLines(mBuilder, mLines, mNext, High(mLines));
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

/// <summary>Kann AText eine Marke enthalten? Schneller Vorabtest: Ohne Anfangs- und Endmarke gibt es weder Blöcke
/// noch verirrte Marken, und fast jede Datei hat keine.</summary>
function MayHaveMarkers(const AText: string): Boolean;
begin
  Result := (Pos(StringOfChar(cMarkers[TMarkerKind.Start], cMarkerLength), AText) > 0) or
    (Pos(StringOfChar(cMarkers[TMarkerKind.Finish], cMarkerLength), AText) > 0);
end;

/// <summary>Vollständige Blöcke von AText, dazu die Zeilen der verirrten Marken in AStray.</summary>
function Scanned(const AText: string; out AStray: TArray<Integer>): TArray<TConflictBlock>;
var
  mScan: TConflictScan;
begin
  AStray := nil;
  Result := nil;
  if MayHaveMarkers(AText) then
  begin
    mScan := TConflictScan.Create(AText);
    try
      AStray := mScan.Stray;
      Result := mScan.Blocks;
    finally
      mScan.Free;
    end;
  end;
end;

/// <summary>Ersetzt die Zeichen der Zeile ALine von ALines außer dem Zeilenumbruch durch Leerzeichen.</summary>
procedure BlankLine(const ALines: TArray<string>; ALine: Integer);
var
  mLength: Integer;
begin
  mLength := Length(TrimRight(ALines[ALine]));
  ALines[ALine] := StringOfChar(' ', mLength) + Copy(ALines[ALine], mLength + 1, MaxInt);
end;

/// <summary>Änderung, die die ganzen Zeilen AFirst bis vor ANext löscht.</summary>
function LinesRemoved(AFirst, ANext: Integer): TTextEdit;
begin
  Result := TTextEdit.Create(TTextRange.Create(AFirst, 0, ANext, 0), '');
end;

/// <summary>ALabel in Anführungszeichen; ohne Bezeichnung der Text AFallback.</summary>
function SideName(const ALabel: string; AFallback: TConflictText): string;
begin
  Result := cTexts[AFallback].Text;
  if ALabel <> '' then
  begin
    Result := cTexts[TConflictText.Quoted].Fmt([ALabel]);
  end;
end;

{ TConflictMarkers }

class function TConflictMarkers.Find(const AText: string): TArray<TConflictBlock>;
var
  mStray: TArray<Integer>;
begin
  Result := Scanned(AText, mStray);
end;

class function TConflictMarkers.StrayLines(const AText: string): TArray<Integer>;
begin
  Scanned(AText, Result);
end;

class function TConflictMarkers.HasMarkers(const AText: string): Boolean;
var
  mStray: TArray<Integer>;
begin
  Result := (Scanned(AText, mStray) <> nil) or (mStray <> nil);
end;

class function TConflictMarkers.Resolve(const AText: string; AIndex: Integer; AChoice: TConflictChoice): string;
var
  mBlocks: TArray<TConflictBlock>;
begin
  mBlocks := Find(AText);
  if (AIndex < 0) or (AIndex > High(mBlocks)) then
  begin
    Exit(AText);
  end;
  Result := Rebuild(AText, [mBlocks[AIndex]], AChoice);
end;

class function TConflictMarkers.ResolveAll(const AText: string; AChoice: TConflictChoice): string;
begin
  Result := Rebuild(AText, Find(AText), AChoice);
end;

class function TConflictMarkers.OwnVersion(const AText: string; out ABlocks: TArray<TConflictBlock>): string;
var
  mLines: TArray<string>;
  mBlock: TConflictBlock;
  mLine: Integer;
begin
  ABlocks := Find(AText);
  Result := AText;
  if ABlocks <> nil then
  begin
    mLines := TTextLines.SplitKeepingBreaks(AText);
    for mBlock in ABlocks do
    begin
      BlankLine(mLines, mBlock.StartLine);
      for mLine := MineEnd(mBlock) to mBlock.EndLine do
      begin
        BlankLine(mLines, mLine);
      end;
    end;
    Result := string.Join('', mLines);
  end;
end;

class function TConflictMarkers.RangeOf(const ABlock: TConflictBlock): TTextRange;
var
  mEnd: Integer;
begin
  mEnd := cMarkerLength;
  if ABlock.TheirsLabel <> '' then
  begin
    mEnd := cMarkerLength + 1 + Length(ABlock.TheirsLabel);
  end;
  Result := TTextRange.Create(ABlock.StartLine, 0, ABlock.EndLine, mEnd);
end;

class function TConflictMarkers.EditsFor(const ABlock: TConflictBlock; AChoice: TConflictChoice): TArray<TTextEdit>;
begin
  case AChoice of
    TConflictChoice.Mine:
      begin
        Result := [LinesRemoved(ABlock.StartLine, ABlock.StartLine + 1),
          LinesRemoved(MineEnd(ABlock), ABlock.EndLine + 1)];
      end;
    TConflictChoice.Theirs:
      begin
        Result := [LinesRemoved(ABlock.StartLine, ABlock.SeparatorLine + 1),
          LinesRemoved(ABlock.EndLine, ABlock.EndLine + 1)];
      end;
  else
    begin
      Result := [LinesRemoved(ABlock.StartLine, ABlock.StartLine + 1),
        LinesRemoved(MineEnd(ABlock), ABlock.SeparatorLine + 1), LinesRemoved(ABlock.EndLine, ABlock.EndLine + 1)];
    end;
  end;
end;

class function TConflictMarkers.Describe(const ABlock: TConflictBlock): string;
begin
  Result := cTexts[TConflictText.Unresolved].Fmt([SideName(ABlock.MineLabel, TConflictText.OwnVersion),
    SideName(ABlock.TheirsLabel, TConflictText.OtherVersion)]);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Documents.ConflictMarkers', cTexts);

end.
