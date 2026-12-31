/// <summary>Ansicht „Baseline“ im Modul Prüfregeln: Läufer, der den Server die Baseline bewerten lässt und die Aktionen
/// des Fensters ausführt.</summary>
/// <remarks>
/// Ansicht „Baseline“ (#2606) im Modul Prüfregeln, nur mit ruleChecks.baselineView. Der Läufer lässt den Server die
/// Baseline des Projekts bewerten (AtlasServer --baseline-report), liest die Antwort, ergänzt den Verlauf der Größe
/// je Regel und reicht beides dem Fenster. Was das Fenster auslöst, führt er aus:
/// - „Alle automatischen beheben“: die Sammelkorrektur zeigt ihre Vorschau (dieselbe wie im Fenster Atlas-Prüfung,
///   aber mit den Treffern der Baseline); danach speichert die Shell die geänderten Dateien, der Server nimmt die
///   Einträge ohne Treffer aus der Baseline (--prune-baseline), und die Ansicht wertet neu aus.
/// - „Einträge ohne Treffer entfernen“: nur das Bereinigen.
/// - „Baseline anlegen“: ohne Baseline legt der Server sie an (--update-baseline).
/// Der Server liest nur und schreibt nur über --prune-baseline und --update-baseline, wenn ein Klick es auslöst.
/// Aufrufe des Servers, Sammelkorrektur, Speichern, Meldung und Fenster reicht die Shell des Moduls als
/// TAtlasBaselineViewServices herein.</remarks>
unit Atlas.IDE.Rules.BaselineView.Runner;

interface

uses
  System.SysUtils,
  Atlas.IDE.Rules.BaselineView.Contract;

type
  /// <summary>Die Baseline des Projekts AProject beim Server bewerten (dauert, wenn das Projekt groß ist); AAnswer ist
  /// der JSON-Text, das Ergebnis die Fehlermeldung oder ''.</summary>
  TAtlasBaselineViewFetch = reference to function(const AProject: string; out AAnswer: string): string;
  /// <summary>Eine Änderung der Baseline von AProject über den Server (Bereinigen, Anlegen); Fehlermeldung oder ''.
  /// </summary>
  TAtlasBaselineViewChange = reference to function(const AProject: string): string;
  /// <summary>Sammelkorrektur der Regeln ARules in den Dateien AFiles (vollständige Pfade) mit den Treffern der
  /// Baseline; ADone läuft nach der Vorschau mit den Dateien, die wirklich geändert wurden (leer: nichts geändert).
  /// False = nicht gestartet.</summary>
  TAtlasBaselineViewFix = reference to function(const ARules, AFiles: TArray<string>;
    const ADone: TProc<TArray<string>>): Boolean;

  /// <summary>Was der Läufer braucht; die Shell des Moduls setzt es.</summary>
  TAtlasBaselineViewServices = record
    /// <summary>ruleChecks.baselineView.</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>Projektdatei des aktiven Projekts; '' ohne.</summary>
    ActiveProject: TFunc<string>;
    /// <summary>Projekte der Projektgruppe (nur das aktive: keine Auswahl).</summary>
    Projects: TFunc<TArray<string>>;
    /// <summary>Gibt es zu AProject eine Baseline-Datei?</summary>
    HasBaseline: TFunc<string, Boolean>;
    Fetch: TAtlasBaselineViewFetch;
    Prune: TAtlasBaselineViewChange;
    /// <summary>Baseline anlegen (--update-baseline).</summary>
    Make: TAtlasBaselineViewChange;
    Fix: TAtlasBaselineViewFix;
    /// <summary>Geänderte Dateien im Editor speichern (vollständige Pfade), damit der Server den neuen Stand liest.
    /// </summary>
    Save: TProc<TArray<string>>;
    /// <summary>Messpunkte des Projektverlaufs mit der Größe der Baseline von AProject, älteste zuerst.</summary>
    History: TFunc<string, TArray<TAtlasBaselineHistoryPoint>>;
    /// <summary>Vollständiger Pfad zu einem Pfad der Baseline von AProject.</summary>
    Resolve: TFunc<string, string, string>;
    Open: TProc<string, Integer>;
    CopyText: TProc<string>;
    Message: TProc<string>;
    Show: TAtlasBaselineViewShow;
  end;

  TAtlasIdeBaselineView = class
  public
    /// <summary>Die Funktion ist eingeschaltet.</summary>
    class function CanRun(const AServices: TAtlasBaselineViewServices): Boolean; static;
    /// <summary>Das Fenster für das aktive Projekt zeigen und auswerten.</summary>
    class procedure Open(const AServices: TAtlasBaselineViewServices); static;
    /// <summary>AProject auswerten und das Fenster zeigen; ohne Baseline mit dem Hinweis dazu.</summary>
    class procedure Evaluate(const AServices: TAtlasBaselineViewServices; const AProject: string); static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.IDE.Rules.BaselineView.Internals.Report,
  Atlas.IDE.Rules.BaselineView.Internals.Texts;

