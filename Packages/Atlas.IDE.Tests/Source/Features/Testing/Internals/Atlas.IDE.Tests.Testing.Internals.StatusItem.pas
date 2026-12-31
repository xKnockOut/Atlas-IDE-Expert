/// <summary>Teststand als Feld der Atlas-Statusleiste in der IDE: Takt, Testprojekt, Klick und Kontextmenü.</summary>
/// <remarks>
/// Teststand als Feld der Atlas-Statusleiste (#1777, editor.statusBar.tests):
/// - Ein Takt (500 ms, nur mit geladenem Projekt laut TAtlasIdeOpenWatch)
///   bestimmt das Testprojekt der aktuellen Datei
///   (Testunit: ihr Testprojekt; sonst wie „Tests ausführen“ das aktive bzw.
///   das erste der Projektgruppe, ohne Rückfrage) und setzt das Zusatzfeld
///   „Tests 41/42“ mit Ampelpunkt über TAtlasTestsHost.SetStatusItem; Text,
///   Ampel und Tooltip aus Atlas.IDE.Tests.Testing.Internals.StatusField, die Ergebnisse aus dem
///   Fenster „Atlas-Tests“ (TAtlasIdeTestExplorer.StatusInput). Ohne
///   Testprojekt kein Feld.
/// - Klick: fehlgeschlagene Tests dieses Testprojekts erneut ausführen, sind
///   alle grün bzw. ist noch nichts gelaufen, alle.
/// - Rechtsklick: Menü Alle ausführen, Fehlgeschlagene erneut ausführen,
///   Betroffene ausführen (#1353), Fenster „Atlas-Tests“ (#1776), Ergebnisse
///   auf der Willkommensseite (#763), jeweils über die Befehle.
/// - Das Feld wird nur neu gesetzt, wenn sich etwas geändert hat; beim Abbau
///   entfernt dieses Objekt sein Feld (danach hält Base keinen Klick mehr).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.StatusItem;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Tests.Testing.Contract.Ide,
  Atlas.IDE.Tests.Testing.Internals.StatusField,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.ExplorerController;

type
  TAtlasIdeTestStatusField = class
  private const
    cId = 'atlas.tests';
    cTickMs = 500;
  private
    FTests: TAtlasIdeTests;
    FExplorer: TAtlasIdeTestExplorer;
    FTicker: IAtlasTestsTicker;
    /// <summary>Testprojekt (.dproj) des letzten Takts; '' = keins.</summary>
    FProject: string;
    /// <summary>Datei und aktives Projekt, für die FProject bestimmt wurde.</summary>
    FResolvedFor: string;
    /// <summary>Zuletzt gesetzter Inhalt (Text, Zustand, Tooltip); '' = kein Feld.</summary>
    FShown: string;
    FRerunFailed: Boolean;
    /// <summary>Anmeldung bei TAtlasIdeOpenWatch: ohne Projekt ruht der Takt.</summary>
    FOpenHandle: Integer;
    /// <summary>Takt: Feld neu bestimmen.</summary>
    procedure Tick;
    /// <summary>Geladenes Projekt geändert: Einstellungen neu anwenden.</summary>
    procedure OpenChanged;
    /// <summary>Testprojekt bestimmen und das Feld setzen; ohne Testprojekt entfernen.</summary>
    procedure Refresh;
    /// <summary>Testprojekt der Datei im oberen Editor bestimmen; gleiche Lage wie beim letzten Mal fragt nicht
    /// neu.</summary>
    procedure ResolveProject;
    /// <summary>Stand AStatus im Feld zeigen, wenn er sich geändert hat.</summary>
    procedure Show(const AStatus: TAtlasTestStatus);
    /// <summary>Feld entfernen, wenn es gezeigt wird.</summary>
    procedure Clear;
    // Ohne const: TProc<TPoint> nimmt keine Methode mit const-Parameter (E2010).
    /// <summary>Klick auf das Feld: fehlgeschlagene Tests erneut ausführen, sonst alle Tests.</summary>
    procedure Clicked(APoint: TPoint);
    /// <summary>Rechtsklick auf das Feld: Kontextmenü an APoint zeigen.</summary>
    procedure ContextClicked(APoint: TPoint);
    /// <summary>Eintrag AIndex des Kontextmenüs ausführen.</summary>
    procedure MenuClicked(AIndex: Integer);
    /// <summary>Alle Tests des Testprojekts ausführen.</summary>
    procedure RunAll;
    /// <summary>Fehlgeschlagene Tests des Testprojekts erneut ausführen.</summary>
    procedure RunFailed;
  public
    /// <summary>ATests und AExplorer gehören dem Aufrufer und leben länger als dieses Objekt.</summary>
    constructor Create(ATests: TAtlasIdeTests; AExplorer: TAtlasIdeTestExplorer);
    destructor Destroy; override;
    /// <summary>Feld gewünscht (tests.run, editor.statusBar und editor.statusBar.tests)?</summary>
    class function Wanted: Boolean; static;
    /// <summary>Einstellungen geändert: Feld neu bzw. weg.</summary>
    procedure ApplySettings;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Status.Contract,
  Atlas.Text.TestResults,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Files.OpenWatch,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Projects,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts,
  Atlas.ToolsApi.Files.Service;

