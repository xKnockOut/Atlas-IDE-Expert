/// <summary>Erkennt Merge-Konfliktblöcke von Git und SVN im Text und löst sie auf (#1892).</summary>
/// <remarks>
/// Merge-Konfliktblöcke im Text (#1892): svn update und git merge schreiben bei einem Konflikt beide
/// Fassungen untereinander in die Datei, getrennt durch Marken (&lt;&lt;&lt;&lt;&lt;&lt;&lt; eigene, ||||||| Basis bei
/// Dreiwege, =======, &gt;&gt;&gt;&gt;&gt;&gt;&gt; andere). Erkennt die Blöcke (Git und SVN, CRLF/LF) und löst sie auf:
/// die eigene, die andere oder beide Fassungen; Zeilenenden bleiben, wie sie sind. Steht "=======" auch im Inhalt, ist
/// der Block nur mit Basismarke eindeutig; sonst zählen seine Marken einzeln, und der Benutzer löst ihn von Hand.
/// Ebenso die Marken, die SVN an eine letzte Zeile ohne Umbruch hängt. Gemeinsam für den Server (Regel,
/// Parser, Formulare) und das Plugin (Farben, Knöpfe und Sprünge im Editor).</remarks>
unit Atlas.Text.ConflictMarkers;

interface

uses
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.Text.TestSeam;

type
  /// <summary>Erkennt und löst Konfliktblöcke im Text.</summary>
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
    /// <summary>Alle Blöcke nach AChoice aufgelöst (für Tests).</summary>
    [TestSeam]
    class function ResolveAll(const AText: string; AChoice: TConflictChoice): string; static;
    /// <summary>AText mit der eigenen Fassung jedes Blocks ABlocks bei gleicher Länge: Marken, Basis und andere
    /// Fassung sind Leerzeichen, Zeilenumbrüche bleiben. Positionen im Ergebnis gelten also auch in AText; so liest
    /// der Parser eine Datei mit Konflikt. Ohne vollständigen Block AText und nil.</summary>
    class function OwnVersion(const AText: string; out ABlocks: TArray<TConflictBlock>): string; static;
    /// <summary>Zeilen, deren Löschen ABlock nach AChoice auflöst, in Dateireihenfolge. Nur ganze Zeilen, damit
    /// Lesezeichen und Zeilenenden der übrigen Zeilen bleiben.</summary>
    class function LinesToRemove(const ABlock: TConflictBlock; AChoice: TConflictChoice): TArray<TConflictLines>;
      static;
    /// <summary>Länge der letzten Marke von ABlock samt Bezeichnung in Zeichen.</summary>
    class function EndLength(const ABlock: TConflictBlock): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Lines;

{$SCOPEDENUMS ON}

type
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
    /// <summary>Weitere Trennmarken des offenen Blocks: Welche trennt, ist dann nicht zu erkennen.</summary>
    FSurplus: TArray<Integer>;
    procedure Reset;
    procedure AddStray(ALine: Integer);
    procedure DropOpen;
    procedure Emit(AEndLine: Integer);
    /// <summary>Basismarke in ALine. Trennmarken davor waren Inhalt der eigenen Fassung.</summary>
    procedure MarkBase(ALine: Integer);
    procedure MarkSeparator(ALine: Integer);
    /// <summary>Endmarke in ALine: schließt den offenen Block, wenn genau eine Trennmarke davorsteht.</summary>
    procedure MarkFinish(ALine: Integer);
    procedure Step(ALine: Integer);
  public
    constructor Create(const AText: string);
    property Blocks: TArray<TConflictBlock> read FBlocks;
    property Stray: TArray<Integer> read FStray;
  end;