type
  TTexts = TAtlasRulesBaselineViewStrings;
  TTextId = TAtlasRulesBaselineViewTextId;

procedure Say(const AServices: TAtlasBaselineViewServices; const AText: string);
begin
  if not Assigned(AServices.Message) then
  begin
    Exit;
  end;
  AServices.Message(AText);
end;

/// <summary>Das Projekt, dessen Baseline die Ansicht zeigt: AProject, wenn es zur Gruppe gehört, sonst das aktive.
/// </summary>
function ProjectToShow(const AServices: TAtlasBaselineViewServices; const AProject: string;
  const AProjects: TArray<string>): string;
var
  mProject: string;
begin
  Result := AProject;
  for mProject in AProjects do
  begin
    if TPathKeys.Same(mProject, AProject) then
    begin
      Exit;
    end;
  end;
  Result := '';
  if Assigned(AServices.ActiveProject) then
  begin
    Result := AServices.ActiveProject();
  end;
end;

function ProjectsOf(const AServices: TAtlasBaselineViewServices): TArray<string>;
begin
  Result := nil;
  if Assigned(AServices.Projects) then
  begin
    Result := AServices.Projects();
  end;
end;

function HistoryOf(const AServices: TAtlasBaselineViewServices; const AProject: string)
  : TArray<TAtlasBaselineHistoryPoint>;
begin
  Result := nil;
  if Assigned(AServices.History) then
  begin
    Result := AServices.History(AProject);
  end;
end;

procedure ShowWithout(const AServices: TAtlasBaselineViewServices; const AProject, AMessage: string;
  ACanCreate: Boolean; const AActions: TAtlasBaselineViewActions);
var
  mSession: TAtlasBaselineSession;
begin
  mSession := Default(TAtlasBaselineSession);
  mSession.Message := AMessage;
  mSession.CanCreate := ACanCreate;
  mSession.Project := AProject;
  mSession.Projects := ProjectsOf(AServices);
  mSession.Actions := AActions;
  AServices.Show(mSession);
end;

/// <summary>Vollständiger Pfad zu einem Pfad der Baseline; ohne Dienst der Pfad selbst.</summary>
function FullPath(const AServices: TAtlasBaselineViewServices; const AProject, APath: string): string;
begin
  Result := APath;
  if Assigned(AServices.Resolve) then
  begin
    Result := AServices.Resolve(AProject, APath);
  end;
end;

{ Beheben und Bereinigen }

/// <summary>Nach der Korrektur: Dateien speichern, Einträge ohne Treffer entfernen und neu auswerten.</summary>
procedure AfterFix(const AServices: TAtlasBaselineViewServices; const AProject: string; ABefore: Integer;
  const AApplied: TArray<string>);
var
  mError, mAnswer: string;
  mAfter: TAtlasBaselineReport;
