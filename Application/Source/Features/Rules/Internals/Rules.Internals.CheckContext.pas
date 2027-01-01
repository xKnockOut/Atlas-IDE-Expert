/// <summary>Lauf der Prüfregeln über das Umfeld eines Dokuments mit gemeinsamem Trefferspeicher.</summary>
/// <remarks>
/// Lauf der Regeln über das Umfeld eines Dokuments (Rules.Contract.CheckContext), mit dem gemeinsamen Speicher der
/// Treffer (Atlas.Common.Findings.Providers.Memo).
/// Die Komposition baut das Umfeld je Dokument; Diagnose, Code-Aktionen, Baselines und die Befehle des
/// Sprachservers rechnen damit dieselben Treffer. Für die Dateien der Projektprüfung setzt sie dazu den Befund-Cache
/// (Store).
/// </remarks>
unit Rules.Internals.CheckContext;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Findings.Contract,
  Rules.Contract,
  Rules.Contract.CheckContext;

type
  /// <summary>Lauf der Prüfregeln über das Umfeld einer Datei.</summary>
  TRuleCheckContextRun = record helper for TRuleCheckContext
  public
    /// <summary>Treffer der Prüfregeln für AText (Baum ATree), ohne die Baseline abzuziehen; so prüft auch
    /// atlas.updateBaseline (#97). Leer ohne Regeln.</summary>
    function Findings(const AText: string; ATree: TSyntaxTree): TArray<TRuleFinding>;
    /// <summary>Regelkontext für AText und ATree mit allen Diensten und Angaben dieses Umfelds (wie für Findings).
    /// </summary>
    function RuleContext(const AText: string; ATree: TSyntaxTree): TRuleContext;
    /// <summary>Wie Findings über Memo (#1761): Treffer am selben Text aus dem Memo, nach Warten auf einen
    /// laufenden Lauf am selben Text oder selbst gerechnet und abgelegt. Ohne Memo wie Findings.
    /// AWaitCancelled (nil = nie) beendet nur das Warten auf einen fremden Lauf (ERuleCheckCancelled).</summary>
    function SharedFindings(const AText: string; ATree: TSyntaxTree;
      const AWaitCancelled: TRuleCancelled): TArray<TRuleFinding>;
    /// <summary>Treffer aus Memo ohne eigenen Lauf (IRuleFindingsMemo.Await): abgelegte oder die eines laufenden
    /// Laufs am selben Text. False ohne beides. Ohne Memo, Dateiname oder Regeln wie Findings.</summary>
    function CachedFindings(const AText: string; ATree: TSyntaxTree; const AWaitCancelled: TRuleCancelled;
      out AFindings: TArray<TRuleFinding>): Boolean;
    /// <summary>AFindings ohne die bekannten der Baseline (#97); Routinen aus ATree für deren Schlüssel. Ohne
    /// Baseline unverändert.</summary>
    function WithoutBaseline(const AText: string; ATree: TSyntaxTree;
      const AFindings: TArray<TRuleFinding>): TArray<TRuleFinding>;
    /// <summary>Beziehen sich die Korrekturen anderer Dateien in AFindings (BaseText, FileBaseText) noch auf deren
    /// Text auf der Platte? Ohne ReadFile oder ohne BaseText True. Die Treffer im Memo hängen nur am Text der
    /// geprüften Datei; schreibt Delphi die .dproj daneben um, wären ihre Bereiche verschoben (Handtest 09.12.2026:
    /// kaputte ProjC.dproj).</summary>
    function OtherFilesCurrent(const AFindings: TArray<TRuleFinding>): Boolean;
  end;

  TRuleContexts = class
  public
    /// <summary>Umfeld von AProvider für AUri; ohne eins (auch AProvider nil) die Vorgaben und False.</summary>
    class function Lookup(const AProvider: TRuleContextProvider; const AUri: string;
      out AContext: TRuleCheckContext): Boolean; static;
  end;

