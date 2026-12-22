/// <summary>Gruppiert die Hänger eines Diagnosepakets nach Ursache und beurteilt jede Gruppe als neu, bekannt oder
/// behoben (#3636).</summary>
/// <remarks>
/// Wertet Hänger des Diagnosepakets aus (#3636): gruppiert sie nach Ursache und beurteilt jede Gruppe.
/// - Schlüssel einer Gruppe: die bekannte Ursache (known-hangs.json), sonst Aktion von Atlas plus die obersten drei
///   Atlas-Rahmen (mit Symbolen nach Routine, sonst "Modul+Offset"), bei Hängern ohne Atlas das oberste fremde Modul.
/// - Urteil: neu (Atlas beteiligt, keine bekannte Ursache), bekannt (Issue), behoben in Version x (die Version des
///   Pakets ist älter: nach dem Update weg; Vorabversionen zählen, 2.4.0-rc.2 &lt; 2.4.0), nicht Atlas (Ursache in der
///   IDE oder Umgebung, oder gar kein Atlas-Rahmen), unklar (Atlas genannt, aber nichts zum Gruppieren).
/// - Ist die Version des Pakets die der Behebung oder neuer, bleibt es „bekannt“ mit dem Vermerk, dass die Behebung
///   nicht greift (StillAfterFix).
/// - Ausgewertet wird nur, was im Protokoll steht; die Ausgabe nennt nie mehr als das Paket (#1478, #3373).
/// In Atlas.Text, weil Server (MCP analyze_report) und Plugin (Knopf „Auswerten“) dieselbe Auswertung
/// brauchen.</remarks>
unit Atlas.Text.HangReport.Analysis;

interface

uses
  Atlas.Text.HangReport.Contract;