const
  cMarkerLength = 7;
  /// <summary>Zeichen der Marken; #0 für None.</summary>
  cMarkers: array[TMarkerKind] of Char = (#0, '<', '|', '=', '>');
  /// <summary>Zeichen der Bezeichnungen, die SVN selbst vergibt (.r12, .merge-right.r5).</summary>
  cSvnLabelChars = ['a'..'z', 'A'..'Z', '0'..'9', '.', '-'];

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

/// <summary>Endet ALine mit einer angehängten Basis- oder Endmarke von SVN ("end.&gt;&gt;&gt;&gt;&gt;&gt;&gt; .r12")?
/// So schreibt es sie, wenn die Datei ohne Umbruch endet. Dahinter darf nur die Bezeichnung stehen, sonst zählten auch
/// Zeichenketten mit Marken.</summary>
function EndsWithSvnMarker(const ALine: string): Boolean;
var
  mLine: string;
  mStart: Integer;
begin
  mLine := TrimRight(ALine);
  mStart := Length(mLine);
  while (mStart > 0) and CharInSet(mLine[mStart], cSvnLabelChars) do
  begin
    Dec(mStart);
  end;
  // mLine[mStart] ist jetzt das Leerzeichen zwischen Marke und Bezeichnung.
  Result := (mStart > cMarkerLength + 1) and (Copy(mLine, mStart, 2) = ' .') and
    MatchStr(Copy(mLine, mStart - cMarkerLength, cMarkerLength), [StringOfChar(cMarkers[TMarkerKind.Base],
    cMarkerLength), StringOfChar(cMarkers[TMarkerKind.Finish], cMarkerLength)]);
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
  FSurplus := nil;
end;

procedure TConflictScan.AddStray(ALine: Integer);
begin
  if ALine >= 0 then
  begin
    FStray := FStray + [ALine];
  end;
end;

procedure TConflictScan.DropOpen;
var
  mLine: Integer;
begin
  AddStray(FOpen);
  AddStray(FBase);
  AddStray(FSeparator);
  for mLine in FSurplus do
  begin
    AddStray(mLine);
  end;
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
  if FBase >= 0 then
  begin
    AddStray(ALine);
    Exit;
  end;
  FBase := ALine;
  FSeparator := -1;
  FSurplus := nil;
end;

procedure TConflictScan.MarkSeparator(ALine: Integer);
begin
  if FSeparator >= 0 then
  begin
    FSurplus := FSurplus + [ALine];
  end
  else
  begin
    FSeparator := ALine;
  end;
end;

procedure TConflictScan.MarkFinish(ALine: Integer);
begin
  if (FSeparator >= 0) and (FSurplus = nil) then
  begin
    Emit(ALine);
    Exit;
  end;
  if FSurplus <> nil then
  begin
    DropOpen;
  end;
  AddStray(ALine);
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
    MarkFinish(ALine);
  end
  else if (mKind = TMarkerKind.None) and EndsWithSvnMarker(FLines[ALine]) then
  begin
    AddStray(ALine);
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

/// <summary>Zeilen AFirst bis vor ANext.</summary>
function LinesOf(AFirst, ANext: Integer): TConflictLines;
begin
  Result.First := AFirst;
  Result.Next := ANext;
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

class function TConflictMarkers.LinesToRemove(const ABlock: TConflictBlock;
  AChoice: TConflictChoice): TArray<TConflictLines>;
begin
  case AChoice of
    TConflictChoice.Mine:
      begin
        Result := [LinesOf(ABlock.StartLine, ABlock.StartLine + 1),
          LinesOf(MineEnd(ABlock), ABlock.EndLine + 1)];
      end;
    TConflictChoice.Theirs:
      begin
        Result := [LinesOf(ABlock.StartLine, ABlock.SeparatorLine + 1),
          LinesOf(ABlock.EndLine, ABlock.EndLine + 1)];
      end;
  else
    begin
      Result := [LinesOf(ABlock.StartLine, ABlock.StartLine + 1),
        LinesOf(MineEnd(ABlock), ABlock.SeparatorLine + 1),
        LinesOf(ABlock.EndLine, ABlock.EndLine + 1)];
    end;
  end;
end;

class function TConflictMarkers.EndLength(const ABlock: TConflictBlock): Integer;
begin
  Result := cMarkerLength;
  if ABlock.TheirsLabel <> '' then
  begin
    Result := cMarkerLength + 1 + Length(ABlock.TheirsLabel);
  end;
end;

end.