type
{$SCOPEDENUMS ON}
  TMenuAction = (RunAll, RunFailed, Affected, Window, Welcome);
{$SCOPEDENUMS OFF}

const
  cMenuTexts: array[TMenuAction] of TAtlasTestsTextId = (TAtlasTestsTextId.StatusMenuRunAll,
    TAtlasTestsTextId.StatusMenuRunFailed, TAtlasTestsTextId.StatusMenuAffected, TAtlasTestsTextId.StatusMenuWindow,
    TAtlasTestsTextId.StatusMenuWelcome);
  cCommandAffected = 'Atlas.RunAffectedTests';
  cCommandWindow = 'Atlas.TestExplorer';
  cCommandWelcome = 'Atlas.WelcomeStart';

function Texts: TAtlasTestStatusTexts;
begin
  Result := Default(TAtlasTestStatusTexts);
  Result.Field := TAtlasTestsStrings.Text(TAtlasTestsTextId.StatusFieldText);
  Result.Running := TAtlasTestsStrings.Text(TAtlasTestsTextId.StatusFieldRunning);
  Result.NotRun := TAtlasTestsStrings.Text(TAtlasTestsTextId.StatusFieldNotRun);
  Result.Project := TAtlasTestsStrings.Text(TAtlasTestsTextId.StatusFieldProject);
  Result.LastRun := TAtlasTestsStrings.Text(TAtlasTestsTextId.StatusFieldLastRun);
  Result.NoRunYet := TAtlasTestsStrings.Text(TAtlasTestsTextId.StatusFieldNoRun);
  Result.Counts := TAtlasTestsStrings.Text(TAtlasTestsTextId.StatusFieldCounts);
  Result.Stale := TAtlasTestsStrings.Text(TAtlasTestsTextId.StatusFieldStale);
  Result.ClickFailed := TAtlasTestsStrings.Text(TAtlasTestsTextId.StatusFieldClickFailed);
  Result.ClickAll := TAtlasTestsStrings.Text(TAtlasTestsTextId.StatusFieldClickAll);
  Result.Context := TAtlasTestsStrings.Text(TAtlasTestsTextId.StatusFieldContext);
  Result.NewRed := TAtlasTestsStrings.Text(TAtlasTestsTextId.StatusFieldNewRed);
  Result.NewRedHint := TAtlasTestsStrings.Text(TAtlasTestsTextId.StatusFieldNewRedHint);
  Result.DecimalSeparator := FormatSettings.DecimalSeparator;
end;

/// <summary>Datei im obersten Editor; '' ohne.</summary>
function TopFileName: string;
var
  mLine: Integer;
