/// <summary>Umfeld der Prüfregeln für ein Dokument und der Lauf der Regeln darüber mit gemeinsamem
/// Trefferspeicher.</summary>
/// <remarks>
/// Was die Prüfregeln für ein Dokument brauchen (Regeln, Einstellungen, Baseline, Dienste, Umfeld der Datei)
/// und der Lauf der Regeln darüber, mit dem gemeinsamen Speicher der Treffer (Atlas.Common.Findings.Memo).
/// Die Komposition baut das Umfeld je Dokument; Diagnose, Code-Aktionen, Baselines und die Befehle des
/// Sprachservers rechnen damit dieselben Treffer. Für die Dateien der Projektprüfung setzt sie dazu den Befund-Cache
/// (Store).
/// </remarks>
unit Rules.CheckContext;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Findings.Memo,
  Rules.Contract,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Findings.Contract;

type
  /// <summary>Was die Prüfregeln für ein Dokument brauchen.</summary>
  TRuleCheckContext = record
    Rules: TArray<IRule>;
    Settings: TServerSettings;
    /// <summary>Pfad relativ zum Ordner der Konfiguration, '' wenn unbekannt.</summary>
    RelativePath: string;
    /// <summary>Bekannte Treffer, die ausgeblendet werden (#97); nil = keine Baseline.</summary>
    Baseline: IRuleBaseline;
    /// <summary>Index, Nachladen, Unit-Suche, Packages, Projekte der Gruppe und Namenskonvention (#1112);
    /// derselbe Weg wie bei MCP und Linter.</summary>
    Services: TCheckServices;
    /// <summary>Formulardatei neben der Unit (#123); '' ohne.</summary>
    FormText: string;
    /// <summary>Pfad der Formulardatei (#309); '' ohne.</summary>
    FormFile: string;
    /// <summary>Dateien neben der Unit, z. B. .dcr (#114); nil = keine.</summary>
    ReadFile: TRuleFileReader;
    /// <summary>Gibt es eine Datei neben der Unit (#1379)? nil = unbekannt.</summary>
    FileExists: TRuleFileExists;
    /// <summary>Gibt es einen Ordner relativ zur Unit oder absolut (#3127)? nil = unbekannt.</summary>
    FolderExists: TRuleFileExists;
    /// <summary>.pas-Dateien eines Ordners samt Unterordnern (#3124); nil = unbekannt.</summary>
    ListUnits: TRuleListUnits;
    /// <summary>Absoluter Pfad der Datei (#46).</summary>
    FileName: string;
    /// <summary>Anwendungsart des Projekts der Datei (#926); Unknown ohne Projekt.</summary>
    Application: TApplicationKind;
    /// <summary>Name des Projekts ohne Endung (#943); '' ohne Projekt.</summary>
    ProjectName: string;
    /// <summary>Automatisch erzeugte Formulare in der Reihenfolge der .dpr (#956); nil ohne Projekt.</summary>
    AutoCreateForms: TArray<string>;
    /// <summary>Pfad der .dpr zu AutoCreateForms (#1055); '' ohne Projekt.</summary>
    ProjectMainSource: string;
    /// <summary>Abbruch zwischen den Prüfregeln; nil = nie. Setzt Compute.</summary>
    Cancelled: TRuleCancelled;
    /// <summary>Prüfung für den Editor (TRuleContext.Live, #896); die Komposition setzt es.</summary>
    Live: Boolean;
    /// <summary>Zuletzt gerechnete Treffer je Datei und Text: Die Diagnose legt ab, die Code-Aktion liest
    /// (2.0-stable); nil = keine.</summary>
    Memo: IRuleFindingsMemo;
    /// <summary>Befund-Cache des Hosts (#3957): SharedFindings übernimmt daraus, was noch gilt, und rechnet sonst alle
    /// oder nur die betroffenen Regeln; nil = immer alle.</summary>
    Store: IFindingsStore;
    /// <summary>Zwischenstand vor den Regeln, die andere Dateien lesen (TRuleEngine.Run); nil = keiner. Nur der
    /// eigene Lauf meldet ihn, nicht das Warten auf einen fremden im Memo.</summary>
    Interim: TRuleInterim;
    /// <summary>Treffer der Prüfregeln für AText (Baum ATree), ohne die Baseline abzuziehen; so prüft auch
    /// atlas.updateBaseline (#97). Leer ohne Regeln.</summary>
    function Findings(const AText: string; ATree: TSyntaxTree): TArray<TRuleFinding>;
    /// <summary>Regelkontext für AText und ATree mit allen Diensten und Angaben dieses Umfelds (wie für Findings).
    /// </summary>
    function RuleContext(const AText: string; ATree: TSyntaxTree): TRuleContext;
    /// <summary>Projekt der Datei AFileName und Dienste dieses Umfelds für eine Prüfung wie bei --check
    /// (Rules.Checker).</summary>
    function Project(const AFileName: string): TCheckProject;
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

  /// <summary>Regeln und Einstellungen für AUri; False = keine Regeln prüfen. Hintergrund-Thread.</summary>
  TRuleContextProvider = reference to function(const AUri: string; out AContext: TRuleCheckContext): Boolean;

  TRuleContexts = class
  public
    /// <summary>Umfeld von AProvider für AUri; ohne eins (auch AProvider nil) die Vorgaben und False.</summary>
    class function Lookup(const AProvider: TRuleContextProvider; const AUri: string;
      out AContext: TRuleCheckContext): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Findings.Scopes,
  Rules.Engine,
  Rules.Scopes,
  Rules.Internals.Trees;

{ TRuleCheckContext }

function TRuleCheckContext.RuleContext(const AText: string; ATree: TSyntaxTree): TRuleContext;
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

function TRuleCheckContext.Project(const AFileName: string): TCheckProject;
begin
  Result := Default(TCheckProject);
  Result.Application := Application;
  Result.Name := ProjectName;
  Result.AutoCreateForms := AutoCreateForms;
  Result.ProjectMainSource := ProjectMainSource;
  Result.FileName := AFileName;
  Result.Services := Services;
end;

function TRuleCheckContext.Findings(const AText: string; ATree: TSyntaxTree): TArray<TRuleFinding>;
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

function TRuleCheckContext.SharedFindings(const AText: string; ATree: TSyntaxTree;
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

function TRuleCheckContext.OtherFilesCurrent(const AFindings: TArray<TRuleFinding>): Boolean;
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

function TRuleCheckContext.WithoutBaseline(const AText: string; ATree: TSyntaxTree;
  const AFindings: TArray<TRuleFinding>): TArray<TRuleFinding>;
begin
  Result := AFindings;
  if Baseline <> nil then
  begin
    Result := Baseline.Filter(RelativePath, AText, TFindingScopes.FromTree(ATree), AFindings);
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

function TRuleCheckContext.CachedFindings(const AText: string; ATree: TSyntaxTree;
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
