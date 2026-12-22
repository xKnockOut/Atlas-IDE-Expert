/// <summary>Findet Regellücken (#3933): Compilermeldungen, zu denen der letzte Prüflauf keinen passenden Atlas-Befund
/// hat.</summary>
/// <remarks>
/// Regellücken (#3933): Compilermeldungen eines Delphi-Baus, zu denen der letzte Prüflauf keinen passenden
/// Atlas-Befund hat. Eine Meldung gilt als gedeckt, wenn ein Befund derselben Datei (verglichen wird der Dateiname
/// ohne Pfad, ohne Groß- und Kleinschreibung) von einer Regel stammt, die die Meldung vorwegnimmt
/// (TCompilerExplanation.Rules: Fallen und "compilerCodes" des Regelkatalogs, dieselbe Abbildung wie
/// explain_compiler_message), und höchstens cLineWindow Zeilen von der Meldung entfernt liegt; ist die Stelle seit
/// dem Bau verschoben (LineNow), zählt auch die neue Zeile. Codes ohne Regel sind immer Lücken. Keine Lücken:
/// Folgefehler, Meldungen ohne Datei und die Codes in cExemptCodes, aus denen nie eine Regel werden kann (fehlende
/// Dateien, Units und Packages im Suchpfad, Ausgabe nicht schreibbar).
///
/// Der Speicher hält Lücken cKeepDays Tage. Meldet ein neuer Bau einen Code in einer Datei, ersetzen seine Lücken alle
/// gespeicherten desselben Codes in dieser Datei (Merge): Sonst zählte eine Meldung nach jeder verschobenen Zeile noch
/// einmal. Groups fasst je Code zusammen (Dialog „Atlas-Regellücken“). Datumsangaben in UTC. Die Unit liest weder
/// Dateien noch sendet sie etwas; Befunde und Erklärungen liefert der Aufrufer.</remarks>
unit Atlas.Common.Compiler.RuleGaps;

interface

uses
  Atlas.Common.Compiler.Explain;

type
  /// <summary>Befund des Prüflaufs; Line ab 1.</summary>
  TRuleGapFinding = record
    FileName: string;
    Line: Integer;
    RuleId: string;
  end;

  /// <summary>Compilermeldung ohne passenden Befund; Line ab 1, Date in UTC.</summary>
  TRuleGap = record
    Code: string;
    Text: string;
    FileName: string;
    Line: Integer;
    /// <summary>Text der Zeile der Meldung ohne Einrückung; '' ohne Quelltext.</summary>
    Snippet: string;
    /// <summary>Delphi-Version des Baus als Produktnummer, z. B. "13"; '' = unbekannt.</summary>
    DelphiVersion: string;
    Date: TDateTime;
  end;

  /// <summary>Lücken eines Codes; Last, DelphiVersion und Example aus der jüngsten.</summary>
  TRuleGapGroup = record
    Code: string;
    Count: Integer;
    Last: TDateTime;
    DelphiVersion: string;
    Example: string;
    /// <summary>Die Lücken, die jüngste zuerst.</summary>
    Gaps: TArray<TRuleGap>;
  end;

  TRuleGaps = class
  public const
    cLineWindow = 2;
    cKeepDays = 90;
  public
    /// <summary>Lücken zu AExplanations (eine je Meldung des Baus, TCompilerExplainer.Explain) gegen AFindings des
    /// letzten Prüflaufs; ADelphiVersion ("13" oder BDS "37.0") und ADate (UTC) tragen alle Lücken. Dieselbe Meldung an
    /// derselben Stelle zählt einmal.</summary>
    class function Compare(const AExplanations: TArray<TCompilerExplanation>; const AFindings: TArray<TRuleGapFinding>;
      const ADelphiVersion: string; ADate: TDateTime): TArray<TRuleGap>; static;
    /// <summary>AExplanation als Lücke, ohne Vergleich.</summary>
    class function GapOf(const AExplanation: TCompilerExplanation; const ADelphiVersion: string; ADate: TDateTime):
      TRuleGap; static;
    /// <summary>Kann ein Befund AExplanation decken? Nur mit Regel, mit Datei und ohne Vorgänger; sonst braucht
    /// Compare die Befunde der Datei nicht.</summary>
    class function NeedsFindings(const AExplanation: TCompilerExplanation): Boolean; static;
    /// <summary>AStored ohne die Lücken, die älter als cKeepDays Tage vor ANow (UTC) sind, und ohne die, deren Code
    /// ANew in derselben Datei nennt; dahinter ANew.</summary>
    class function Merge(const AStored, ANew: TArray<TRuleGap>; ANow: TDateTime): TArray<TRuleGap>; static;
    /// <summary>AGaps ohne die Lücke an der Stelle ASite (Code, Datei, Zeile und Text); ohne Datei in ASite ohne alle
    /// Lücken des Codes.</summary>
    class function Without(const AGaps: TArray<TRuleGap>; const ASite: TRuleGap): TArray<TRuleGap>; static;
    /// <summary>Gruppen je Code, nach Anzahl absteigend, bei gleicher Anzahl nach Code.</summary>
    class function Groups(const AGaps: TArray<TRuleGap>): TArray<TRuleGapGroup>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Uris,
  Atlas.Common.Projects.DelphiVersions;