begin
  if Length(AApplied) = 0 then
  begin
    Exit;
  end;
  if Assigned(AServices.Save) then
  begin
    AServices.Save(AApplied);
  end;
  mError := TTexts.Text(TTextId.MessageNoSource);
  if Assigned(AServices.Prune) then
  begin
    mError := AServices.Prune(AProject);
  end;
  if mError = '' then
  begin
    mError := AServices.Fetch(AProject, mAnswer);
  end;
  if (mError = '') and not TAtlasBaselineReports.ParseAnswer(mAnswer, mAfter) then
  begin
    mError := TTexts.Text(TTextId.MessageNoAnswer);
  end;
  if mError <> '' then
  begin
    Say(AServices, TTexts.Fmt(TTextId.MessageFailed, [mError]));
  end
  else
  begin
    Say(AServices, TTexts.Fmt(TTextId.MessageFixed, [ABefore - mAfter.Entries, ABefore, mAfter.Entries]));
  end;
  TAtlasIdeBaselineView.Evaluate(AServices, AProject);
end;

procedure FixAll(const AServices: TAtlasBaselineViewServices; const AProject: string;
  const AReport: TAtlasBaselineReport; const ARules: TArray<string>);
var
  mRules, mFiles, mFull: TArray<string>;
  mFile: string;
  mReport: TAtlasBaselineReport;
  mServices: TAtlasBaselineViewServices;
begin
  mRules := TAtlasBaselineReports.FixRules(AReport, ARules);
  mFiles := TAtlasBaselineReports.FixFiles(AReport, ARules);
  if (Length(mRules) = 0) or (Length(mFiles) = 0) then
  begin
    Say(AServices, TTexts.Text(TTextId.MessageNothingToFix));
    Exit;
  end;
  mFull := nil;
  for mFile in mFiles do
  begin
    mFull := mFull + [FullPath(AServices, AProject, mFile)];
  end;
  mServices := AServices;
  mReport := AReport;
  if not Assigned(AServices.Fix) or not AServices.Fix(mRules, mFull,
    procedure(AApplied: TArray<string>)
    begin
      AfterFix(mServices, AProject, mReport.Entries, AApplied);
    end) then
  begin
    Say(AServices, TTexts.Text(TTextId.MessageNoSource));
  end;
end;

procedure PruneAbsent(const AServices: TAtlasBaselineViewServices; const AProject: string;
  const AReport: TAtlasBaselineReport);
var
  mError: string;
begin
  if AReport.Absent = 0 then
  begin
    Say(AServices, TTexts.Text(TTextId.MessageNothingToPrune));
    Exit;
  end;
  mError := TTexts.Text(TTextId.MessageNoSource);
  if Assigned(AServices.Prune) then
  begin
    mError := AServices.Prune(AProject);
  end;
  if mError <> '' then
  begin
    Say(AServices, TTexts.Fmt(TTextId.MessageFailed, [mError]));
    Exit;
  end;
  Say(AServices, TTexts.Fmt(TTextId.MessagePruned, [AReport.Absent]));
  TAtlasIdeBaselineView.Evaluate(AServices, AProject);
end;

procedure CreateBaseline(const AServices: TAtlasBaselineViewServices; const AProject: string);
var
  mError: string;
begin
  mError := TTexts.Text(TTextId.MessageNoSource);
  if Assigned(AServices.Make) then
  begin
    mError := AServices.Make(AProject);
  end;
  if mError <> '' then
  begin
    Say(AServices, TTexts.Fmt(TTextId.MessageFailed, [mError]));
    Exit;
  end;
  Say(AServices, TTexts.Fmt(TTextId.MessageCreated, [ExtractFileName(AProject)]));
  TAtlasIdeBaselineView.Evaluate(AServices, AProject);
end;

function ActionsFor(const AServices: TAtlasBaselineViewServices; const AProject: string;
  const AReport: TAtlasBaselineReport): TAtlasBaselineViewActions;
