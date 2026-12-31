/// <summary>Sammelkorrektur im Modul Prüfregeln: alle sicheren Treffer einer Regel über den Server
/// korrigieren.</summary>
/// <remarks>
/// Sammelkorrektur im Modul Prüfregeln (#1352, #1455): „Alle sicheren Treffer
/// von &lt;Regel&gt; korrigieren …“ im Kontextmenü von „Atlas-Prüfung“, nur mit
/// fix.bulk. Das Fenster (Base) fragt laufende Module nach IAtlasBulkFixer.
/// Dateien der angezeigten Befunde dieser Regel an atlas.server.fixFindings
/// (nebenläufig und mit längerer Frist: Der Server prüft alle Dateien der
/// Regel), Vorschau im Dialog, die gewählten Dateien anwenden (ein
/// Rückgängig-Schritt je Datei, ein Satz im Änderungsprotokoll); Regel, Anzahl
/// und Dateien stehen danach in der Meldungsansicht. Server, Meldung, Dialog
/// und Anwenden reicht die Shell des Moduls als TAtlasBulkFixServices herein;
/// die Antwort erreicht das Modul nur, solange es angemeldet ist (Regel 3).
/// Dieselbe Vorschau und dasselbe Anwenden dienen der sicheren Korrektur einer Compilermeldung aus dem Dialog
/// „Erklären“ (IAtlasCompilerFixer.FixOne, #2618): Die Antwort des Servers kommt dort schon mit der
/// Erklärung.</remarks>
unit Atlas.IDE.Rules.BulkFix.Adapters.Fixer;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Rules.BulkFix.Contract;

type
  /// <summary>Anfrage im Hintergrund an den laufenden Server; ADone läuft im Hauptthread und nur, solange der Scope
  /// des Moduls offen ist. False = nicht gestartet.</summary>
  TAtlasBulkFixAsk = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;
  /// <summary>Nach der Sammelkorrektur der Ansicht „Baseline“ (#2606): die Dateien, die wirklich geändert wurden
  /// (vollständige Pfade); leer, wenn nichts geändert wurde (keine Korrektur, Abbruch, Fehler).</summary>
  TAtlasBulkFixDone = TProc<TArray<string>>;
  /// <summary>Vorschau zeigen; True mit „Korrigieren“, die Auswahl steht dann in APreview.</summary>
  TAtlasBulkFixConfirm = reference to function(const APreview: IAtlasBulkFixPreview): Boolean;
  /// <summary>WorkspaceEdit anwenden, AAction benennt den Schritt im Änderungsprotokoll; Fehlertext oder ''.</summary>
  TAtlasBulkFixApply = reference to function(const AEdit: TLspWorkspaceEdit; const AAction: string): string;

  /// <summary>Was die Sammelkorrektur von Base und dem Dialog braucht; die Shell des Moduls setzt es.</summary>
  TAtlasBulkFixServices = record
    Ask: TAtlasBulkFixAsk;
    Message: TProc<string>;
    Confirm: TAtlasBulkFixConfirm;
    Apply: TAtlasBulkFixApply;
  end;

  TAtlasIdeRulesBulkFix = class(TInterfacedObject, IAtlasBulkFixer, IAtlasCompilerFixer)
  private
    FServices: TAtlasBulkFixServices;
  public
    /// <summary>Sammelkorrektur mit den Diensten AServices der IDE.</summary>
    constructor Create(const AServices: TAtlasBulkFixServices);
    destructor Destroy; override;
    /// <inheritdoc/>
    function CanFixAll: Boolean;
    /// <inheritdoc/>
    procedure FixAll(const ARule: string; const AFindings: TArray<TAtlasFinding>);
    /// <inheritdoc/>
    procedure FixOne(const ATitle, AAnswerJson: string);
    /// <inheritdoc/>
    procedure FixUnit(const AFileName: string);
    /// <inheritdoc/>
    function CanFixMessages: Boolean;
    /// <inheritdoc/>
    procedure ScanMessages(const AFindings: TArray<TAtlasFinding>; const ADone: TProc<TArray<string>>);
    /// <inheritdoc/>
    procedure FixMessages(const ATitle: string; const AFindings: TArray<TAtlasFinding>);
    /// <summary>Sammelkorrektur der Regeln ARules in den Dateien AFiles (vollständige Pfade) mit den Treffern der
    /// Baseline (Ansicht „Baseline“, #2606); ADone läuft nach Vorschau und Anwenden. False = nicht gestartet (aus
    /// oder kein Server).</summary>
    class function FixBaseline(const AServices: TAtlasBulkFixServices; const ARules, AFiles: TArray<string>;
      const ADone: TAtlasBulkFixDone): Boolean; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Problems.CompilerFixes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.BulkFix.Internals.Preview,
  Atlas.IDE.Rules.BulkFix.Internals.Settings,
  Atlas.IDE.Rules.BulkFix.Internals.Texts;