const
  // Fehlende Dateien, Units oder Pakete im Suchpfad und nicht schreibbare Ausgabe: Sache der Umgebung, nie einer
  // Prüfregel.
  cExemptCodes: array[0..5] of string = ('F1026', 'F1027', 'F2039', 'F2613', 'E1026', 'E2202');

type
  /// <summary>Zeilen der Befunde je Datei und Regel ("datei|regel", klein).</summary>
  TFindingLines = TObjectDictionary<string, TList<Integer>>;

function FindingKey(const AFileName, ARuleId: string): string;
begin
  Result := LowerCase(TTextUris.FileNameOf(AFileName) + '|' + ARuleId);
end;

/// <summary>Schlüssel für Code und Datei (voller Pfad).</summary>
function FileKey(const AGap: TRuleGap): string;
begin
  Result := LowerCase(AGap.Code + '|' + AGap.FileName);
end;

/// <summary>Schlüssel für die Stelle: Code, Datei, Zeile und Text.</summary>
function SiteKey(const AGap: TRuleGap): string;
begin
  Result := Format('%s|%d|%s', [FileKey(AGap), AGap.Line, AGap.Text]);
end;

function IsExempt(const ACode: string): Boolean;
var
  mCode: string;
begin
  Result := False;
  for mCode in cExemptCodes do
  begin
    if SameText(mCode, ACode) then
    begin
      Exit(True);
    end;
  end;
end;

function LinesOf(const AFindings: TArray<TRuleGapFinding>): TFindingLines;
var
  mFinding: TRuleGapFinding;
  mKey: string;
  mLines: TList<Integer>;
begin
  Result := TFindingLines.Create([doOwnsValues]);
  for mFinding in AFindings do
  begin
    mKey := FindingKey(mFinding.FileName, mFinding.RuleId);
    if not Result.TryGetValue(mKey, mLines) then
    begin
      mLines := TList<Integer>.Create;
      Result.Add(mKey, mLines);
    end;
    mLines.Add(mFinding.Line);
  end;
end;

/// <summary>Liegt eine der ALines höchstens cLineWindow von ALine oder (wenn > 0) ALineNow entfernt?</summary>
function NearAny(ALines: TList<Integer>; ALine, ALineNow: Integer): Boolean;
var
  mLine: Integer;
begin
  Result := False;
  for mLine in ALines do
  begin
    if (Abs(mLine - ALine) <= TRuleGaps.cLineWindow) or
      ((ALineNow > 0) and (Abs(mLine - ALineNow) <= TRuleGaps.cLineWindow)) then
    begin
      Exit(True);
    end;
  end;
end;

function IsCovered(const AExplanation: TCompilerExplanation; AFindings: TFindingLines): Boolean;
var
  mRule: string;
  mLines: TList<Integer>;
begin
  Result := False;
  for mRule in AExplanation.Rules do
  begin
    if AFindings.TryGetValue(FindingKey(AExplanation.Message.FileName, mRule), mLines) and
      NearAny(mLines, AExplanation.Message.Line, AExplanation.LineNow) then
    begin
      Exit(True);
    end;
  end;
end;

function IsCandidate(const AExplanation: TCompilerExplanation): Boolean;
begin
  Result := (AExplanation.Message.FileName <> '') and (AExplanation.FollowUpOf = '') and
    not IsExempt(AExplanation.Message.Code);
end;


/// <summary>Neueste zuerst.</summary>
procedure SortByDate(var AGaps: TArray<TRuleGap>);
begin
  TArray.Sort<TRuleGap>(AGaps, TComparer<TRuleGap>.Construct(
    function(const ALeft, ARight: TRuleGap): Integer
    begin
      Result := CompareValue(ARight.Date, ALeft.Date);
    end));
end;