implementation

uses
  Atlas.Common.Pascal.Preprocessor,
  System.SysUtils,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Findings.Contract.Memo,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Findings.Scopes,
  Rules.Internals.Engine,
  Rules.Internals.Scopes,
  Rules.Internals.Trees;

{ TRuleCheckContextRun }

function TRuleCheckContextRun.RuleContext(const AText: string; ATree: TSyntaxTree): TRuleContext;
begin
  Result := Default(TRuleContext);
  Result.RelativePath := RelativePath;
  Result.UnitName := ChangeFileExt(ExtractFileName(StringReplace(RelativePath, '/', '\', [rfReplaceAll])), '');
  Result.Text := AText;
  Result.Tree := ATree;
  if ATree <> nil then
  begin
    Result.InactiveRanges := ATree.InactiveRanges;
  end;
  Result.UseServices(Services);
  Result.Source := TPascalPreprocessor.SourceFor(Services.SourceOf, FileName);
  Result.FormText := FormText;
  Result.FormFile := FormFile;
  Result.ReadFile := ReadFile;
  Result.FileExists := FileExists;
  Result.FolderExists := FolderExists;
  Result.ListUnits := ListUnits;
  Result.FileName := FileName;
  Result.Application := Application;
  Result.ProjectName := ProjectName;
  Result.AutoCreateForms := AutoCreateForms;
  Result.ProjectMainSource := ProjectMainSource;
  Result.Cancelled := Cancelled;
  Result.Live := Live;
end;

function TRuleCheckContextRun.Findings(const AText: string; ATree: TSyntaxTree): TArray<TRuleFinding>;
begin
  if Length(Rules) = 0 then
  begin
    Exit(nil);
  end;
  Result := TRuleEngine.Run(Rules, Settings, RuleContext(AText, ATree), Interim);
end;

/// <summary>Treffer der Regeln, die beim Treffer AHit im Befund-Cache neu rechnen; None = alle.</summary>
function FindingsFor(AHit: TFindingsCacheHit; const AText: string; ATree: TSyntaxTree;
  const AContext: TRuleCheckContext): TArray<TRuleFinding>;
var
  mPart: TRuleCheckContext;
  mReach: TRuleReach;
begin
  if AHit = TFindingsCacheHit.None then
  begin
    Exit(AContext.Findings(AText, ATree));
  end;
  mReach := TRuleScopes.ReachAt(AHit);
  mPart := AContext;
  mPart.Rules := TRuleScopes.RulesFrom(mReach, AContext.Rules);
  // Ein Zwischenstand nur mit einem Teil der Regeln sähe aus, als wären die übrigen Befunde behoben.
  mPart.Interim := nil;
  Result := TRuleScopes.FindingsFrom(mReach, mPart.Findings(AText, ATree));
end;

/// <summary>Lauf der Prüfregeln für den Befund-Cache.</summary>
function StoreRun(const AText: string; ATree: TSyntaxTree; const AContext: TRuleCheckContext): TFindingsRun;
begin
  Result :=
    function(AHit: TFindingsCacheHit): TArray<TRuleFinding>
    begin
      Result := FindingsFor(AHit, AText, ATree, AContext);
    end;
end;

/// <summary>Lauf der Prüfregeln für das Memo, über den Befund-Cache, wenn es einen gibt.</summary>
function RuleRun(const AText: string; ATree: TSyntaxTree; const AContext: TRuleCheckContext): TRuleFindingsRun;
begin
  Result :=
    function: TArray<TRuleFinding>
    begin
      if AContext.Store = nil then
      begin
        Result := AContext.Findings(AText, ATree);
      end
      else
      begin
        Result := AContext.Store.Obtain(AContext.FileName, AText, StoreRun(AText, ATree, AContext));
      end;
    end;
end;

function TRuleCheckContextRun.SharedFindings(const AText: string; ATree: TSyntaxTree;
  const AWaitCancelled: TRuleCancelled): TArray<TRuleFinding>;
begin
  if (Memo = nil) or (FileName = '') or (Length(Rules) = 0) then
  begin
    Exit(Findings(AText, ATree));
  end;
  Result := Memo.Obtain(FileName, AText, RuleRun(AText, ATree, Self), AWaitCancelled);
  // Andere Datei inzwischen geändert: neu rechnen, sonst gingen verschobene Bereiche an den Client.
  if not OtherFilesCurrent(Result) then
  begin
    Result := Findings(AText, ATree);
    Memo.Put(FileName, AText, Result);
  end;
end;

/// <summary>Text von AFileName wie ihn die Regeln lesen (ReadFile, dann Decode); False, wenn nicht lesbar.</summary>
function ReadText(const AReadFile: TRuleFileReader; const AFileName: string; out AText: string): Boolean;
var
  mBytes: TBytes;
  mFormat: TFileFormat;
begin
  AText := '';
  Result := AReadFile(AFileName, mBytes);
  if Result then
  begin
    AText := TFileEncoding.Decode(mBytes, mFormat);
  end;
end;

/// <summary>Hat AFileName noch den Text ABaseText? True ohne BaseText.</summary>
function SameOnDisk(const AReadFile: TRuleFileReader; const AFileName, ABaseText: string): Boolean;
var
  mText: string;
begin
  Result := (ABaseText = '') or (ReadText(AReadFile, AFileName, mText) and (mText = ABaseText));
end;

function TRuleCheckContextRun.OtherFilesCurrent(const AFindings: TArray<TRuleFinding>): Boolean;
var
  mFinding: TRuleFinding;
  mFix: TRuleFix;
  mOther: TRuleFileEdits;
begin
  Result := True;
  if not Assigned(ReadFile) then
  begin
    Exit;
  end;
  for mFinding in AFindings do
  begin
    for mFix in mFinding.Fixes do
    begin
      if (mFix.FileName <> '') and not SameOnDisk(ReadFile, mFix.FileName, mFix.FileBaseText) then
      begin
        Exit(False);
      end;
      for mOther in mFix.OtherFiles do
      begin
        if not SameOnDisk(ReadFile, mOther.FileName, mOther.BaseText) then
        begin
          Exit(False);
        end;
      end;
    end;
  end;
end;

function TRuleCheckContextRun.WithoutBaseline(const AText: string; ATree: TSyntaxTree;
  const AFindings: TArray<TRuleFinding>): TArray<TRuleFinding>;
begin
  Result := AFindings;
  if Baseline <> nil then
  begin
    Result := Baseline.Filter(RelativePath, AText, TFindingScopeReader.FromTree(ATree), AFindings);
  end;
end;

{ TRuleContexts }

class function TRuleContexts.Lookup(const AProvider: TRuleContextProvider; const AUri: string;
  out AContext: TRuleCheckContext): Boolean;
begin
  AContext := Default(TRuleCheckContext);
  Result := Assigned(AProvider) and AProvider(AUri, AContext);
  if not Result then
  begin
    AContext := Default(TRuleCheckContext);
  end;
end;

function TRuleCheckContextRun.CachedFindings(const AText: string; ATree: TSyntaxTree;
  const AWaitCancelled: TRuleCancelled; out AFindings: TArray<TRuleFinding>): Boolean;
begin
  if (Memo = nil) or (FileName = '') or (Length(Rules) = 0) then
  begin
    AFindings := Findings(AText, ATree);
    Exit(True);
  end;
  Result := Memo.Await(FileName, AText, AWaitCancelled, AFindings);
  // Veraltet: wie ohne Treffer im Memo; die nächste Diagnose bzw. der ausdrückliche Aufruf rechnet neu.
  if Result and not OtherFilesCurrent(AFindings) then
  begin
    AFindings := nil;
    Result := False;
  end;
end;

end.