const
  /// <summary>Der Server prüft alle Dateien der Regel; das dauert länger als ein Befehl sonst.</summary>
  cFixTimeoutMs = 300000;
  /// <summary>Regelangabe von atlas.server.fixFindings für alle Regeln (#2571).</summary>
  cAllRules = 'all';
  /// <summary>Die Suche nach Meldungen mit sicherer Korrektur liest nur die Dateien der Meldungen.</summary>
  cScanTimeoutMs = 60000;

/// <summary>Vorschau zur Antwort von atlas.server.fixFindings und die gewählten Dateien anwenden; die angewendeten
/// Dateien (vollständige Pfade), sonst nil.</summary>
function ShowPreview(const AServices: TAtlasBulkFixServices; const ARule: string; AAnswer: TJSONValue)
  : TArray<string>;
var
  mPreview: TAtlasBulkFixPreview;
  mHeld: IAtlasBulkFixPreview;
  mError: string;
  mFixes, mCount, mIndex: Integer;
  mNames: TArray<string>;
begin
  Result := nil;
  mPreview := TAtlasBulkFixPreview.Create(ARule, AAnswer);
  // Hält die Vorschau bis zum Ende der Routine, auch wenn der Dialog seine Referenz loslässt.
  mHeld := mPreview;
  if mHeld.Count = 0 then
  begin
    AServices.Message(TAtlasRulesBulkFixStrings.Fmt(TAtlasRulesBulkFixTextId.ProblemsFixAllNothing,
      [ARule, mHeld.Summary]));
    Exit;
  end;
  if not AServices.Confirm(mHeld) then
  begin
    Exit;
  end;
  mFixes := mHeld.SelectedFixes;
  mCount := mHeld.SelectedCount;
  mNames := nil;
  for mIndex := 0 to mHeld.Count - 1 do
  begin
    if mHeld.Files[mIndex].Checked then
    begin
      mNames := mNames + [ExtractFileName(mHeld.Files[mIndex].FileName)];
      Result := Result + [mHeld.Files[mIndex].FileName];
    end;
  end;
  mError := AServices.Apply(mPreview.SelectedEdit,
    TAtlasRulesBulkFixStrings.Fmt(TAtlasRulesBulkFixTextId.ProblemsFixAllAction, [ARule]));
  if mError <> '' then
  begin
    Result := nil;
    AServices.Message(TAtlasRulesBulkFixStrings.Fmt(TAtlasRulesBulkFixTextId.ProblemsFixAllFailed,
      [ARule, mError]));
  end
  else
  begin
    AServices.Message(TAtlasRulesBulkFixStrings.Fmt(TAtlasRulesBulkFixTextId.ProblemsFixAllDone, [ARule, mFixes,
      mCount, string.Join(', ', mNames)]));
  end;
end;

/// <summary>Antwort des Servers (Hauptthread); eigene Routine, damit der Rahmen nur Dienste und Regel hält. ADone
/// (kann nil sein) bekommt die angewendeten Dateien, bei jedem Ausgang des Ablaufs genau einmal.</summary>
function FixAnswer(const AServices: TAtlasBulkFixServices; const ARule: string; const ADone: TAtlasBulkFixDone)
  : TProc<string>;
var
  mServices: TAtlasBulkFixServices;
  mDone: TAtlasBulkFixDone;
begin
  mServices := AServices;
  mDone := ADone;
  Result :=
    procedure(AAnswer: string)
    var
      mValue: TJSONValue;
      mApplied: TArray<string>;
    begin
      mApplied := nil;
      mValue := TJSONValue.ParseJSONValue(AAnswer);
      try
        if mValue = nil then
        begin
          mServices.Message(TAtlasStrings.Text(TAtlasTextId.ProblemsNoServer));
        end
        else
        begin
          TAtlasGuard.Run(TAtlasFeature.Problems,
            procedure
            begin
              mApplied := ShowPreview(mServices, ARule, mValue);
            end);
        end;
      finally
        mValue.Free;
      end;
      if Assigned(mDone) then
      begin
        mDone(mApplied);
      end;
    end;
end;

/// <summary>Antwort der Suche nach Meldungen mit sicherer Korrektur (Hauptthread); eigene Routine, damit der Rahmen
/// nur ADone hält.</summary>
function ScanAnswer(const ADone: TProc<TArray<string>>): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    begin
      ADone(TAtlasCompilerFixes.SafeKeys(AAnswer));
    end;
end;

{ TAtlasIdeRulesBulkFix }