procedure SortByCount(var AGroups: TArray<TRuleGapGroup>);
begin
  TArray.Sort<TRuleGapGroup>(AGroups, TComparer<TRuleGapGroup>.Construct(
    function(const ALeft, ARight: TRuleGapGroup): Integer
    begin
      Result := ARight.Count - ALeft.Count;
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Code, ARight.Code);
      end;
    end));
end;

function GroupOf(const AGaps: TArray<TRuleGap>): TRuleGapGroup;
begin
  Result.Gaps := Copy(AGaps);
  SortByDate(Result.Gaps);
  Result.Code := Result.Gaps[0].Code;
  Result.Count := Length(Result.Gaps);
  Result.Last := Result.Gaps[0].Date;
  Result.DelphiVersion := Result.Gaps[0].DelphiVersion;
  Result.Example := Result.Gaps[0].Text;
end;

{ TRuleGaps }

class function TRuleGaps.Compare(const AExplanations: TArray<TCompilerExplanation>;
  const AFindings: TArray<TRuleGapFinding>; const ADelphiVersion: string; ADate: TDateTime): TArray<TRuleGap>;
var
  mLines: TFindingLines;
  mSites: TDictionary<string, Boolean>;
  mExplanation: TCompilerExplanation;
  mGap: TRuleGap;
begin
  Result := nil;
  mSites := nil;
  mLines := LinesOf(AFindings);
  try
    mSites := TDictionary<string, Boolean>.Create;
    for mExplanation in AExplanations do
    begin
      mGap := GapOf(mExplanation, ADelphiVersion, ADate);
      if IsCandidate(mExplanation) and not IsCovered(mExplanation, mLines) and mSites.TryAdd(SiteKey(mGap), True) then
      begin
        Result := Result + [mGap];
      end;
    end;
  finally
    mSites.Free;
    mLines.Free;
  end;
end;

class function TRuleGaps.GapOf(const AExplanation: TCompilerExplanation; const ADelphiVersion: string;
  ADate: TDateTime): TRuleGap;
begin
  Result.Code := AExplanation.Message.Code;
  Result.Text := AExplanation.Message.Text;
  Result.FileName := AExplanation.Message.FileName;
  Result.Line := AExplanation.Message.Line;
  Result.Snippet := AExplanation.SourceLine;
  Result.DelphiVersion := TDelphiVersions.ProductNumber(ADelphiVersion);
  Result.Date := ADate;
end;

class function TRuleGaps.NeedsFindings(const AExplanation: TCompilerExplanation): Boolean;
begin
  Result := IsCandidate(AExplanation) and (AExplanation.Rules <> nil);
end;

class function TRuleGaps.Merge(const AStored, ANew: TArray<TRuleGap>; ANow: TDateTime): TArray<TRuleGap>;
var
  mNewFiles: TDictionary<string, Boolean>;
  mGap: TRuleGap;
begin
  Result := nil;
  mNewFiles := TDictionary<string, Boolean>.Create;
  try
    for mGap in ANew do
    begin
      mNewFiles.AddOrSetValue(FileKey(mGap), True);
    end;
    for mGap in AStored do
    begin
      if (mGap.Date >= ANow - cKeepDays) and not mNewFiles.ContainsKey(FileKey(mGap)) then
      begin
        Result := Result + [mGap];
      end;
    end;
  finally
    mNewFiles.Free;
  end;
  Result := Result + ANew;
end;

class function TRuleGaps.Without(const AGaps: TArray<TRuleGap>; const ASite: TRuleGap): TArray<TRuleGap>;
var
  mGap: TRuleGap;
begin
  Result := nil;
  for mGap in AGaps do
  begin
    if not SameText(mGap.Code, ASite.Code) or ((ASite.FileName <> '') and (SiteKey(mGap) <> SiteKey(ASite))) then
    begin
      Result := Result + [mGap];
    end;
  end;
end;

class function TRuleGaps.Groups(const AGaps: TArray<TRuleGap>): TArray<TRuleGapGroup>;
var
  mByCode: TDictionary<string, TArray<TRuleGap>>;
  mGap: TRuleGap;
  mGaps: TArray<TRuleGap>;
begin
  Result := nil;
  mByCode := TDictionary<string, TArray<TRuleGap>>.Create;
  try
    for mGap in AGaps do
    begin
      mGaps := nil;
      mByCode.TryGetValue(UpperCase(mGap.Code), mGaps);
      mByCode.AddOrSetValue(UpperCase(mGap.Code), mGaps + [mGap]);
    end;
    for mGaps in mByCode.Values do
    begin
      Result := Result + [GroupOf(mGaps)];
    end;
  finally
    mByCode.Free;
  end;
  SortByCount(Result);
end;

end.