begin
  if not TAtlasTestsHost.Ide.TopEditor(Result, mLine) then
  begin
    Result := '';
  end;
end;

{ TAtlasIdeTestStatusField }

constructor TAtlasIdeTestStatusField.Create(ATests: TAtlasIdeTests; AExplorer: TAtlasIdeTestExplorer);
begin
  inherited Create;
  FTests := ATests;
  FExplorer := AExplorer;
  FTicker := TAtlasTestsHost.Ide.NewTicker(cTickMs, Tick);
  // Projekt geöffnet oder geschlossen: Takt an bzw. Feld weg (ApplySettings).
  FOpenHandle := TAtlasIdeOpenWatch.Register(
    procedure
    begin
      OpenChanged;
    end);
  ApplySettings;
end;

destructor TAtlasIdeTestStatusField.Destroy;
begin
  // Erst Beobachter und Zeitgeber, dann das Feld: Danach hält Base keinen Klick dieses Objekts mehr.
  TAtlasIdeOpenWatch.Unregister(FOpenHandle);
  if FTicker <> nil then
  begin
    FTicker.Stop;
  end;
  FTicker := nil;
  Clear;
  FTests := nil;
  FExplorer := nil;
  inherited;
end;

procedure TAtlasIdeTestStatusField.OpenChanged;
begin
  TAtlasGuard.Run(TAtlasFeature.Build, ApplySettings);
end;

procedure TAtlasIdeTestStatusField.Tick;
begin
  TAtlasGuard.Run(TAtlasFeature.Build, Refresh);
end;

procedure TAtlasIdeTestStatusField.Refresh;
var
  mInput: TAtlasTestStatusInput;
begin
  ResolveProject;
  if FProject = '' then
  begin
    Clear;
    Exit;
  end;
  mInput := FExplorer.StatusInput(FProject);
  mInput.Project := ChangeFileExt(ExtractFileName(FProject), '');
  Show(TAtlasTestStatusField.Build(mInput, Texts));
end;

procedure TAtlasIdeTestStatusField.ResolveProject;
var
  mFile, mFor: string;
  mFound: TArray<string>;
begin
  mFile := TopFileName;
  mFor := TPathKeys.KeyOf(mFile) + '|' + TPathKeys.KeyOf(TAtlasIdeFiles.ActiveProjectFile);
  if mFor = FResolvedFor then
  begin
    Exit;
  end;
  FResolvedFor := mFor;
  FProject := '';
  mFound := nil;
  if mFile <> '' then
  begin
    mFound := TAtlasIdeTestProjects.TestProjects(mFile);
  end;
  if (Length(mFound) = 0) and TAtlasIdeTestProjects.IsTestProject(TAtlasIdeFiles.ActiveProjectFile) then
  begin
    FProject := TAtlasIdeFiles.ActiveProjectFile;
    Exit;
  end;
  if Length(mFound) = 0 then
  begin
    mFound := TAtlasIdeTestProjects.TestProjects('');
  end;
  if Length(mFound) > 0 then
  begin
    FProject := mFound[0];
  end;
end;

procedure TAtlasIdeTestStatusField.Show(const AStatus: TAtlasTestStatus);
var
  mKey: string;
  mExtra: TAtlasStatusExtra;
begin
  mKey := AStatus.Text + #1 + IntToStr(Ord(AStatus.State)) + #1 + AStatus.Hint;
  FRerunFailed := AStatus.RerunFailed;
  if mKey = FShown then
  begin
    Exit;
  end;
  FShown := mKey;
  mExtra := Default(TAtlasStatusExtra);
  mExtra.Id := cId;
  mExtra.Text := AStatus.Text;
  mExtra.Hint := AStatus.Hint;
  mExtra.State := AStatus.State;
  mExtra.OnClick := Clicked;
  mExtra.OnContext := ContextClicked;
  TAtlasTestsHost.SetStatusItem(mExtra);
end;

