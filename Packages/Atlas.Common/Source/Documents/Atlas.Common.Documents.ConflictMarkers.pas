/// <summary>Erkennt Merge-Konfliktblöcke von Git und SVN im Text und löst sie auf (#1892).</summary>
/// <remarks>
/// Merge-Konfliktblöcke im Text (#1892): svn update und git merge schreiben bei einem Konflikt beide
/// Fassungen untereinander in die Datei, getrennt durch Marken (&lt;&lt;&lt;&lt;&lt;&lt;&lt; eigene, ||||||| Basis bei
/// Dreiwege, =======, &gt;&gt;&gt;&gt;&gt;&gt;&gt; andere). Erkennt die Blöcke (Git und SVN, CRLF/LF) und löst sie auf:
/// die eigene, die andere oder beide Fassungen; Zeilenenden bleiben, wie sie sind. Grundlage für Regel, Editor und
/// Formulare.</remarks>
unit Atlas.Common.Documents.ConflictMarkers;

interface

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
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Lines;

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
  cMarkerLength = 7;

/// <summary>Art der Marke in ALine (sieben gleiche Zeichen am Zeilenanfang, danach Zeilenende oder Leerzeichen
/// und Bezeichnung) samt Bezeichnung; "=======" ohne Bezeichnung.</summary>
function MarkerOf(const ALine: string; out ALabel: string): TMarkerKind;
const
  cKinds: array[TMarkerKind] of Char = (#0, '<', '|', '=', '>');
var
  mLine: string;
  mKind: TMarkerKind;
begin
  ALabel := '';
  mLine := TrimRight(ALine);
  for mKind := TMarkerKind.Start to High(TMarkerKind) do
  begin
    if mLine.StartsWith(StringOfChar(cKinds[mKind], cMarkerLength)) then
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

{ TConflictMarkers }

class function TConflictMarkers.Find(const AText: string): TArray<TConflictBlock>;
var
  mScan: TConflictScan;
begin
  mScan := TConflictScan.Create(AText);
  try
    Result := mScan.Blocks;
  finally
    mScan.Free;
  end;
end;

class function TConflictMarkers.StrayLines(const AText: string): TArray<Integer>;
var
  mScan: TConflictScan;
begin
  mScan := TConflictScan.Create(AText);
  try
    Result := mScan.Stray;
  finally
    mScan.Free;
  end;
end;

class function TConflictMarkers.HasMarkers(const AText: string): Boolean;
var
  mScan: TConflictScan;
begin
  mScan := TConflictScan.Create(AText);
  try
    Result := (Length(mScan.Blocks) > 0) or (Length(mScan.Stray) > 0);
  finally
    mScan.Free;
  end;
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

end.