type
  THangAnalyzer = class
  public const
    /// <summary>So viele Atlas-Rahmen bestimmen die Ursache eines Hängers ohne bekannte Ursache.</summary>
    cKeyFrames = 3;
    /// <summary>So viele Rahmen außerhalb von Atlas von oben prüft ein Eintrag mit Modul.</summary>
    cForeignFrames = 6;
    /// <summary>So viele Uhrzeiten und Atlas-Rahmen behält eine Gruppe.</summary>
    cKept = 6;
  public
    /// <summary>Gruppiert und beurteilt die Hänger von ALog. AVersion ist die Version von Atlas im Paket (sonst
    /// die der letzten Sitzung des Protokolls); ASymbols darf nil sein (dann greifen Einträge mit Routinen nicht).
    /// </summary>
    class function Run(const ALog: THangLog; const AKnown: TKnownHangs; const AVersion: string;
      const ASymbols: THangSymbolizer): THangAnalysis; static;
    /// <summary>Teil eines Rahmens "Modul+Offset" vor dem Plus.</summary>
    class function ModuleOf(const AFrame: string): string; static;
    /// <summary>Der Rahmen liegt in einem Modul von Atlas (Name beginnt mit "Atlas").</summary>
    class function IsAtlasFrame(const AFrame: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.HangReport.Known,
  Atlas.Text.Updates;

type
  /// <summary>Was die Zuordnung eines Hängers braucht: Atlas-Rahmen (roh und als Name) und fremde Module.</summary>
  THangFacts = record
    AtlasFrames: TArray<string>;
    /// <summary>Je Atlas-Rahmen sein Name aus der Map; '' ohne Symbol.</summary>
    Symbols: TArray<string>;
    /// <summary>Schlüssel der obersten Module außerhalb von Atlas.</summary>
    Foreign: TArray<string>;
    TopModule: string;
  end;

  THangGrouper = class
  private
    FKnown: TKnownHangs;
    FVersion: string;
    FSymbols: THangSymbolizer;
    FGroups: TList<THangGroup>;
    FIndex: TDictionary<string, Integer>;
    FNeedsSymbols: Boolean;
    function FactsOf(const AHang: THangEntry): THangFacts;
    class function Matches(const AItem: TKnownHang; const AHang: THangEntry; const AFacts: THangFacts): Boolean;
      static;
    function FindKnown(const AHang: THangEntry; const AFacts: THangFacts): Integer;
    function KeyOf(const AHang: THangEntry; const AFacts: THangFacts; AKnownIndex: Integer): string;
    procedure Judge(var AGroup: THangGroup; const AHang: THangEntry; const AFacts: THangFacts; AKnownIndex: Integer);
    procedure JudgeKnown(var AGroup: THangGroup; const AItem: TKnownHang);
    procedure Add(const AHang: THangEntry);
    class procedure Accumulate(var AGroup: THangGroup; const AHang: THangEntry; const AFacts: THangFacts); static;
    procedure SortGroups;
  public
    constructor Create(const AKnown: TKnownHangs; const AVersion: string; const ASymbols: THangSymbolizer);
    destructor Destroy; override;
    function Run(const ALog: THangLog): THangAnalysis;
  end;

function Contains(const AText, APart: string): Boolean;
begin
  Result := Pos(LowerCase(APart), LowerCase(AText)) > 0;
end;

/// <summary>Die Aktion passt zum Muster: ohne Unterschied der Schreibweise, endet das Muster auf *, genügt der
/// Anfang.</summary>
function ActivityMatches(const APattern, AActivity: string): Boolean;
begin
  if APattern.EndsWith('*') then
  begin
    Result := LowerCase(AActivity).StartsWith(LowerCase(Copy(APattern, 1, Length(APattern) - 1)));
  end
  else
  begin
    Result := SameText(APattern, AActivity);
  end;
end;

/// <summary>Die Namen stehen in dieser Reihenfolge (als Teil eines Symbols) unter den Symbolen.</summary>
function RoutinesMatch(const ARoutines, ASymbols: TArray<string>): Boolean;
var
  mSymbol: string;
  mNext: Integer;
begin
  mNext := 0;
  for mSymbol in ASymbols do
  begin
    if (mNext < Length(ARoutines)) and (mSymbol <> '') and Contains(mSymbol, ARoutines[mNext]) then
    begin
      Inc(mNext);
    end;
  end;
  Result := (Length(ARoutines) > 0) and (mNext = Length(ARoutines));
end;

procedure AppendText(var AItems: TArray<string>; const AText: string);
begin
  SetLength(AItems, Length(AItems) + 1);
  AItems[High(AItems)] := AText;
end;

{ THangAnalyzer }

class function THangAnalyzer.ModuleOf(const AFrame: string): string;
var
  mPlus: Integer;
begin
  mPlus := LastDelimiter('+', AFrame);
  Result := AFrame;
  if mPlus > 0 then
  begin
    Result := Copy(AFrame, 1, mPlus - 1);
  end;
end;

class function THangAnalyzer.IsAtlasFrame(const AFrame: string): Boolean;
begin
  Result := LowerCase(AFrame).StartsWith('atlas');
end;

class function THangAnalyzer.Run(const ALog: THangLog; const AKnown: TKnownHangs; const AVersion: string;
  const ASymbols: THangSymbolizer): THangAnalysis;
var
  mGrouper: THangGrouper;
begin
  mGrouper := THangGrouper.Create(AKnown, AVersion, ASymbols);
  try
    Result := mGrouper.Run(ALog);
  finally
    mGrouper.Free;
  end;
end;

{ THangGrouper }

constructor THangGrouper.Create(const AKnown: TKnownHangs; const AVersion: string; const ASymbols: THangSymbolizer);
begin
  inherited Create;
  FKnown := AKnown;
  FVersion := AVersion;
  FSymbols := ASymbols;
  FGroups := TList<THangGroup>.Create;
  FIndex := TDictionary<string, Integer>.Create;
end;

destructor THangGrouper.Destroy;
begin
  FIndex.Free;
  FGroups.Free;
  inherited Destroy;
end;

function THangGrouper.FactsOf(const AHang: THangEntry): THangFacts;
var
  mFrame, mSymbol: string;
  mAtlas: TArray<string>;
begin
  Result := Default(THangFacts);
  mAtlas := nil;
  for mFrame in AHang.Frames do
  begin
    if THangAnalyzer.IsAtlasFrame(mFrame) then
    begin
      AppendText(mAtlas, mFrame);
    end
    else if Length(Result.Foreign) < THangAnalyzer.cForeignFrames then
    begin
      AppendText(Result.Foreign, TKnownHangsFile.ModuleKey(THangAnalyzer.ModuleOf(mFrame)));
    end;
  end;
  if AHang.Deeper <> '' then
  begin
    AppendText(mAtlas, AHang.Deeper);
  end;
  for mFrame in AHang.Callers do
  begin
    AppendText(mAtlas, mFrame);
  end;
  Result.AtlasFrames := mAtlas;
  for mFrame in mAtlas do
  begin
    mSymbol := '';
    if Assigned(FSymbols) then
    begin
      mSymbol := FSymbols(mFrame);
    end;
    AppendText(Result.Symbols, mSymbol);
  end;
  if Length(Result.Foreign) > 0 then
  begin
    Result.TopModule := Result.Foreign[0];
  end;
end;

class function THangGrouper.Matches(const AItem: TKnownHang; const AHang: THangEntry;
  const AFacts: THangFacts): Boolean;
var
  mModule: string;
begin
  Result := (AItem.Activity = '') or ActivityMatches(AItem.Activity, AHang.Activity);
  if Result and (Length(AItem.Routines) > 0) then
  begin
    Result := RoutinesMatch(AItem.Routines, AFacts.Symbols);
  end;
  if Result and (AItem.Module <> '') then
  begin
    Result := False;
    for mModule in AFacts.Foreign do
    begin
      Result := Result or (mModule = AItem.Module);
    end;
  end;
end;

function THangGrouper.FindKnown(const AHang: THangEntry; const AFacts: THangFacts): Integer;
var
  mIndex: Integer;
  mSkipped: Boolean;
begin
  Result := -1;
  mSkipped := False;
  for mIndex := 0 to High(FKnown.Items) do
  begin
    if Result >= 0 then
    begin
      Break;
    end;
    if Matches(FKnown.Items[mIndex], AHang, AFacts) then
    begin
      Result := mIndex;
    end
    else
    begin
      mSkipped := mSkipped or ((Length(FKnown.Items[mIndex].Routines) > 0) and (Length(AFacts.AtlasFrames) > 0) and
        not Assigned(FSymbols));
    end;
  end;
  if (Result < 0) and mSkipped then
  begin
    FNeedsSymbols := True;
  end;
end;

function THangGrouper.KeyOf(const AHang: THangEntry; const AFacts: THangFacts; AKnownIndex: Integer): string;
var
  mIndex: Integer;
begin
  if AKnownIndex >= 0 then
  begin
    Exit('k:' + FKnown.Items[AKnownIndex].Id);
  end;
  if not AHang.InvolvesAtlas then
  begin
    Exit('n:' + AFacts.TopModule);
  end;
  Result := 'a:' + LowerCase(AHang.Activity);
  for mIndex := 0 to Length(AFacts.AtlasFrames) - 1 do
  begin
    if mIndex < THangAnalyzer.cKeyFrames then
    begin
      if AFacts.Symbols[mIndex] <> '' then
      begin
        Result := Result + '|' + AFacts.Symbols[mIndex];
      end
      else
      begin
        Result := Result + '|' + AFacts.AtlasFrames[mIndex];
      end;
    end;
  end;
end;

/// <summary>Urteil nach der bekannten Ursache AItem und der Version des Pakets.</summary>
procedure THangGrouper.JudgeKnown(var AGroup: THangGroup; const AItem: TKnownHang);
var
  mKnownVersion: Boolean;
begin
  AGroup.HasKnown := True;
  AGroup.Known := AItem;
  AGroup.Verdict := THangVerdict.NotAtlas;
  if AItem.Origin <> THangOrigin.Atlas then
  begin
    Exit;
  end;
  AGroup.Verdict := THangVerdict.Known;
  if AItem.FixedIn = '' then
  begin
    Exit;
  end;
  mKnownVersion := TUpdateVersions.IsValidVersion(FVersion);
  if not mKnownVersion or (TUpdateVersions.Compare(FVersion, AItem.FixedIn) < 0) then
  begin
    AGroup.Verdict := THangVerdict.Fixed;
    AGroup.GoneAfterUpdate := True;
  end
  else
  begin
    AGroup.StillAfterFix := True;
  end;
end;

procedure THangGrouper.Judge(var AGroup: THangGroup; const AHang: THangEntry; const AFacts: THangFacts;
  AKnownIndex: Integer);
begin
  if AKnownIndex >= 0 then
  begin
    JudgeKnown(AGroup, FKnown.Items[AKnownIndex]);
  end
  else if not AHang.InvolvesAtlas then
  begin
    AGroup.Verdict := THangVerdict.NotAtlas;
  end
  else if (AHang.Activity = '') and (Length(AFacts.AtlasFrames) = 0) then
  begin
    AGroup.Verdict := THangVerdict.Unclear;
  end
  else
  begin
    AGroup.Verdict := THangVerdict.New;
  end;
  AGroup.NoAtlasCaller := AHang.InvolvesAtlas and (Length(AFacts.AtlasFrames) = 0);
end;

class procedure THangGrouper.Accumulate(var AGroup: THangGroup; const AHang: THangEntry; const AFacts: THangFacts);
var
  mIndex: Integer;
  mName: string;
begin
  Inc(AGroup.Count);
  Inc(AGroup.TotalMs, AHang.DurationMs);
  if Length(AGroup.Times) < THangAnalyzer.cKept then
  begin
    mName := AHang.Time;
    if AHang.Day <> '' then
    begin
      mName := AHang.Day + ' ' + AHang.Time;
    end;
    AppendText(AGroup.Times, mName);
  end;
  if (AHang.DurationMs > AGroup.MaxMs) or (AGroup.Count = 1) then
  begin
    AGroup.MaxMs := AHang.DurationMs;
    AGroup.Memory := AHang.Memory;
    AGroup.Frames := nil;
    for mIndex := 0 to Length(AFacts.AtlasFrames) - 1 do
    begin
      if Length(AGroup.Frames) < THangAnalyzer.cKept then
      begin
        mName := AFacts.Symbols[mIndex];
        if mName = '' then
        begin
          mName := AFacts.AtlasFrames[mIndex];
        end;
        AppendText(AGroup.Frames, mName);
      end;
    end;
  end;
end;

procedure THangGrouper.Add(const AHang: THangEntry);
var
  mFacts: THangFacts;
  mKnownIndex, mSlot: Integer;
  mKey: string;
  mGroup: THangGroup;
begin
  mFacts := FactsOf(AHang);
  mKnownIndex := FindKnown(AHang, mFacts);
  mKey := KeyOf(AHang, mFacts, mKnownIndex);
  if FIndex.TryGetValue(mKey, mSlot) then
  begin
    mGroup := FGroups[mSlot];
  end
  else
  begin
    mSlot := FGroups.Count;
    mGroup := Default(THangGroup);
    mGroup.Key := mKey;
    mGroup.Activity := AHang.Activity;
    mGroup.TopModule := mFacts.TopModule;
    Judge(mGroup, AHang, mFacts, mKnownIndex);
    FGroups.Add(mGroup);
    FIndex.Add(mKey, mSlot);
  end;
  Accumulate(mGroup, AHang, mFacts);
  mGroup.NoAtlasCaller := mGroup.NoAtlasCaller and (Length(mFacts.AtlasFrames) = 0);
  FGroups[mSlot] := mGroup;
end;

/// <summary>Absteigend nach Gesamtzeit; bei Gleichstand bleibt die Reihenfolge des Auftretens (stabil).</summary>
procedure THangGrouper.SortGroups;
var
  mOuter, mInner: Integer;
  mGroup: THangGroup;
begin
  for mOuter := 1 to FGroups.Count - 1 do
  begin
    mGroup := FGroups[mOuter];
    mInner := mOuter - 1;
    while (mInner >= 0) and (FGroups[mInner].TotalMs < mGroup.TotalMs) do
    begin
      FGroups[mInner + 1] := FGroups[mInner];
      Dec(mInner);
    end;
    FGroups[mInner + 1] := mGroup;
  end;
end;

function THangGrouper.Run(const ALog: THangLog): THangAnalysis;
var
  mHang: THangEntry;
begin
  if FVersion = '' then
  begin
    FVersion := ALog.Version;
  end;
  for mHang in ALog.Hangs do
  begin
    Add(mHang);
  end;
  SortGroups;
  Result := Default(THangAnalysis);
  Result.Version := FVersion;
  Result.SessionCount := Length(ALog.Sessions);
  Result.HangCount := Length(ALog.Hangs);
  Result.KnownUsed := FKnown.Valid;
  Result.KnownProblem := FKnown.Problem;
  Result.NeedsSymbols := FNeedsSymbols;
  Result.Groups := FGroups.ToArray;
  for mHang in ALog.Hangs do
  begin
    Inc(Result.TotalMs, mHang.DurationMs);
  end;
end;

end.