constructor TAtlasIdeRulesBulkFix.Create(const AServices: TAtlasBulkFixServices);
begin
  inherited Create;
  FServices := AServices;
end;

destructor TAtlasIdeRulesBulkFix.Destroy;
begin
  FServices := Default(TAtlasBulkFixServices);
  inherited Destroy;
end;

function TAtlasIdeRulesBulkFix.CanFixAll: Boolean;
begin
  Result := TAtlasBulkFixSettings.Current.FixBulk;
end;

procedure TAtlasIdeRulesBulkFix.FixAll(const ARule: string; const AFindings: TArray<TAtlasFinding>);
var
  mFiles: TArray<string>;
begin
  if not CanFixAll then
  begin
    Exit;
  end;
  mFiles := TAtlasBulkFixPreview.FilesOf(AFindings, ARule);
  if mFiles = nil then
  begin
    FServices.Message(TAtlasRulesBulkFixStrings.Fmt(TAtlasRulesBulkFixTextId.ProblemsFixAllNoFiles, [ARule]));
    Exit;
  end;
  if not FServices.Ask(TAtlasBulkFixPreview.cCommand, TAtlasBulkFixPreview.ArgumentsJson(ARule, mFiles),
    cFixTimeoutMs, FixAnswer(FServices, ARule, nil)) then
  begin
    FServices.Message(TAtlasStrings.Text(TAtlasTextId.ProblemsNoServer));
  end;
end;

procedure TAtlasIdeRulesBulkFix.FixOne(const ATitle, AAnswerJson: string);
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(AAnswerJson);
  try
    if mValue = nil then
    begin
      Exit;
    end;
    TAtlasGuard.Run(TAtlasFeature.Problems,
      procedure
      begin
        ShowPreview(FServices, ATitle, mValue);
      end);
  finally
    mValue.Free;
  end;
end;

procedure TAtlasIdeRulesBulkFix.FixUnit(const AFileName: string);
begin
  if not CanFixAll or (AFileName = '') then
  begin
    Exit;
  end;
  // Die Vorschau nennt die Datei statt einer Regel.
  if not FServices.Ask(TAtlasBulkFixPreview.cCommand, TAtlasBulkFixPreview.ArgumentsJson(cAllRules, [AFileName]),
    cFixTimeoutMs, FixAnswer(FServices, ExtractFileName(AFileName), nil)) then
  begin
    FServices.Message(TAtlasStrings.Text(TAtlasTextId.ProblemsNoServer));
  end;
end;

class function TAtlasIdeRulesBulkFix.FixBaseline(const AServices: TAtlasBulkFixServices; const ARules,
  AFiles: TArray<string>; const ADone: TAtlasBulkFixDone): Boolean;
begin
  Result := TAtlasBulkFixSettings.Current.FixBulk and Assigned(AServices.Ask) and
    AServices.Ask(TAtlasBulkFixPreview.cCommand, TAtlasBulkFixPreview.ArgumentsJson(ARules, AFiles, True),
      cFixTimeoutMs, FixAnswer(AServices, string.Join(', ', ARules), ADone));
end;

function TAtlasIdeRulesBulkFix.CanFixMessages: Boolean;
begin
  Result := TAtlasBulkFixSettings.Current.FixCompilerBulk;
end;

procedure TAtlasIdeRulesBulkFix.ScanMessages(const AFindings: TArray<TAtlasFinding>;
  const ADone: TProc<TArray<string>>);
begin
  if not CanFixMessages or (TAtlasCompilerFixes.Messages(AFindings) = nil) or
    not FServices.Ask(TAtlasCompilerFixes.cCommand,
      TAtlasCompilerFixes.ArgumentsJson(AFindings, True, TAtlasCompilerFixes.LanguageCode), cScanTimeoutMs,
      ScanAnswer(ADone)) then
  begin
    ADone(nil);
  end;
end;

procedure TAtlasIdeRulesBulkFix.FixMessages(const ATitle: string; const AFindings: TArray<TAtlasFinding>);
begin
  if not CanFixMessages then
  begin
    Exit;
  end;
  if TAtlasCompilerFixes.Messages(AFindings) = nil then
  begin
    FServices.Message(TAtlasRulesBulkFixStrings.Fmt(TAtlasRulesBulkFixTextId.ProblemsFixAllNoFiles, [ATitle]));
    Exit;
  end;
  if not FServices.Ask(TAtlasCompilerFixes.cCommand,
    TAtlasCompilerFixes.ArgumentsJson(AFindings, False, TAtlasCompilerFixes.LanguageCode), cFixTimeoutMs,
    FixAnswer(FServices, ATitle, nil)) then
  begin
    FServices.Message(TAtlasStrings.Text(TAtlasTextId.ProblemsNoServer));
  end;
end;

end.