procedure TAtlasIdeTestStatusField.Clear;
var
  mExtra: TAtlasStatusExtra;
begin
  if FShown = '' then
  begin
    Exit;
  end;
  FShown := '';
  mExtra := Default(TAtlasStatusExtra);
  mExtra.Id := cId;
  TAtlasTestsHost.SetStatusItem(mExtra);
end;

procedure TAtlasIdeTestStatusField.Clicked(APoint: TPoint);
begin
  if FRerunFailed then
  begin
    RunFailed;
  end
  else
  begin
    RunAll;
  end;
end;

procedure TAtlasIdeTestStatusField.ContextClicked(APoint: TPoint);
var
  mAction: TMenuAction;
  mCaptions: TArray<string>;
  mEnabled: TArray<Boolean>;
begin
  SetLength(mCaptions, Ord(High(TMenuAction)) + 1);
  SetLength(mEnabled, Length(mCaptions));
  for mAction := Low(TMenuAction) to High(TMenuAction) do
  begin
    mCaptions[Ord(mAction)] := TAtlasTestsStrings.Text(cMenuTexts[mAction]);
    mEnabled[Ord(mAction)] := (mAction <> TMenuAction.RunFailed) or FRerunFailed;
  end;
  TAtlasTestsHost.Dialogs.PopupMenu(APoint, mCaptions, mEnabled, MenuClicked);
end;

procedure TAtlasIdeTestStatusField.MenuClicked(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > Ord(High(TMenuAction))) then
  begin
    Exit;
  end;
  case TMenuAction(AIndex) of
    TMenuAction.RunAll:
      RunAll;
    TMenuAction.RunFailed:
      RunFailed;
    TMenuAction.Affected:
      TAtlasTestsHost.ExecuteCommand(cCommandAffected);
    TMenuAction.Window:
      TAtlasTestsHost.ExecuteCommand(cCommandWindow);
    TMenuAction.Welcome:
      TAtlasTestsHost.ExecuteCommand(cCommandWelcome);
  end;
end;

procedure TAtlasIdeTestStatusField.RunAll;
begin
  FTests.RunProjectOrSay(FProject);
end;

procedure TAtlasIdeTestStatusField.RunFailed;
var
  mCase: TTestCaseResult;
  mNames: TArray<string>;
  mFile: string;
begin
  mNames := nil;
  mFile := '';
  for mCase in FExplorer.StatusInput(FProject).Cases do
  begin
    if not mCase.IsFailure then
    begin
      Continue;
    end;
    mNames := mNames + [mCase.FullName];
    if mFile = '' then
    begin
      mFile := TAtlasIdeTestProjects.UnitFileOf(FProject, mCase.UnitName);
    end;
  end;
  if (Length(mNames) = 0) or (mFile = '') then
  begin
    RunAll;
    Exit;
  end;
  // Die Testunit des ersten Fehlschlags bestimmt das Testprojekt wie bei der Testlinse.
  FTests.RunTests(mFile, mNames, False);
end;

class function TAtlasIdeTestStatusField.Wanted: Boolean;
begin
  Result := TAtlasSettings.Current.TestRun and TAtlasSettings.Current.EditorStatusBar and
    TAtlasTestingSettings.Current.EditorStatusBarTests;
end;

procedure TAtlasIdeTestStatusField.ApplySettings;
var
  mTicking: Boolean;
begin
  // Ohne Projekt gibt es kein Testprojekt und kein Feld; der Takt lief sonst alle 500 ms auch auf der
  // Willkommensseite. Ohne Projekt räumt der else-Zweig das Feld ab.
  mTicking := Wanted and TAtlasIdeOpenWatch.ProjectOpen;
  if mTicking then
  begin
    FTicker.Start;
    // Neue Texte (Sprache) und Einstellungen sofort.
    FShown := '';
    FResolvedFor := '';
    Refresh;
  end
  else
  begin
    FTicker.Stop;
    Clear;
  end;
end;

end.