var
  mServices: TAtlasBaselineViewServices;
  mReport: TAtlasBaselineReport;
begin
  mServices := AServices;
  mReport := AReport;
  Result := Default(TAtlasBaselineViewActions);
  Result.Refresh :=
    procedure
    begin
      TAtlasIdeBaselineView.Evaluate(mServices, AProject);
    end;
  Result.FixAll :=
    procedure(ARules: TArray<string>)
    begin
      FixAll(mServices, AProject, mReport, ARules);
    end;
  Result.Prune :=
    procedure
    begin
      PruneAbsent(mServices, AProject, mReport);
    end;
  Result.CreateBaseline :=
    procedure
    begin
      CreateBaseline(mServices, AProject);
    end;
  Result.SelectProject :=
    procedure(AOther: string)
    begin
      TAtlasIdeBaselineView.Evaluate(mServices, AOther);
    end;
  Result.Open :=
    procedure(AFile: string; ALine: Integer)
    begin
      if Assigned(mServices.Open) then
      begin
        mServices.Open(FullPath(mServices, AProject, AFile), ALine);
      end;
    end;
  Result.CopyText :=
    procedure(AText: string)
    begin
      if Assigned(mServices.CopyText) then
      begin
        mServices.CopyText(AText);
      end;
    end;
end;

{ TAtlasIdeBaselineView }

class function TAtlasIdeBaselineView.CanRun(const AServices: TAtlasBaselineViewServices): Boolean;
begin
  Result := Assigned(AServices.Enabled) and AServices.Enabled() and Assigned(AServices.Fetch) and
    Assigned(AServices.Show);
end;

class procedure TAtlasIdeBaselineView.Open(const AServices: TAtlasBaselineViewServices);
var
  mProject: string;
begin
  if not CanRun(AServices) then
  begin
    Exit;
  end;
  mProject := '';
  if Assigned(AServices.ActiveProject) then
  begin
    mProject := AServices.ActiveProject();
  end;
  Evaluate(AServices, mProject);
end;

class procedure TAtlasIdeBaselineView.Evaluate(const AServices: TAtlasBaselineViewServices; const AProject: string);
var
  mProject, mAnswer, mError: string;
  mSession: TAtlasBaselineSession;
  mReport: TAtlasBaselineReport;
begin
  if not CanRun(AServices) then
  begin
    Exit;
  end;
  mProject := ProjectToShow(AServices, AProject, ProjectsOf(AServices));
  mReport := Default(TAtlasBaselineReport);
  if mProject = '' then
  begin
    ShowWithout(AServices, mProject, TTexts.Text(TTextId.MessageNoProject), False, ActionsFor(AServices, '', mReport));
    Exit;
  end;
  if Assigned(AServices.HasBaseline) and not AServices.HasBaseline(mProject) then
  begin
    ShowWithout(AServices, mProject, TTexts.Text(TTextId.MessageNoBaseline), Assigned(AServices.Make),
      ActionsFor(AServices, mProject, mReport));
    Exit;
  end;
  Say(AServices, TTexts.Text(TTextId.MessageRunning));
  mError := AServices.Fetch(mProject, mAnswer);
  if (mError = '') and not TAtlasBaselineReports.ParseAnswer(mAnswer, mReport) then
  begin
    mError := TTexts.Text(TTextId.MessageNoAnswer);
  end;
  if mError <> '' then
  begin
    ShowWithout(AServices, mProject, TTexts.Fmt(TTextId.MessageFailed, [mError]), False,
      ActionsFor(AServices, mProject, mReport));
    Exit;
  end;
  mSession := Default(TAtlasBaselineSession);
  mSession.View := TAtlasBaselineViewModel.Create(mReport, HistoryOf(AServices, mProject));
  mSession.Project := mProject;
  mSession.Projects := ProjectsOf(AServices);
  mSession.Actions := ActionsFor(AServices, mProject, mReport);
  AServices.Show(mSession);
end;

end.
